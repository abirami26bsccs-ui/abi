import assert from 'node:assert/strict';
import { once } from 'node:events';
import test from 'node:test';

import { createApp } from '../src/app.js';
import { createLogger } from '../src/config/logger.js';
import { startTestServer } from './sqlite_test_support.js';

async function withCustomDatabase(db, callback, options = {}) {
  const server = createApp({
    db,
    logger: createLogger({ level: 'silent' }),
    ...options,
  }).listen(0);
  await once(server, 'listening');
  try {
    await callback(`http://127.0.0.1:${server.address().port}`);
  } finally {
    server.close();
    await once(server, 'close');
  }
}

test('liveness does not require a database query', async () => {
  await withCustomDatabase(
    {
      prepare() {
        throw new Error('liveness must not query SQLite');
      },
    },
    async (baseUrl) => {
      const response = await fetch(`${baseUrl}/api/v1/health/live`);
      assert.equal(response.status, 200);
      assert.ok(response.headers.get('x-request-id'));
      assert.deepEqual(await response.json(), { status: 'ok' });
    },
  );
});

test('readiness reports SQLite failures as service unavailable', async () => {
  await withCustomDatabase(
    {
      prepare() {
        throw new Error('database unavailable');
      },
    },
    async (baseUrl) => {
      const response = await fetch(`${baseUrl}/api/v1/health/ready`);
      assert.equal(response.status, 503);
      const body = await response.json();
      assert.equal(body.error.code, 'SERVICE_UNAVAILABLE');
      assert.equal(body.error.message, 'Database readiness check failed.');
      assert.ok(body.error.requestId);
    },
  );
});

test('unknown routes return standardized 404 envelope', async () => {
  const context = await startTestServer();
  try {
    const response = await fetch(`${context.baseUrl}/api/v1/does-not-exist`);
    assert.equal(response.status, 404);
    const body = await response.json();
    assert.equal(body.error.code, 'NOT_FOUND');
    assert.ok(body.error.requestId);
  } finally {
    await context.close();
  }
});

test('CORS allows configured origins and denies others', async () => {
  const context = await startTestServer({
    corsOrigins: new Set(['http://localhost:8080']),
  });
  try {
    const allowed = await fetch(`${context.baseUrl}/health/live`, {
      headers: { Origin: 'http://localhost:8080' },
    });
    assert.equal(
      allowed.headers.get('access-control-allow-origin'),
      'http://localhost:8080',
    );

    const denied = await fetch(`${context.baseUrl}/health/live`, {
      headers: { Origin: 'https://evil.example' },
    });
    assert.equal(denied.headers.get('access-control-allow-origin'), null);
  } finally {
    await context.close();
  }
});

test('structured logger captures request metadata', async () => {
  const entries = [];
  const logger = {
    debug() {},
    info: (message, metadata) => entries.push({ level: 'info', message, ...metadata }),
    warn: (message, metadata) => entries.push({ level: 'warn', message, ...metadata }),
    error: (message, metadata) => entries.push({ level: 'error', message, ...metadata }),
  };
  const context = await startTestServer({ logger });

  try {
    await fetch(`${context.baseUrl.replace('/api/v1', '')}/api/v1`, {
      headers: { 'X-Request-Id': 'test-req-123' },
    });
  } finally {
    await context.close();
  }

  assert.equal(entries.length, 1);
  assert.equal(entries[0].requestId, 'test-req-123');
  assert.equal(entries[0].path, '/api/v1');
  assert.equal(entries[0].statusCode, 200);
});
