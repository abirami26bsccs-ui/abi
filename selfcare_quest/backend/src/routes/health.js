import { Router } from 'express';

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
      const readinessError = new Error('Database readiness check failed.', {
        cause: error,
      });
      readinessError.statusCode = 503;
      readinessError.code = 'SERVICE_UNAVAILABLE';
      next(readinessError);
    }
  });

  return router;
}
