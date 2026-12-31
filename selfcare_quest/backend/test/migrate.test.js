import assert from 'node:assert/strict';
import test from 'node:test';

import {
  listMigrationFiles,
  resolveMigrationsDir,
  runMigrations,
} from '../src/database/migrate.js';

test('discovers SQL migrations from the separated database directory', async () => {
  const files = await listMigrationFiles(resolveMigrationsDir());
  assert.ok(files.includes('001_initial_schema.sql'));
  assert.ok(files.includes('002_api_features.sql'));
  assert.ok(files.every((name) => name.endsWith('.sql')));
});

test('runMigrations skips already applied files and applies new ones transactionally', async () => {
  const queries = [];
  const client = {
    async query(sql, params) {
      queries.push({ sql: sql.trim(), params });
      return { rows: [] };
    },
    release() {
      queries.push({ sql: 'RELEASE' });
    },
  };
  const pool = {
    async query(sql) {
      if (sql.includes('SELECT filename FROM schema_migrations')) {
        return { rows: [{ filename: '001_initial_schema.sql' }] };
      }
      return { rows: [] };
    },
    async connect() {
      return client;
    },
  };

  const applied = await runMigrations({ pool });
  assert.deepEqual(applied, [
    '002_api_features.sql',
    '003_auth_refresh_and_reset.sql',
    '004_profile_setup.sql',
  ]);
  assert.equal(queries[0].sql, 'BEGIN');
  assert.ok(queries[1].sql.includes('CREATE TABLE IF NOT EXISTS sessions'));
  assert.ok(queries[2].sql.includes('INSERT INTO schema_migrations'));
  assert.deepEqual(queries[2].params, ['002_api_features.sql']);
  assert.equal(queries[3].sql, 'COMMIT');
  assert.equal(queries[4].sql, 'RELEASE');
});
