import { createHash } from 'node:crypto';

import { ApiError } from '../errors/api_error.js';

export function hashSessionToken(token) {
  return createHash('sha256').update(token).digest('hex');
}

export function createAuthMiddleware(pool) {
  return async function requireAuth(request, _response, next) {
    const header = request.get('authorization');
    if (!header || !header.startsWith('Bearer ')) {
      return next(ApiError.unauthorized());
    }

    const token = header.slice('Bearer '.length).trim();
    if (token.length < 16) {
      return next(ApiError.unauthorized());
    }

    try {
      const tokenHash = hashSessionToken(token);
      const result = await pool.query(
        `
          SELECT u.id, u.email, u.display_name, u.sounds_enabled, s.id AS session_id
          FROM sessions s
          JOIN users u ON u.id = s.user_id
          WHERE s.token_hash = $1 AND s.expires_at > NOW()
        `,
        [tokenHash],
      );

      if (result.rows.length === 0) {
        return next(ApiError.unauthorized('Session is invalid or expired.'));
      }

      const row = result.rows[0];
      request.auth = {
        userId: Number(row.id),
        sessionId: Number(row.session_id),
        tokenHash,
        user: {
          id: String(row.id),
          email: row.email,
          displayName: row.display_name,
          soundsEnabled: Boolean(row.sounds_enabled),
        },
      };
      next();
    } catch (error) {
      next(error);
    }
  };
}
