import { createHash, randomUUID } from 'node:crypto';
import { mkdir, readFile, unlink, writeFile } from 'node:fs/promises';
import path from 'node:path';

import express, { Router } from 'express';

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

function mapProof(row) {
  return {
    id: String(row.id),
    title: row.title,
    mimeType: row.mime_type,
    sizeBytes: Number(row.size_bytes),
    imageUrl: `/api/v1/proofs/${row.id}/image`,
    createdAt: row.created_at,
  };
}

export function createProofsRouter({ db, requireAuth, proofStorageDir }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const rows = db
      .prepare(
        `
          SELECT id, title, mime_type, size_bytes, created_at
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
    express.json({ limit: '8mb' }),
    async (request, response) => {
      const body = ensureObjectBody(request.body);
      const title = requireNonEmptyString(body.title, 'title', { maxLength: 140 });
      const rawExtension = requireNonEmptyString(body.extension, 'extension', {
        maxLength: 8,
      })
        .replace(/^\./, '')
        .toLowerCase();
      const mimeType = extensionToMime[rawExtension];
      if (!mimeType) {
        throw ApiError.badRequest('Validation failed.', [
          {
            field: 'extension',
            message: 'Must be one of jpg, jpeg, png, or webp.',
          },
        ]);
      }

      const contentBase64 = requireNonEmptyString(
        body.contentBase64,
        'contentBase64',
        { maxLength: 8 * 1024 * 1024 },
      );
      const bytes = Buffer.from(contentBase64, 'base64');
      if (bytes.length === 0) {
        throw ApiError.badRequest('Image content must not be empty.');
      }
      if (bytes.length > maxImageBytes) {
        throw ApiError.payloadTooLarge('Image must be 5 MB or smaller.');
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
                (user_id, title, mime_type, storage_key, size_bytes, sha256_checksum)
              VALUES (?, ?, ?, ?, ?, ?)
              RETURNING id, title, mime_type, size_bytes, created_at
            `,
          )
          .get(
            request.auth.userId,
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
