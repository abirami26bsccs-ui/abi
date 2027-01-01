import 'dotenv/config';

import path from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  applySqliteMigrations,
  listSqliteMigrations,
} from '../../../database/sqlite/migrate.js';
import { env } from '../config/env.js';
import { openDatabase } from './database.js';

export const runMigrations = applySqliteMigrations;
export const listMigrationFiles = listSqliteMigrations;

export function resolveMigrationsDir(overrideDir = env.migrationsDir) {
  return (
    overrideDir ??
    fileURLToPath(new URL('../../../database/sqlite/migrations', import.meta.url))
  );
}

const isEntrypoint =
  process.argv[1] &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isEntrypoint) {
  const db = openDatabase(env.sqliteDbPath);
  try {
    const applied = await runMigrations(db, resolveMigrationsDir());
    if (applied.length === 0) {
      console.info(`SQLite schema at ${env.sqliteDbPath} is already up to date.`);
    } else {
      console.info(
        `Applied SQLite migrations to ${env.sqliteDbPath}: ${applied.join(', ')}`,
      );
    }
  } finally {
    db.close();
  }
}
