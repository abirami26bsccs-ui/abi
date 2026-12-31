import 'dotenv/config';

import { createApp } from './app.js';
import { env } from './config/env.js';
import { createPool } from './database/pool.js';

const pool = createPool(env.databaseUrl);
const server = createApp({ pool, corsOrigins: env.corsOrigins }).listen(env.port, () => {
  console.info(`Selfcare Quest API listening on port ${env.port}.`);
});

let isShuttingDown = false;

async function shutdown(signal) {
  if (isShuttingDown) return;
  isShuttingDown = true;
  console.info(`Received ${signal}; shutting down gracefully.`);

  server.close(async (error) => {
    if (error) {
      console.error('HTTP server shutdown failed:', error);
      process.exitCode = 1;
    }

    try {
      await pool.end();
    } catch (poolError) {
      console.error('PostgreSQL pool shutdown failed:', poolError);
      process.exitCode = 1;
    }
  });
}

process.on('SIGINT', () => void shutdown('SIGINT'));
process.on('SIGTERM', () => void shutdown('SIGTERM'));
