import path from 'node:path';
import { fileURLToPath } from 'node:url';

import cors from 'cors';
import express from 'express';
import helmet from 'helmet';

import { createLogger } from './config/logger.js';
import { createAuthMiddleware } from './middleware/auth.js';
import {
  createErrorHandler,
  notFoundHandler,
} from './middleware/error_handler.js';
import { createRequestLogger } from './middleware/request_logger.js';
import { createAuthRouter } from './modules/auth/auth.routes.js';
import { createHabitsRouter } from './modules/habits/habits.routes.js';
import { createProfileRouter } from './modules/profile/profile.routes.js';
import { createProgressRouter } from './modules/progress/progress.routes.js';
import { createProofsRouter } from './modules/proofs/proofs.routes.js';
import { createQuestsRouter } from './modules/quests/quests.routes.js';
import { createRemindersRouter } from './modules/reminders/reminders.routes.js';
import { createRewardsRouter } from './modules/rewards/rewards.routes.js';
import { createHealthRouter } from './routes/health.js';

const defaultProofStorageDir = fileURLToPath(
  new URL('../storage/proofs', import.meta.url),
);

export function createApp({
  pool,
  corsOrigins,
  logger = createLogger({ level: process.env.NODE_ENV === 'test' ? 'silent' : 'info' }),
  accessTokenTtlMinutes = 15,
  refreshTokenTtlDays = 30,
  resetTokenTtlMinutes = 30,
  onPasswordResetRequested,
  proofStorageDir = defaultProofStorageDir,
}) {
  const app = express();
  const allowedOrigins = corsOrigins ?? new Set();
  const requireAuth = createAuthMiddleware(pool);
  const resolvedProofDir = path.resolve(proofStorageDir);

  app.disable('x-powered-by');
  app.use(helmet());
  app.use(createRequestLogger(logger));
  app.use(
    cors({
      origin(origin, callback) {
        callback(null, !origin || allowedOrigins.has(origin));
      },
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization', 'X-Request-Id'],
      exposedHeaders: ['X-Request-Id'],
    }),
  );
  const defaultJsonParser = express.json({ limit: '100kb' });
  app.use((request, response, next) => {
    const isLargeUpload =
      (request.method === 'POST' && request.path === '/api/v1/proofs') ||
      (request.method === 'PUT' && request.path === '/api/v1/profile/avatar');
    if (isLargeUpload) {
      return next();
    }
    return defaultJsonParser(request, response, next);
  });

  const v1 = express.Router();
  v1.get('/', (_request, response) => {
    response.status(200).json({
      data: {
        name: 'SelfCareQuest API',
        version: 'v1',
        endpoints: [
          '/api/v1/health/live',
          '/api/v1/health/ready',
          '/api/v1/auth',
          '/api/v1/profile',
          '/api/v1/reminders',
          '/api/v1/habits',
          '/api/v1/quests',
          '/api/v1/proofs',
          '/api/v1/progress',
          '/api/v1/rewards',
        ],
      },
    });
  });

  v1.use('/health', createHealthRouter(pool));
  v1.use(
    '/auth',
    createAuthRouter({
      pool,
      requireAuth,
      accessTokenTtlMinutes,
      refreshTokenTtlDays,
      resetTokenTtlMinutes,
      onPasswordResetRequested,
    }),
  );
  v1.use(
    '/profile',
    createProfileRouter({
      pool,
      requireAuth,
      proofStorageDir: resolvedProofDir,
    }),
  );
  v1.use('/reminders', createRemindersRouter({ pool, requireAuth }));
  v1.use('/habits', createHabitsRouter({ pool, requireAuth }));
  v1.use('/quests', createQuestsRouter({ pool }));
  v1.use(
    '/proofs',
    createProofsRouter({
      pool,
      requireAuth,
      proofStorageDir: resolvedProofDir,
    }),
  );
  v1.use('/progress', createProgressRouter({ pool, requireAuth }));
  v1.use('/rewards', createRewardsRouter({ pool, requireAuth }));

  app.use('/api/v1', v1);
  app.use(notFoundHandler);
  app.use(createErrorHandler(logger));

  return app;
}
