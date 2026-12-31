import { randomBytes } from 'node:crypto';

import { Router } from 'express';

import { ApiError } from '../../errors/api_error.js';
import { hashSessionToken } from '../../middleware/auth.js';
import {
  ensureObjectBody,
  requireDisplayName,
  requireEmail,
  requireNonEmptyString,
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

function generateTokenPair(accessTokenTtlMinutes, refreshTokenTtlDays) {
  const token = randomBytes(32).toString('base64url');
  const refreshToken = randomBytes(32).toString('base64url');
  const expiresAt = new Date(Date.now() + accessTokenTtlMinutes * 60 * 1000);
  const refreshExpiresAt = new Date(
    Date.now() + refreshTokenTtlDays * 24 * 60 * 60 * 1000,
  );

  return {
    token,
    tokenHash: hashSessionToken(token),
    expiresAt: expiresAt.toISOString(),
    refreshToken,
    refreshTokenHash: hashSessionToken(refreshToken),
    refreshExpiresAt: refreshExpiresAt.toISOString(),
  };
}

async function createSession(
  pool,
  userId,
  accessTokenTtlMinutes,
  refreshTokenTtlDays,
) {
  const pair = generateTokenPair(accessTokenTtlMinutes, refreshTokenTtlDays);

  await pool.query(
    `
      INSERT INTO sessions (user_id, token_hash, expires_at, refresh_token_hash, refresh_expires_at)
      VALUES ($1, $2, $3, $4, $5)
    `,
    [
      userId,
      pair.tokenHash,
      pair.expiresAt,
      pair.refreshTokenHash,
      pair.refreshExpiresAt,
    ],
  );

  return {
    token: pair.token,
    tokenType: 'Bearer',
    expiresAt: pair.expiresAt,
    refreshToken: pair.refreshToken,
    refreshExpiresAt: pair.refreshExpiresAt,
  };
}

export function createAuthRouter({
  pool,
  requireAuth,
  accessTokenTtlMinutes = 15,
  refreshTokenTtlDays = 30,
  resetTokenTtlMinutes = 30,
  onPasswordResetRequested,
}) {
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
    const session = await createSession(
      pool,
      inserted.rows[0].id,
      accessTokenTtlMinutes,
      refreshTokenTtlDays,
    );

    response.status(201).json({
      data: {
        ...session,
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

    const session = await createSession(
      pool,
      row.id,
      accessTokenTtlMinutes,
      refreshTokenTtlDays,
    );
    response.status(200).json({
      data: {
        ...session,
        user: mapUser(row),
      },
    });
  });

  router.post('/refresh', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const refreshToken = requireNonEmptyString(
      body.refreshToken,
      'refreshToken',
      { maxLength: 256 },
    );
    const refreshHash = hashSessionToken(refreshToken);

    const existing = await pool.query(
      `
        SELECT s.id AS session_id, u.id, u.email, u.display_name, u.sounds_enabled, u.created_at
        FROM sessions s
        JOIN users u ON u.id = s.user_id
        WHERE s.refresh_token_hash = $1 AND s.refresh_expires_at > NOW()
      `,
      [refreshHash],
    );

    if (existing.rows.length === 0) {
      throw ApiError.unauthorized('Refresh token is invalid or expired.');
    }

    const row = existing.rows[0];
    const rotated = generateTokenPair(
      accessTokenTtlMinutes,
      refreshTokenTtlDays,
    );

    const updated = await pool.query(
      `
        UPDATE sessions
        SET token_hash = $1,
            expires_at = $2,
            refresh_token_hash = $3,
            refresh_expires_at = $4
        WHERE id = $5 AND refresh_token_hash = $6
        RETURNING id
      `,
      [
        rotated.tokenHash,
        rotated.expiresAt,
        rotated.refreshTokenHash,
        rotated.refreshExpiresAt,
        row.session_id,
        refreshHash,
      ],
    );

    if (updated.rows.length === 0) {
      throw ApiError.unauthorized('Refresh token has already been rotated.');
    }

    response.status(200).json({
      data: {
        token: rotated.token,
        tokenType: 'Bearer',
        expiresAt: rotated.expiresAt,
        refreshToken: rotated.refreshToken,
        refreshExpiresAt: rotated.refreshExpiresAt,
        user: mapUser(row),
      },
    });
  });

  router.post('/forgot-password', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const email = requireEmail(body.email);

    const result = await pool.query(
      'SELECT id, email FROM users WHERE LOWER(email) = $1',
      [email],
    );

    if (result.rows.length > 0) {
      const user = result.rows[0];
      const resetToken = randomBytes(32).toString('base64url');
      const tokenHash = hashSessionToken(resetToken);
      const expiresAt = new Date(Date.now() + resetTokenTtlMinutes * 60 * 1000);

      await pool.query(
        'UPDATE password_reset_tokens SET used_at = NOW() WHERE user_id = $1 AND used_at IS NULL',
        [user.id],
      );
      await pool.query(
        `
          INSERT INTO password_reset_tokens (user_id, token_hash, expires_at)
          VALUES ($1, $2, $3)
        `,
        [user.id, tokenHash, expiresAt.toISOString()],
      );

      if (typeof onPasswordResetRequested === 'function') {
        await onPasswordResetRequested({
          userId: String(user.id),
          email: user.email,
          resetToken,
          expiresAt: expiresAt.toISOString(),
        });
      }
    }

    // Always return the same response to avoid account enumeration.
    response.status(202).json({
      data: {
        message:
          'If an account exists for that email, password reset instructions have been prepared.',
      },
    });
  });

  router.post('/reset-password', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const token = requireNonEmptyString(body.token, 'token', { maxLength: 256 });
    const newPassword = requirePassword(body.password, 'password', {
      requireComplexity: true,
    });
    const tokenHash = hashSessionToken(token);

    const result = await pool.query(
      `
        SELECT id, user_id
        FROM password_reset_tokens
        WHERE token_hash = $1 AND used_at IS NULL AND expires_at > NOW()
      `,
      [tokenHash],
    );

    if (result.rows.length === 0) {
      throw new ApiError(
        400,
        'INVALID_RESET_TOKEN',
        'Reset token is invalid or expired.',
      );
    }

    const row = result.rows[0];
    const passwordHash = await hashPassword(newPassword);

    await pool.query(
      'UPDATE users SET password_hash = $1, updated_at = NOW() WHERE id = $2',
      [passwordHash, row.user_id],
    );
    await pool.query(
      'UPDATE password_reset_tokens SET used_at = NOW() WHERE id = $1',
      [row.id],
    );
    // Invalidate every active session after a password change.
    await pool.query('DELETE FROM sessions WHERE user_id = $1', [row.user_id]);

    response.status(200).json({
      data: {
        message: 'Password updated. Please sign in with your new password.',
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
