import { Router } from 'express';

import { ApiError } from '../../errors/api_error.js';
import {
  ensureObjectBody,
  requireBoolean,
  requireEmail,
  requireNonEmptyString,
} from '../../middleware/validate.js';

function mapProfile(row) {
  return {
    id: String(row.id),
    email: row.email,
    displayName: row.display_name,
    soundsEnabled: Boolean(row.sounds_enabled),
    updatedAt:
      row.updated_at instanceof Date ? row.updated_at.toISOString() : row.updated_at,
  };
}

export function createProfileRouter({ pool, requireAuth }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const result = await pool.query(
      `
        SELECT id, email, display_name, sounds_enabled, updated_at
        FROM users
        WHERE id = $1
      `,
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
      values.push(
        requireNonEmptyString(body.displayName, 'displayName', { maxLength: 80 }),
      );
      updates.push(`display_name = $${values.length}`);
    }

    if (body.email !== undefined) {
      values.push(requireEmail(body.email));
      updates.push(`email = $${values.length}`);
    }

    if (body.soundsEnabled !== undefined) {
      values.push(requireBoolean(body.soundsEnabled, 'soundsEnabled'));
      updates.push(`sounds_enabled = $${values.length}`);
    }

    if (updates.length === 0) {
      throw ApiError.badRequest(
        'Provide at least one field to update (displayName, email, soundsEnabled).',
      );
    }

    values.push(request.auth.userId);
    const result = await pool.query(
      `
        UPDATE users
        SET ${updates.join(', ')}, updated_at = NOW()
        WHERE id = $${values.length}
        RETURNING id, email, display_name, sounds_enabled, updated_at
      `,
      values,
    );

    if (result.rows.length === 0) {
      throw ApiError.notFound('Profile not found.');
    }

    response.status(200).json({ data: mapProfile(result.rows[0]) });
  });

  return router;
}
