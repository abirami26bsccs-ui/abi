import { randomBytes } from 'node:crypto';

import { Router } from 'express';

import { withTransaction } from '../../../../database/sqlite/migrate.js';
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
    createdAt: row.created_at,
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

function createSession(db, userId, accessTokenTtlMinutes, refreshTokenTtlDays) {
  const pair = generateTokenPair(accessTokenTtlMinutes, refreshTokenTtlDays);
  const inserted = db
    .prepare(
      'INSERT INTO sessions (user_id, token_hash, expires_at) VALUES (?, ?, ?)',
    )
    .run(userId, pair.tokenHash, pair.expiresAt);
  db.prepare(
    `INSERT INTO refresh_tokens
       (user_id, token_hash, session_id, expires_at)
     VALUES (?, ?, ?, ?)`,
  ).run(userId, pair.refreshTokenHash, inserted.lastInsertRowid, pair.refreshExpiresAt);

  return {
    token: pair.token,
    tokenType: 'Bearer',
    expiresAt: pair.expiresAt,
    refreshToken: pair.refreshToken,
    refreshExpiresAt: pair.refreshExpiresAt,
  };
}

function isDuplicateEmail(error) {
  return /UNIQUE constraint failed:\s*users\.email/i.test(error?.message ?? '');
}

const staleRefreshToken = Symbol('stale refresh token');

export function createAuthRouter({
  db,
  requireAuth,
  accessTokenTtlMinutes = 15,
  refreshTokenTtlDays = 30,
  resetTokenTtlMinutes = 30,
  sendPasswordResetEmail,
  logger,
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

    const existing = db
      .prepare('SELECT id FROM users WHERE email = ?')
      .get(email);
    if (existing) {
      throw ApiError.conflict(
        'An account with this email already exists.',
        'EMAIL_EXISTS',
      );
    }

    const passwordHash = await hashPassword(password);
    let user;
    let session;
    try {
      withTransaction(db, () => {
        user = db
          .prepare(
            `INSERT INTO users (email, display_name, password_hash)
             VALUES (?, ?, ?)
             RETURNING id, email, display_name, created_at`,
          )
          .get(email, displayName, passwordHash);
        db.prepare('INSERT INTO settings (user_id) VALUES (?)').run(user.id);
        user.sounds_enabled = 1;
        session = createSession(
          db,
          user.id,
          accessTokenTtlMinutes,
          refreshTokenTtlDays,
        );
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

    response.status(201).json({ data: { ...session, user: mapUser(user) } });
  });

  router.post('/login', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const email = requireEmail(body.email);
    const password = requirePassword(body.password);
    const row = db
      .prepare(
        `SELECT u.id, u.email, u.display_name, u.password_hash, u.created_at,
                s.sounds_enabled
         FROM users u
         JOIN settings s ON s.user_id = u.id
         WHERE u.email = ?`,
      )
      .get(email);

    const valid = row ? await verifyPassword(password, row.password_hash) : false;
    if (!valid) {
      throw ApiError.unauthorized('Email or password is incorrect.');
    }

    const session = withTransaction(db, () =>
      createSession(db, row.id, accessTokenTtlMinutes, refreshTokenTtlDays),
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
    const row = db
      .prepare(
        `SELECT s.id AS session_id, rt.id AS refresh_id,
                u.id, u.email, u.display_name, u.created_at,
                settings.sounds_enabled
         FROM refresh_tokens rt
         JOIN sessions s ON s.id = rt.session_id
         JOIN users u ON u.id = s.user_id
         JOIN settings ON settings.user_id = u.id
         WHERE rt.token_hash = ? AND rt.revoked_at IS NULL
           AND rt.expires_at > ?`,
      )
      .get(refreshHash, new Date().toISOString());

    if (!row) {
      throw ApiError.unauthorized('Refresh token is invalid or expired.');
    }

    const rotated = generateTokenPair(
      accessTokenTtlMinutes,
      refreshTokenTtlDays,
    );
    let updated = false;
    try {
      updated = withTransaction(db, () => {
        const sessionChange = db
          .prepare(
            'UPDATE sessions SET token_hash = ?, expires_at = ? WHERE id = ?',
          )
          .run(rotated.tokenHash, rotated.expiresAt, row.session_id);
        const refreshChange = db
          .prepare(
            `UPDATE refresh_tokens
             SET token_hash = ?, expires_at = ?
             WHERE id = ? AND token_hash = ? AND revoked_at IS NULL`,
          )
          .run(
            rotated.refreshTokenHash,
            rotated.refreshExpiresAt,
            row.refresh_id,
            refreshHash,
          );
        if (sessionChange.changes !== 1 || refreshChange.changes !== 1) {
          throw staleRefreshToken;
        }
        return true;
      });
    } catch (error) {
      if (error !== staleRefreshToken) throw error;
    }

    if (!updated) {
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
    const user = db
      .prepare('SELECT id, email FROM users WHERE email = ?')
      .get(email);

    if (user && typeof sendPasswordResetEmail === 'function') {
      const resetToken = randomBytes(32).toString('base64url');
      const tokenHash = hashSessionToken(resetToken);
      const expiresAt = new Date(
        Date.now() + resetTokenTtlMinutes * 60 * 1000,
      ).toISOString();

      withTransaction(db, () => {
        db.prepare(
          `UPDATE password_reset_tokens
           SET used_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
           WHERE user_id = ? AND used_at IS NULL`,
        ).run(user.id);
        db.prepare(
          `INSERT INTO password_reset_tokens (user_id, token_hash, expires_at)
           VALUES (?, ?, ?)`,
        ).run(user.id, tokenHash, expiresAt);
      });

      try {
        await sendPasswordResetEmail({ email: user.email, resetToken, expiresAt });
      } catch (error) {
        db.prepare(
          `UPDATE password_reset_tokens
           SET used_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
           WHERE token_hash = ? AND used_at IS NULL`,
        ).run(tokenHash);
        logger?.warn('password_reset_delivery_failed', {
          userId: String(user.id),
          errorCode: error?.code ?? 'MAIL_DELIVERY_ERROR',
        });
      }
    } else if (user) {
      logger?.warn('password_reset_delivery_unavailable', {
        userId: String(user.id),
      });
    }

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
    const current = db
      .prepare(
        `SELECT id, user_id
         FROM password_reset_tokens
         WHERE token_hash = ? AND used_at IS NULL AND expires_at > ?`,
      )
      .get(tokenHash, new Date().toISOString());

    if (!current) {
      throw new ApiError(
        400,
        'INVALID_RESET_TOKEN',
        'Reset token is invalid or expired.',
      );
    }

    const passwordHash = await hashPassword(newPassword);
    const changed = withTransaction(db, () => {
      const stillValid = db
        .prepare(
          `SELECT id, user_id
           FROM password_reset_tokens
           WHERE id = ? AND token_hash = ? AND used_at IS NULL AND expires_at > ?`,
        )
        .get(current.id, tokenHash, new Date().toISOString());
      if (!stillValid) return false;

      db.prepare(
        `UPDATE users
         SET password_hash = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
         WHERE id = ?`,
      ).run(passwordHash, stillValid.user_id);
      db.prepare(
        `UPDATE password_reset_tokens
         SET used_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
         WHERE id = ?`,
      ).run(stillValid.id);
      db.prepare('DELETE FROM sessions WHERE user_id = ?').run(stillValid.user_id);
      return true;
    });

    if (!changed) {
      throw new ApiError(
        400,
        'INVALID_RESET_TOKEN',
        'Reset token is invalid or expired.',
      );
    }

    response.status(200).json({
      data: {
        message: 'Password updated. Please sign in with your new password.',
      },
    });
  });

  router.post('/logout', requireAuth, async (request, response) => {
    db.prepare('DELETE FROM sessions WHERE id = ? AND user_id = ?').run(
      request.auth.sessionId,
      request.auth.userId,
    );
    response.status(204).end();
  });

  router.get('/me', requireAuth, async (request, response) => {
    response.status(200).json({ data: { user: request.auth.user } });
  });

  return router;
}
