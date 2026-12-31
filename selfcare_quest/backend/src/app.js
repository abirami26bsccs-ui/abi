import cors from 'cors';
import express from 'express';
import helmet from 'helmet';

import { errorHandler, notFoundHandler } from './middleware/error_handler.js';
import { createHealthRouter } from './routes/health.js';

export function createApp({ pool, corsOrigins }) {
  const app = express();
  const allowedOrigins = corsOrigins ?? new Set();

  app.disable('x-powered-by');
  app.use(helmet());
  app.use(
    cors({
      origin(origin, callback) {
        callback(null, !origin || allowedOrigins.has(origin));
      },
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    }),
  );
  app.use(express.json({ limit: '100kb' }));

  app.use('/api/v1/health', createHealthRouter(pool));
  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}
