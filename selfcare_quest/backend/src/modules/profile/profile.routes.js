import { randomUUID } from 'node:crypto';
import { mkdir, readFile, unlink, writeFile } from 'node:fs/promises';
import path from 'node:path';

import express, { Router } from 'express';

import { ApiError } from '../../errors/api_error.js';
import {
  ensureObjectBody,
  requireBoolean,
  requireDisplayName,
  requireEmail,
  requireNonEmptyString,
  requireTimeOfDay,
  requireTimezone,
} from '../../middleware/validate.js';

const maxAvatarBytes = 2 * 1024 * 1024;
const extensionToMime = Object.freeze({
  jpg: 'image/jpeg',
  jpeg: 'image/jpeg',
  png: 'image/png',
  webp: 'image/webp',
});

function mapProfile(row) {
  return {
    id: String(row.id),
    email: row.email,
    displayName: row.display_name,
    avatarUrl: row.avatar_file_name ? '/api/v1/profile/avatar' : null,
    timezone: row.timezone ?? 'UTC',
    wakeTime: row.wake_time ?? '07:00',
    sleepTime: row.sleep_time ?? '22:30',
    soundsEnabled: Boolean(row.sounds_enabled),
    notificationsEnabled:
      row.notifications_enabled === undefined
        ? true
        : Boolean(row.notifications_enabled),
    exactAlarmsEnabled: Boolean(row.exact_alarms_enabled),
    updatedAt:
      row.updated_at instanceof Date ? row.updated_at.toISOString() : row.updated_at,
  };
}

const profileColumns = `
  id, email, display_name, avatar_file_name, avatar_mime_type,
  timezone, wake_time, sleep_time, sounds_enabled,
  notifications_enabled, exact_alarms_enabled, updated_at
`;

export function createProfileRouter({ pool, requireAuth, proofStorageDir }) {
  const router = Router();
  const avatarDir = path.join(path.resolve(proofStorageDir), '..', 'avatars');
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const result = await pool.query(
      `SELECT ${profileColumns} FROM users WHERE id = $1`,
      [request.auth.userId],
    );
    if (result.rows.length === 0) {
      throw ApiError.notFound('Profile not found.');
    }
    response.status(200).json({ data: mapProfile(result.rows[0]) });
  });

  router.patch('/', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const updates = [];
    const values = [];

    if (body.displayName !== undefined) {
      values.push(requireDisplayName(body.displayName, 'displayName'));
      updates.push(`display_name = $${values.length}`);
    }

    if (body.email !== undefined) {
      values.push(requireEmail(body.email));
      updates.push(`email = $${values.length}`);
    }

    if (body.timezone !== undefined) {
      values.push(requireTimezone(body.timezone, 'timezone'));
      updates.push(`timezone = $${values.length}`);
    }

    if (body.wakeTime !== undefined) {
      values.push(requireTimeOfDay(body.wakeTime, 'wakeTime'));
      updates.push(`wake_time = $${values.length}`);
    }

    if (body.sleepTime !== undefined) {
      values.push(requireTimeOfDay(body.sleepTime, 'sleepTime'));
      updates.push(`sleep_time = $${values.length}`);
    }

    if (body.soundsEnabled !== undefined) {
      values.push(requireBoolean(body.soundsEnabled, 'soundsEnabled'));
      updates.push(`sounds_enabled = $${values.length}`);
    }

    if (body.notificationsEnabled !== undefined) {
      values.push(
        requireBoolean(body.notificationsEnabled, 'notificationsEnabled'),
      );
      updates.push(`notifications_enabled = $${values.length}`);
    }

    if (body.exactAlarmsEnabled !== undefined) {
      values.push(
        requireBoolean(body.exactAlarmsEnabled, 'exactAlarmsEnabled'),
      );
      updates.push(`exact_alarms_enabled = $${values.length}`);
    }

    if (updates.length === 0) {
      throw ApiError.badRequest(
        'Provide at least one profile field to update.',
      );
    }

    values.push(request.auth.userId);
    const result = await pool.query(
      `
        UPDATE users
        SET ${updates.join(', ')}, updated_at = NOW()
        WHERE id = $${values.length}
        RETURNING ${profileColumns}
      `,
      values,
    );

    if (result.rows.length === 0) {
      throw ApiError.notFound('Profile not found.');
    }

    response.status(200).json({ data: mapProfile(result.rows[0]) });
  });

  router.put(
    '/avatar',
    express.json({ limit: '4mb' }),
    async (request, response) => {
      const body = ensureObjectBody(request.body);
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
        { maxLength: 4 * 1024 * 1024 },
      );
      const bytes = Buffer.from(contentBase64, 'base64');
      if (bytes.length === 0) {
        throw ApiError.badRequest('Avatar image content must not be empty.');
      }
      if (bytes.length > maxAvatarBytes) {
        throw ApiError.payloadTooLarge('Avatar image must be 2 MB or smaller.');
      }

      const previousResult = await pool.query(
        'SELECT avatar_file_name FROM users WHERE id = $1',
        [request.auth.userId],
      );
      const previousFile = previousResult.rows[0]?.avatar_file_name;

      const fileName = `${randomUUID()}.${rawExtension}`;
      const filePath = path.join(avatarDir, fileName);
      await mkdir(avatarDir, { recursive: true });
      await writeFile(filePath, bytes);

      try {
        const result = await pool.query(
          `
            UPDATE users
            SET avatar_file_name = $1,
                avatar_mime_type = $2,
                updated_at = NOW()
            WHERE id = $3
            RETURNING ${profileColumns}
          `,
          [fileName, mimeType, request.auth.userId],
        );

        if (previousFile) {
          await unlink(path.join(avatarDir, path.basename(previousFile))).catch(
            () => {},
          );
        }

        response.status(200).json({ data: mapProfile(result.rows[0]) });
      } catch (error) {
        await unlink(filePath).catch(() => {});
        throw error;
      }
    },
  );

  router.get('/avatar', async (request, response) => {
    const result = await pool.query(
      'SELECT avatar_file_name, avatar_mime_type FROM users WHERE id = $1',
      [request.auth.userId],
    );
    const row = result.rows[0];
    if (!row?.avatar_file_name) {
      throw ApiError.notFound('Avatar not found.');
    }

    const bytes = await readFile(
      path.join(avatarDir, path.basename(row.avatar_file_name)),
    ).catch(() => null);
    if (!bytes) {
      throw ApiError.notFound('Avatar file is unavailable.');
    }

    response.setHeader('Content-Type', row.avatar_mime_type ?? 'image/jpeg');
    response.setHeader('Cache-Control', 'private, max-age=3600');
    response.status(200).send(bytes);
  });

  router.delete('/avatar', async (request, response) => {
    const previous = await pool.query(
      'SELECT avatar_file_name FROM users WHERE id = $1',
      [request.auth.userId],
    );
    const fileName = previous.rows[0]?.avatar_file_name;

    await pool.query(
      `
        UPDATE users
        SET avatar_file_name = NULL, avatar_mime_type = NULL, updated_at = NOW()
        WHERE id = $1
      `,
      [request.auth.userId],
    );

    if (fileName) {
      await unlink(path.join(avatarDir, path.basename(fileName))).catch(
        () => {},
      );
    }

    response.status(204).end();
  });

  return router;
}
