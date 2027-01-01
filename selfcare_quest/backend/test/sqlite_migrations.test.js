import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

import {
  applySqliteMigrations,
  openSqliteDatabase,
  withTransaction,
} from '../../database/sqlite/migrate.js';

const expectedTables = [
  'users',
  'refresh_tokens',
  'sessions',
  'settings',
  'activities',
  'schedules',
  'reminder_events',
  'completions',
  'proof_metadata',
  'xp_ledger',
  'achievements',
  'user_achievements',
  'password_reset_tokens',
  'reward_claims',
  'completion_events',
];

test('applies all SQLite migrations idempotently with zero seeded rows', async () => {
  const db = openSqliteDatabase(':memory:');
  try {
    const first = await applySqliteMigrations(db);
    assert.deepEqual(first, [
      '001_core_identity_and_settings.sql',
      '002_activities_and_scheduling.sql',
      '003_progression_and_achievements.sql',
      '004_password_reset_tokens.sql',
      '005_profile_setup.sql',
      '006_backend_api_support.sql',
      '007_completion_and_proof_workflow.sql',
      '008_completion_event_history.sql',
    ]);

    const second = await applySqliteMigrations(db);
    assert.deepEqual(second, []);

    const tables = db
      .prepare(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
      )
      .all()
      .map((row) => row.name);

    for (const table of expectedTables) {
      assert.ok(tables.includes(table), `Missing table ${table}`);
      const { count } = db.prepare(`SELECT COUNT(*) AS count FROM ${table}`).get();
      assert.equal(count, 0, `Table ${table} must contain no seeded rows`);
    }

    const indexes = db
      .prepare("SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'")
      .all()
      .map((row) => row.name);
    assert.ok(indexes.length >= 14, `Expected >= 14 explicit indexes, got ${indexes.length}`);
  } finally {
    db.close();
  }
});

test('enforces foreign keys, composite ownership, unique constraints, checks, and cascades', async () => {
  const db = openSqliteDatabase(':memory:');
  try {
    await applySqliteMigrations(db);

    const userA = Number(
      db
        .prepare(
          'INSERT INTO users (email, display_name, password_hash) VALUES (?, ?, ?)',
        )
        .run('alice@example.com', 'Alice', 'hash-a').lastInsertRowid,
    );
    const userB = Number(
      db
        .prepare(
          'INSERT INTO users (email, display_name, password_hash) VALUES (?, ?, ?)',
        )
        .run('bob@example.com', 'Bob', 'hash-b').lastInsertRowid,
    );

    // Case-insensitive unique email
    assert.throws(() =>
      db
        .prepare(
          'INSERT INTO users (email, display_name, password_hash) VALUES (?, ?, ?)',
        )
        .run('ALICE@EXAMPLE.COM', 'Dup', 'hash-x'),
    );

    // Invalid theme_mode CHECK
    assert.throws(() =>
      db
        .prepare('INSERT INTO settings (user_id, theme_mode) VALUES (?, ?)')
        .run(userA, 'neon'),
    );
    db.prepare('INSERT INTO settings (user_id, theme_mode) VALUES (?, ?)').run(
      userA,
      'light',
    );

    // Unique refresh token hash
    const tokenHash = 'a'.repeat(64);
    db.prepare(
      'INSERT INTO refresh_tokens (user_id, token_hash, expires_at) VALUES (?, ?, ?)',
    ).run(userA, tokenHash, '2027-01-01T00:00:00.000Z');
    assert.throws(() =>
      db
        .prepare(
          'INSERT INTO refresh_tokens (user_id, token_hash, expires_at) VALUES (?, ?, ?)',
        )
        .run(userB, tokenHash, '2027-01-01T00:00:00.000Z'),
    );

    const activityA = Number(
      db
        .prepare('INSERT INTO activities (user_id, title, xp_reward) VALUES (?, ?, ?)')
        .run(userA, 'Hydrate', 15).lastInsertRowid,
    );

    // Cross-user schedule rejected by composite FK (activity_id, user_id)
    assert.throws(() =>
      db
        .prepare(
          'INSERT INTO schedules (activity_id, user_id, scheduled_for) VALUES (?, ?, ?)',
        )
        .run(activityA, userB, '2027-01-01T08:00:00.000Z'),
    );

    // Invalid recurrence_rule CHECK
    assert.throws(() =>
      db
        .prepare(
          'INSERT INTO schedules (activity_id, user_id, scheduled_for, recurrence_rule) VALUES (?, ?, ?, ?)',
        )
        .run(activityA, userA, '2027-01-01T08:00:00.000Z', 'hourly'),
    );

    const scheduleA = Number(
      db
        .prepare(
          'INSERT INTO schedules (activity_id, user_id, scheduled_for, recurrence_rule) VALUES (?, ?, ?, ?)',
        )
        .run(activityA, userA, '2027-01-01T08:00:00.000Z', 'daily')
        .lastInsertRowid,
    );

    const eventA = Number(
      db
        .prepare(
          'INSERT INTO reminder_events (schedule_id, activity_id, user_id, scheduled_at) VALUES (?, ?, ?, ?)',
        )
        .run(scheduleA, activityA, userA, '2027-01-01T08:00:00.000Z')
        .lastInsertRowid,
    );

    // Duplicate reminder occurrence rejected by UNIQUE(schedule_id, scheduled_at)
    assert.throws(() =>
      db
        .prepare(
          'INSERT INTO reminder_events (schedule_id, activity_id, user_id, scheduled_at) VALUES (?, ?, ?, ?)',
        )
        .run(scheduleA, activityA, userA, '2027-01-01T08:00:00.000Z'),
    );

    const completionA = Number(
      db
        .prepare(
          'INSERT INTO completions (user_id, activity_id, reminder_event_id, completed_at) VALUES (?, ?, ?, ?)',
        )
        .run(userA, activityA, eventA, '2027-01-01T08:05:00.000Z')
        .lastInsertRowid,
    );

    // Duplicate completion for same reminder_event rejected
    assert.throws(() =>
      db
        .prepare(
          'INSERT INTO completions (user_id, activity_id, reminder_event_id, completed_at) VALUES (?, ?, ?, ?)',
        )
        .run(userA, activityA, eventA, '2027-01-01T08:06:00.000Z'),
    );

    // Proof metadata CHECK mime_type and ON DELETE SET NULL
    assert.throws(() =>
      db
        .prepare(
          'INSERT INTO proof_metadata (user_id, completion_id, activity_id, title, storage_key, mime_type, size_bytes) VALUES (?, ?, ?, ?, ?, ?, ?)',
        )
        .run(userA, completionA, activityA, 'Bad', 'key-1', 'image/gif', 100),
    );
    db.prepare(
      'INSERT INTO proof_metadata (user_id, completion_id, activity_id, title, storage_key, mime_type, size_bytes) VALUES (?, ?, ?, ?, ?, ?, ?)',
    ).run(userA, completionA, activityA, 'Glass', 'key-ok', 'image/png', 1024);

    // XP ledger CHECK delta_xp <> 0 and UNIQUE idempotency_key
    assert.throws(() =>
      db
        .prepare(
          'INSERT INTO xp_ledger (user_id, completion_id, delta_xp, reason, idempotency_key) VALUES (?, ?, ?, ?, ?)',
        )
        .run(userA, completionA, 0, 'noop', 'xp-0'),
    );
    db.prepare(
      'INSERT INTO xp_ledger (user_id, completion_id, delta_xp, reason, idempotency_key) VALUES (?, ?, ?, ?, ?)',
    ).run(userA, completionA, 15, 'activity_completed', `completion:${completionA}`);
    assert.throws(() =>
      db
        .prepare(
          'INSERT INTO xp_ledger (user_id, completion_id, delta_xp, reason, idempotency_key) VALUES (?, ?, ?, ?, ?)',
        )
        .run(userA, completionA, 15, 'activity_completed', `completion:${completionA}`),
    );

    // Deleting reminder_event sets completion.reminder_event_id to NULL while preserving completion
    db.prepare('DELETE FROM reminder_events WHERE id = ?').run(eventA);
    const preserved = db
      .prepare('SELECT user_id, activity_id, reminder_event_id FROM completions WHERE id = ?')
      .get(completionA);
    assert.equal(preserved.user_id, userA);
    assert.equal(preserved.activity_id, activityA);
    assert.equal(preserved.reminder_event_id, null);

    // Deleting user cascades owned rows cleanly
    db.prepare('DELETE FROM users WHERE id = ?').run(userA);
    for (const table of ['refresh_tokens', 'settings', 'activities', 'schedules', 'completions', 'proof_metadata', 'xp_ledger', 'completion_events']) {
      const { count } = db.prepare(`SELECT COUNT(*) AS count FROM ${table}`).get();
      assert.equal(count, 0, `Expected ${table} to cascade delete for userA`);
    }
  } finally {
    db.close();
  }
});

test('withTransaction rolls back all changes on error', async () => {
  const db = openSqliteDatabase(':memory:');
  try {
    await applySqliteMigrations(db);
    assert.throws(() =>
      withTransaction(db, () => {
        db.prepare(
          'INSERT INTO users (email, display_name, password_hash) VALUES (?, ?, ?)',
        ).run('rollback@example.com', 'Rollback', 'hash');
        throw new Error('simulated failure');
      }),
    );
    const { count } = db.prepare('SELECT COUNT(*) AS count FROM users').get();
    assert.equal(count, 0);
  } finally {
    db.close();
  }
});

test('rejects modified checksums for already-applied migrations', async () => {
  const artifacts = path.join(path.dirname(fileURLToPath(import.meta.url)), '.artifacts');
  const tempDir = path.join(artifacts, randomUUID());
  await mkdir(tempDir, { recursive: true });
  const migrationFile = path.join(tempDir, '001_test.sql');
  const db = openSqliteDatabase(':memory:');
  try {
    await writeFile(migrationFile, 'CREATE TABLE sample_items (id INTEGER PRIMARY KEY);');
    await applySqliteMigrations(db, tempDir);

    const original = await readFile(migrationFile, 'utf8');
    await writeFile(migrationFile, `${original}\n-- tampered`);
    await assert.rejects(
      () => applySqliteMigrations(db, tempDir),
      /checksum mismatch/i,
    );
  } finally {
    db.close();
    await rm(tempDir, { recursive: true, force: true });
  }
});
