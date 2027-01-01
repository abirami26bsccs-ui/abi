import { randomUUID } from 'node:crypto';
import { mkdir, readFile, unlink, writeFile } from 'node:fs/promises';
import path from 'node:path';

import express, { Router } from 'express';

import { withTransaction } from '../../../../database/sqlite/migrate.js';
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
    notificationsEnabled: Boolean(row.notifications_enabled),
    exactAlarmsEnabled: Boolean(row.exact_alarms_enabled),
    updatedAt: row.updated_at,
  };
}

const profileColumns = `
  u.id, u.email, u.display_name,
  s.avatar_storage_key AS avatar_file_name,
  s.avatar_mime_type,
  s.timezone, s.wake_time, s.sleep_time,
  s.sounds_enabled, s.notifications_enabled,
  s.alarm_channel_enabled AS exact_alarms_enabled,
  s.updated_at
`;

function getProfile(db, userId) {
  return db
    .prepare(
      `SELECT ${profileColumns}
       FROM users u JOIN settings s ON s.user_id = u.id
       WHERE u.id = ?`,
    )
    .get(userId);
}

function isDuplicateEmail(error) {
  return /UNIQUE constraint failed:\s*users\.email/i.test(error?.message ?? '');
}

export function createProfileRouter({ db, requireAuth, proofStorageDir }) {
  const router = Router();
  const avatarDir = path.join(path.resolve(proofStorageDir), '..', 'avatars');
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const row = getProfile(db, request.auth.userId);
    if (!row) throw ApiError.notFound('Profile not found.');
    response.status(200).json({ data: mapProfile(row) });
  });

  router.patch('/', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const userUpdates = [];
    const userValues = [];
    const settingsUpdates = [];
    const settingsValues = [];

    if (body.displayName !== undefined) {
      userValues.push(requireDisplayName(body.displayName, 'displayName'));
      userUpdates.push('display_name = ?');
    }

    if (body.email !== undefined) {
      userValues.push(requireEmail(body.email));
      userUpdates.push('email = ?');
    }

    const settingFields = [
      ['timezone', 'timezone', (value) => requireTimezone(value, 'timezone')],
      ['wakeTime', 'wake_time', (value) => requireTimeOfDay(value, 'wakeTime')],
      ['sleepTime', 'sleep_time', (value) => requireTimeOfDay(value, 'sleepTime')],
      ['soundsEnabled', 'sounds_enabled', (value) =>
        Number(requireBoolean(value, 'soundsEnabled'))],
      ['notificationsEnabled', 'notifications_enabled', (value) =>
        Number(requireBoolean(value, 'notificationsEnabled'))],
      ['exactAlarmsEnabled', 'alarm_channel_enabled', (value) =>
        Number(requireBoolean(value, 'exactAlarmsEnabled'))],
    ];

    for (const [field, column, validate] of settingFields) {
      if (body[field] !== undefined) {
        settingsValues.push(validate(body[field]));
        settingsUpdates.push(`${column} = ?`);
      }
    }

    if (userUpdates.length === 0 && settingsUpdates.length === 0) {
      throw ApiError.badRequest('Provide at least one profile field to update.');
    }

    try {
      withTransaction(db, () => {
        if (userUpdates.length > 0) {
          const result = db
            .prepare(
              `UPDATE users
               SET ${userUpdates.join(', ')},
                   updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
               WHERE id = ?`,
            )
            .run(...userValues, request.auth.userId);
          if (result.changes === 0) throw ApiError.notFound('Profile not found.');
        }
        if (settingsUpdates.length > 0) {
          db.prepare(
            `UPDATE settings
             SET ${settingsUpdates.join(', ')},
                 updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
             WHERE user_id = ?`,
          ).run(...settingsValues, request.auth.userId);
        }
      });
    } catch (error) {
      if (isDuplicateEmail(error)) {
        throw ApiError.conflict(
          'An account with this email already exists.',
          'EMAIL_EXISTS',
        );
      }
      throw error;
    }

    const row = getProfile(db, request.auth.userId);
    if (!row) throw ApiError.notFound('Profile not found.');
    response.status(200).json({ data: mapProfile(row) });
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

      const previousFile = db
        .prepare('SELECT avatar_storage_key FROM settings WHERE user_id = ?')
        .get(request.auth.userId)?.avatar_storage_key;

      const fileName = `${randomUUID()}.${rawExtension}`;
      const filePath = path.join(avatarDir, fileName);
      await mkdir(avatarDir, { recursive: true });
      await writeFile(filePath, bytes);

      try {
        db.prepare(
          `UPDATE settings
           SET avatar_storage_key = ?, avatar_mime_type = ?,
               updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
           WHERE user_id = ?`,
        ).run(fileName, mimeType, request.auth.userId);

        if (previousFile) {
          await unlink(path.join(avatarDir, path.basename(previousFile))).catch(
            () => {},
          );
        }

        response.status(200).json({
          data: mapProfile(getProfile(db, request.auth.userId)),
        });
      } catch (error) {
        await unlink(filePath).catch(() => {});
        throw error;
      }
    },
  );

  router.get('/avatar', async (request, response) => {
    const row = db
      .prepare(
        `SELECT avatar_storage_key AS avatar_file_name, avatar_mime_type
         FROM settings WHERE user_id = ?`,
      )
      .get(request.auth.userId);
    if (!row?.avatar_file_name) throw ApiError.notFound('Avatar not found.');

    const bytes = await readFile(
      path.join(avatarDir, path.basename(row.avatar_file_name)),
    ).catch(() => null);
    if (!bytes) throw ApiError.notFound('Avatar file is unavailable.');

    response.setHeader('Content-Type', row.avatar_mime_type ?? 'image/jpeg');
    response.setHeader('Cache-Control', 'private, max-age=3600');
    response.status(200).send(bytes);
  });

  router.delete('/avatar', async (request, response) => {
    const previous = db
      .prepare('SELECT avatar_storage_key FROM settings WHERE user_id = ?')
      .get(request.auth.userId);
    db.prepare(
      `UPDATE settings
       SET avatar_storage_key = NULL, avatar_mime_type = NULL,
           updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
       WHERE user_id = ?`,
    ).run(request.auth.userId);

    if (previous?.avatar_storage_key) {
      await unlink(
        path.join(avatarDir, path.basename(previous.avatar_storage_key)),
      ).catch(() => {});
    }
    response.status(204).end();
  });

  return router;
}
