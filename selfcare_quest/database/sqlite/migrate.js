import { createHash } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'node:url';

const defaultMigrationsDir = fileURLToPath(
  new URL('./migrations', import.meta.url),
);

export function openSqliteDatabase(dbPath = ':memory:') {
  const db = new DatabaseSync(dbPath);
  db.exec('PRAGMA foreign_keys = ON;');
  if (dbPath !== ':memory:') {
    db.exec('PRAGMA journal_mode = WAL;');
  }
  db.exec('PRAGMA busy_timeout = 5000;');
  return db;
}

export function withTransaction(db, callback) {
  db.exec('BEGIN IMMEDIATE;');
  try {
    const result = callback(db);
    db.exec('COMMIT;');
    return result;
  } catch (error) {
    db.exec('ROLLBACK;');
    throw error;
  }
}

export async function listSqliteMigrations(migrationsDir = defaultMigrationsDir) {
  const entries = await readdir(migrationsDir, { withFileTypes: true });
  return entries
    .filter((entry) => entry.isFile() && /^\d+_.+\.sql$/.test(entry.name))
    .map((entry) => entry.name)
    .sort((a, b) => a.localeCompare(b));
}

function sha256(content) {
  return createHash('sha256').update(content).digest('hex');
}

export async function applySqliteMigrations(
  db,
  migrationsDir = defaultMigrationsDir,
) {
  db.exec('PRAGMA foreign_keys = ON;');
  db.exec(`
    CREATE TABLE IF NOT EXISTS schema_migrations (
      version INTEGER PRIMARY KEY,
      filename TEXT NOT NULL UNIQUE,
      checksum TEXT NOT NULL,
      applied_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
    );
  `);

  const appliedRows = db
    .prepare('SELECT version, filename, checksum FROM schema_migrations')
    .all();
  const appliedByFilename = new Map(
    appliedRows.map((row) => [row.filename, row]),
  );

  const files = await listSqliteMigrations(migrationsDir);
  const newlyApplied = [];

  for (const filename of files) {
    const version = Number(filename.split('_', 1)[0]);
    const sql = await readFile(path.join(migrationsDir, filename), 'utf8');
    const checksum = sha256(sql);
    const existing = appliedByFilename.get(filename);

    if (existing) {
      if (existing.checksum !== checksum) {
        throw new Error(
          `Migration checksum mismatch for "${filename}". Applied migrations must not be edited.`,
        );
      }
      continue;
    }

    withTransaction(db, () => {
      db.exec(sql);
      db.prepare(
        'INSERT INTO schema_migrations (version, filename, checksum) VALUES (?, ?, ?)',
      ).run(version, filename, checksum);
    });
    newlyApplied.push(filename);
  }

  return newlyApplied;
}

const isEntrypoint =
  process.argv[1] &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isEntrypoint) {
  const dbPath =
    process.env.SQLITE_DB_PATH ??
    fileURLToPath(new URL('./selfcare_quest.db', import.meta.url));
  const db = openSqliteDatabase(dbPath);
  try {
    const applied = await applySqliteMigrations(db);
    if (applied.length === 0) {
      console.info(`SQLite schema at ${dbPath} is already up to date.`);
    } else {
      console.info(
        `Applied SQLite migrations to ${dbPath}: ${applied.join(', ')}`,
      );
    }
  } finally {
    db.close();
  }
}
