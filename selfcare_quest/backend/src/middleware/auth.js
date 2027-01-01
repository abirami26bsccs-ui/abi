import { createHash } from 'node:crypto';

import { ApiError } from '../errors/api_error.js';

export function hashSessionToken(token) {
  return createHash('sha256').update(token).digest('hex');
}

export function createAuthMiddleware(db) {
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
      const row = db
        .prepare(
        `
          SELECT u.id, u.email, u.display_name,
                 settings.sounds_enabled, s.id AS session_id
          FROM sessions s
          JOIN users u ON u.id = s.user_id
          JOIN settings ON settings.user_id = u.id
          WHERE s.token_hash = ? AND s.expires_at > ?
        `,
        )
        .get(tokenHash, new Date().toISOString());

      if (!row) {
        return next(ApiError.unauthorized('Session is invalid or expired.'));
      }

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
