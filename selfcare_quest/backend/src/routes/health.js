import { Router } from 'express';

import { ApiError } from '../errors/api_error.js';

export function createHealthRouter(pool) {
  const router = Router();

  router.get('/live', (_request, response) => {
    response.status(200).json({ status: 'ok' });
  });

  router.get('/ready', async (_request, response, next) => {
    try {
      await pool.query('SELECT 1');
      response.status(200).json({ status: 'ok', dependencies: { database: 'ok' } });
    } catch (error) {
      next(
        ApiError.serviceUnavailable('Database readiness check failed.', error),
      );
    }
  });

  return router;
}
