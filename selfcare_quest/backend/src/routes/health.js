import { Router } from 'express';

import { ApiError } from '../errors/api_error.js';

export function createHealthRouter(db) {
  const router = Router();

  router.get('/live', (_request, response) => {
    response.status(200).json({ status: 'ok' });
  });

  router.get('/ready', async (_request, response, next) => {
    try {
      db.prepare('SELECT 1').get();
      const migrationState = db
        .prepare('SELECT MAX(version) AS version FROM schema_migrations')
        .get();
      if (!migrationState?.version) {
        throw new Error('SQLite migrations have not been applied.');
      }
      response.status(200).json({ status: 'ok', dependencies: { database: 'ok' } });
    } catch (error) {
      next(
        ApiError.serviceUnavailable('Database readiness check failed.', error),
      );
    }
  });

  return router;
}
