import { createHash, randomUUID } from 'node:crypto';
import { mkdir, readFile, unlink, writeFile } from 'node:fs/promises';
import path from 'node:path';

import express, { Router } from 'express';
import multer from 'multer';

import { ApiError } from '../../errors/api_error.js';
import {
  ensureObjectBody,
  parsePositiveInt,
  requireNonEmptyString,
} from '../../middleware/validate.js';

const maxImageBytes = 5 * 1024 * 1024;
const extensionToMime = Object.freeze({
  jpg: 'image/jpeg',
  jpeg: 'image/jpeg',
  png: 'image/png',
  webp: 'image/webp',
});
const mimeToExtension = Object.freeze({
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
});
const parseMultipart = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: maxImageBytes, files: 1, fields: 8, fieldSize: 8192 },
}).single('image');

function parseProofBody(request, response, next) {
  if (!request.is('multipart/form-data')) {
    return express.json({ limit: '8mb' })(request, response, next);
  }
  parseMultipart(request, response, (error) => {
    if (error) {
      if (error.code === 'LIMIT_FILE_SIZE') {
        return next(ApiError.payloadTooLarge('Image must be 5 MB or smaller.'));
      }
      return next(ApiError.badRequest('Invalid multipart proof upload.'));
    }
    next();
  });
}

function mapProof(row) {
  return {
    id: String(row.id),
    title: row.title,
    mimeType: row.mime_type,
    sizeBytes: Number(row.size_bytes),
    imageUrl: `/api/v1/proofs/${row.id}/image`,
    createdAt: row.created_at,
    verificationStatus: row.verification_status ?? 'uploaded',
    activityId: row.activity_id == null ? null : String(row.activity_id),
  };
}

function matchesImageType(bytes, mimeType) {
  if (mimeType === 'image/png') {
    return bytes.subarray(0, 8).equals(
      Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    );
  }
  if (mimeType === 'image/jpeg') {
    return bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
  }
  return (
    mimeType === 'image/webp' &&
    bytes.length >= 12 &&
    bytes.toString('ascii', 0, 4) === 'RIFF' &&
    bytes.toString('ascii', 8, 12) === 'WEBP'
  );
}

export function createProofsRouter({ db, requireAuth, proofStorageDir }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const rows = db
      .prepare(
        `
          SELECT id, title, mime_type, size_bytes, created_at,
                 verification_status, activity_id
          FROM proof_metadata
          WHERE user_id = ?
          ORDER BY created_at DESC
        `,
      )
      .all(request.auth.userId);
    response.status(200).json({ data: rows.map(mapProof) });
  });

  router.post(
    '/',
    parseProofBody,
    async (request, response) => {
      const body = ensureObjectBody(request.body);
      const title = requireNonEmptyString(body.title, 'title', { maxLength: 140 });
      let rawExtension;
      let mimeType;
      if (request.file) {
        mimeType = request.file.mimetype;
        rawExtension = mimeToExtension[mimeType];
        if (
          body.extension !== undefined &&
          extensionToMime[String(body.extension).replace(/^\./, '').toLowerCase()] !== mimeType
        ) {
          throw ApiError.badRequest(
            'Image content type does not match the declared extension.',
          );
        }
      } else {
        rawExtension = requireNonEmptyString(body.extension, 'extension', {
          maxLength: 8,
        })
          .replace(/^\./, '')
          .toLowerCase();
        mimeType = extensionToMime[rawExtension];
      }
      if (!mimeType || !rawExtension) {
        throw ApiError.badRequest('Validation failed.', [
          {
            field: 'image',
            message: 'Must be a JPEG, PNG, or WebP image.',
          },
        ]);
      }

      let bytes;
      if (request.file) {
        bytes = request.file.buffer;
      } else {
        const contentBase64 = requireNonEmptyString(
          body.contentBase64,
          'contentBase64',
          { maxLength: 8 * 1024 * 1024 },
        );
        if (
          contentBase64.length % 4 !== 0 ||
          !/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(
            contentBase64,
          )
        ) {
          throw ApiError.badRequest('Image content must be valid base64.');
        }
        bytes = Buffer.from(contentBase64, 'base64');
      }
      if (bytes.length === 0) {
        throw ApiError.badRequest('Image content must not be empty.');
      }
      if (bytes.length > maxImageBytes) {
        throw ApiError.payloadTooLarge('Image must be 5 MB or smaller.');
      }
      if (!matchesImageType(bytes, mimeType)) {
        throw ApiError.badRequest(
          'Image content does not match the declared image type.',
        );
      }

      const completionId =
        body.completionId === undefined
          ? null
          : parsePositiveInt(body.completionId, 'completionId');
      let activityId =
        body.activityId === undefined
          ? null
          : parsePositiveInt(body.activityId, 'activityId');
      if (completionId !== null) {
        const completion = db
          .prepare(
            'SELECT activity_id FROM completions WHERE id = ? AND user_id = ?',
          )
          .get(completionId, request.auth.userId);
        if (!completion) throw ApiError.notFound('Completion not found.');
        if (
          activityId !== null &&
          activityId !== Number(completion.activity_id)
        ) {
          throw ApiError.badRequest(
            'The completion does not belong to the selected activity.',
          );
        }
        activityId = Number(completion.activity_id);
      } else if (activityId !== null) {
        const activity = db
          .prepare('SELECT id FROM activities WHERE id = ? AND user_id = ?')
          .get(activityId, request.auth.userId);
        if (!activity) throw ApiError.notFound('Activity not found.');
      }

      const fileName = `${randomUUID()}.${rawExtension}`;
      const filePath = path.join(proofStorageDir, fileName);
      await mkdir(proofStorageDir, { recursive: true });
      await writeFile(filePath, bytes);

      try {
        const row = db
          .prepare(
            `
              INSERT INTO proof_metadata
                (user_id, completion_id, activity_id, title, mime_type,
                 storage_key, size_bytes, sha256_checksum)
              VALUES (?, ?, ?, ?, ?, ?, ?, ?)
              RETURNING id, title, mime_type, size_bytes, created_at,
                        verification_status, activity_id
            `,
          )
          .get(
            request.auth.userId,
            completionId,
            activityId,
            title,
            mimeType,
            fileName,
            bytes.length,
            createHash('sha256').update(bytes).digest('hex'),
          );
        response.status(201).json({ data: mapProof(row) });
      } catch (error) {
        await unlink(filePath).catch(() => {});
        throw error;
      }
    },
  );

  router.get('/:id/image', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'proof id');
    const row = db
      .prepare(
        `
          SELECT storage_key AS file_name, mime_type
          FROM proof_metadata
          WHERE id = ? AND user_id = ?
        `,
      )
      .get(id, request.auth.userId);
    if (!row) throw ApiError.notFound('Proof not found.');

    const safeName = path.basename(row.file_name);
    const bytes = await readFile(path.join(proofStorageDir, safeName)).catch(
      () => null,
    );
    if (!bytes) {
      throw ApiError.notFound('Proof image file is unavailable.');
    }

    response.setHeader('Content-Type', row.mime_type);
    response.setHeader('Cache-Control', 'private, max-age=3600');
    response.status(200).send(bytes);
  });

  router.delete('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'proof id');
    const row = db
      .prepare(
        `
          DELETE FROM proof_metadata
          WHERE id = ? AND user_id = ?
          RETURNING storage_key AS file_name
        `,
      )
      .get(id, request.auth.userId);
    if (!row) throw ApiError.notFound('Proof not found.');

    const safeName = path.basename(row.file_name);
    await unlink(path.join(proofStorageDir, safeName)).catch(() => {});
    response.status(204).end();
  });

  return router;
}
