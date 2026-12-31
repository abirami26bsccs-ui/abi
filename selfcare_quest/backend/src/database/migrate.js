import 'dotenv/config';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

import { env } from '../config/env.js';
import { createPool } from './pool.js';

const migrationPath = new URL('./migrations/001_initial_schema.sql', import.meta.url);
const migrationSql = await readFile(fileURLToPath(migrationPath), 'utf8');
const pool = createPool(env.databaseUrl);

try {
  await pool.query(migrationSql);
  console.info('Database migrations applied.');
} finally {
  await pool.end();
}
