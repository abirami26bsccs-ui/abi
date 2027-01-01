import assert from 'node:assert/strict';
import test from 'node:test';

import { openDatabase } from '../src/database/database.js';
import {
  listMigrationFiles,
  resolveMigrationsDir,
  runMigrations,
} from '../src/database/migrate.js';

test('backend migration runner discovers canonical SQLite migrations', async () => {
  const directory = resolveMigrationsDir();
  const files = await listMigrationFiles(directory);
  assert.ok(files.includes('001_core_identity_and_settings.sql'));
  assert.ok(files.includes('006_backend_api_support.sql'));
  assert.ok(files.includes('007_completion_and_proof_workflow.sql'));
  assert.ok(files.includes('008_completion_event_history.sql'));
  assert.ok(files.every((name) => name.endsWith('.sql')));
});

test('backend migration runner uses SQLite and applies forward migrations idempotently', async () => {
  const db = openDatabase(':memory:');
  try {
    const applied = await runMigrations(db, resolveMigrationsDir());
    assert.equal(applied.length, 8);
    assert.deepEqual(await runMigrations(db, resolveMigrationsDir()), []);
    assert.ok(
      db
        .prepare(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sessions'",
        )
        .get(),
    );
    assert.ok(
      db
        .prepare(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'proof_metadata'",
        )
        .get(),
    );
  } finally {
    db.close();
  }
});
