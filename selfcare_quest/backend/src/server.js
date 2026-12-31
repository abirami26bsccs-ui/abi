import 'dotenv/config';

import { createApp } from './app.js';
import { env } from './config/env.js';
import { createLogger } from './config/logger.js';
import { createPool } from './database/pool.js';

const logger = createLogger({ level: env.logLevel });
const pool = createPool(env.databaseUrl);
const app = createApp({
  pool,
  corsOrigins: env.corsOrigins,
  logger,
  accessTokenTtlMinutes: env.accessTokenTtlMinutes,
  refreshTokenTtlDays: env.refreshTokenTtlDays,
  resetTokenTtlMinutes: env.resetTokenTtlMinutes,
  proofStorageDir: env.proofStorageDir,
  onPasswordResetRequested({ userId, expiresAt }) {
    // Never log the plaintext reset token. Plug in a real mailer provider here.
    logger.info('password_reset_requested', { userId, expiresAt });
  },
});

const server = app.listen(env.port, () => {
  logger.info('server_started', {
    port: env.port,
    nodeEnv: env.nodeEnv,
  });
});

let isShuttingDown = false;

async function shutdown(signal) {
  if (isShuttingDown) return;
  isShuttingDown = true;
  logger.info('server_shutdown_started', { signal });

  server.close(async (error) => {
    if (error) {
      logger.error('http_server_shutdown_failed', { error: error.message });
      process.exitCode = 1;
    }

    try {
      await pool.end();
      logger.info('server_shutdown_completed', { signal });
    } catch (poolError) {
      logger.error('postgres_pool_shutdown_failed', { error: poolError.message });
      process.exitCode = 1;
    }
  });
}

process.on('SIGINT', () => void shutdown('SIGINT'));
process.on('SIGTERM', () => void shutdown('SIGTERM'));
