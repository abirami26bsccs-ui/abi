import { randomBytes } from 'node:crypto';

import { Router } from 'express';

import { ApiError } from '../../errors/api_error.js';
import { hashSessionToken } from '../../middleware/auth.js';
import {
  ensureObjectBody,
  requireDisplayName,
  requireEmail,
  requirePassword,
} from '../../middleware/validate.js';
import { hashPassword, verifyPassword } from './password.js';

function mapUser(row) {
  return {
    id: String(row.id),
    email: row.email,
    displayName: row.display_name,
    soundsEnabled: Boolean(row.sounds_enabled),
    createdAt:
      row.created_at instanceof Date ? row.created_at.toISOString() : row.created_at,
  };
}

async function createSession(pool, userId, ttlDays) {
  const token = randomBytes(32).toString('base64url');
  const tokenHash = hashSessionToken(token);
  const expiresAt = new Date(Date.now() + ttlDays * 24 * 60 * 60 * 1000);

  await pool.query(
    'INSERT INTO sessions (user_id, token_hash, expires_at) VALUES ($1, $2, $3)',
    [userId, tokenHash, expiresAt.toISOString()],
  );

  return { token, tokenType: 'Bearer', expiresAt: expiresAt.toISOString() };
}

export function createAuthRouter({ pool, requireAuth, sessionTtlDays = 30 }) {
  const router = Router();

  router.post('/register', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const displayName = requireDisplayName(
      body.displayName ?? body.name,
      'displayName',
    );
    const email = requireEmail(body.email);
    const password = requirePassword(body.password, 'password', {
      requireComplexity: true,
    });

    const existing = await pool.query(
      'SELECT id FROM users WHERE LOWER(email) = $1',
      [email],
    );
    if (existing.rows.length > 0) {
      throw ApiError.conflict(
        'An account with this email already exists.',
        'EMAIL_EXISTS',
      );
    }

    const passwordHash = await hashPassword(password);
    let inserted;
    try {
      inserted = await pool.query(
        `
          INSERT INTO users (email, display_name, password_hash)
          VALUES ($1, $2, $3)
          RETURNING id, email, display_name, sounds_enabled, created_at
        `,
        [email, displayName, passwordHash],
      );
    } catch (error) {
      if (error?.code === '23505') {
        throw ApiError.conflict(
          'An account with this email already exists.',
          'EMAIL_EXISTS',
        );
      }
      throw error;
    }

    const user = mapUser(inserted.rows[0]);
    const session = await createSession(pool, inserted.rows[0].id, sessionTtlDays);

    response.status(201).json({
      data: {
        token: session.token,
        tokenType: session.tokenType,
        expiresAt: session.expiresAt,
        user,
      },
    });
  });

  router.post('/login', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const email = requireEmail(body.email);
    const password = requirePassword(body.password);

    const result = await pool.query(
      `
        SELECT id, email, display_name, password_hash, sounds_enabled, created_at
        FROM users
        WHERE LOWER(email) = $1
      `,
      [email],
    );

    const row = result.rows[0];
    const valid = row ? await verifyPassword(password, row.password_hash) : false;
    if (!valid) {
      throw ApiError.unauthorized('Email or password is incorrect.');
    }

    const session = await createSession(pool, row.id, sessionTtlDays);
    response.status(200).json({
      data: {
        token: session.token,
        tokenType: session.tokenType,
        expiresAt: session.expiresAt,
        user: mapUser(row),
      },
    });
  });

  router.post('/logout', requireAuth, async (request, response) => {
    await pool.query('DELETE FROM sessions WHERE id = $1', [
      request.auth.sessionId,
    ]);
    response.status(204).end();
  });

  router.get('/me', requireAuth, async (request, response) => {
    response.status(200).json({ data: { user: request.auth.user } });
  });

  return router;
}
