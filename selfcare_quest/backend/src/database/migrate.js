import { readdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { createPool } from './pool.js';

const defaultMigrationsDir = fileURLToPath(
  new URL('../../../database/migrations', import.meta.url),
);

export function resolveMigrationsDir(overrideDir = process.env.MIGRATIONS_DIR) {
  return overrideDir ? path.resolve(overrideDir) : defaultMigrationsDir;
}

export async function listMigrationFiles(migrationsDir = resolveMigrationsDir()) {
  const entries = await readdir(migrationsDir, { withFileTypes: true });
  return entries
    .filter((entry) => entry.isFile() && entry.name.endsWith('.sql'))
    .map((entry) => entry.name)
    .sort((a, b) => a.localeCompare(b));
}

export async function runMigrations({ pool, migrationsDir = resolveMigrationsDir() }) {
  await pool.query(`
    CREATE TABLE IF NOT EXISTS schema_migrations (
      filename TEXT PRIMARY KEY,
      applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    );
  `);

  const appliedResult = await pool.query('SELECT filename FROM schema_migrations');
  const applied = new Set(appliedResult.rows.map((row) => row.filename));
  const files = await listMigrationFiles(migrationsDir);
  const newlyApplied = [];

  for (const filename of files) {
    if (applied.has(filename)) continue;

    const sql = await readFile(path.join(migrationsDir, filename), 'utf8');
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      await client.query(sql);
      await client.query(
        'INSERT INTO schema_migrations (filename) VALUES ($1)',
        [filename],
      );
      await client.query('COMMIT');
      newlyApplied.push(filename);
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  }

  return newlyApplied;
}

const isEntrypoint =
  process.argv[1] &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isEntrypoint) {
  await import('dotenv/config');
  const { env } = await import('../config/env.js');
  const pool = createPool(env.databaseUrl);
  try {
    const applied = await runMigrations({ pool });
    if (applied.length === 0) {
      console.info('Database schema is already up to date.');
    } else {
      console.info(`Applied database migrations: ${applied.join(', ')}`);
    }
  } finally {
    await pool.end();
  }
}
