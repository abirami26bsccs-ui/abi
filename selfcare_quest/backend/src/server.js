import 'dotenv/config';

import { createApp } from './app.js';
import { env } from './config/env.js';
import { createLogger } from './config/logger.js';
import { openDatabase, initializeDatabase } from './database/database.js';
import { createPasswordResetMailer } from './modules/auth/password_reset_mailer.js';

const logger = createLogger({ level: env.logLevel });
const db = openDatabase(env.sqliteDbPath);

try {
  const applied = await initializeDatabase(db, env.migrationsDir);
  if (applied.length > 0) {
    logger.info('sqlite_migrations_applied', {
      migrations: applied,
      databasePath: env.sqliteDbPath,
    });
  }
} catch (error) {
  logger.error('sqlite_initialization_failed', { error: error.message });
  db.close();
  process.exitCode = 1;
  throw error;
}

const app = createApp({
  db,
  corsOrigins: env.corsOrigins,
  logger,
  accessTokenTtlMinutes: env.accessTokenTtlMinutes,
  refreshTokenTtlDays: env.refreshTokenTtlDays,
  resetTokenTtlMinutes: env.resetTokenTtlMinutes,
  sendPasswordResetEmail: createPasswordResetMailer(env.smtp),
  proofStorageDir: env.proofStorageDir,
});

const server = app.listen(env.port, () => {
  logger.info('server_started', {
    port: env.port,
    nodeEnv: env.nodeEnv,
  });
});

let isShuttingDown = false;

function shutdown(signal) {
  if (isShuttingDown) return;
  isShuttingDown = true;
  logger.info('server_shutdown_started', { signal });

  server.close((error) => {
    if (error) {
      logger.error('http_server_shutdown_failed', { error: error.message });
      process.exitCode = 1;
    }

    try {
      db.close();
      logger.info('server_shutdown_completed', { signal });
    } catch (databaseError) {
      logger.error('sqlite_shutdown_failed', { error: databaseError.message });
      process.exitCode = 1;
    }
  });
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
