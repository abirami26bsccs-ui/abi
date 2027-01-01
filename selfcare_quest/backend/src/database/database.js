import { mkdirSync } from 'node:fs';
import path from 'node:path';

import {
  applySqliteMigrations,
  openSqliteDatabase,
} from '../../../database/sqlite/migrate.js';

export function openDatabase(dbPath) {
  if (dbPath !== ':memory:') {
    mkdirSync(path.dirname(path.resolve(dbPath)), { recursive: true });
  }
  return openSqliteDatabase(dbPath);
}

export async function initializeDatabase(db, migrationsDir) {
  return applySqliteMigrations(db, migrationsDir);
}
