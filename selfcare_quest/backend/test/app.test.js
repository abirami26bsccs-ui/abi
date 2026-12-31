import assert from 'node:assert/strict';
import { once } from 'node:events';
import test from 'node:test';

import { createApp } from '../src/app.js';

async function withServer(pool, callback, options = {}) {
  const server = createApp({ pool, ...options }).listen(0);
  await once(server, 'listening');
  const address = server.address();

  try {
    await callback(`http://127.0.0.1:${address.port}`);
  } finally {
    server.close();
    await once(server, 'close');
  }
}

test('liveness does not require a database query', async () => {
  await withServer(
    {
      query() {
        throw new Error('liveness must not query PostgreSQL');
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

test('readiness reports database failures as service unavailable', async () => {
  await withServer(
    {
      async query() {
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
  await withServer({ async query() { return { rows: [] }; } }, async (baseUrl) => {
    const response = await fetch(`${baseUrl}/api/v1/does-not-exist`);
    assert.equal(response.status, 404);
    const body = await response.json();
    assert.equal(body.error.code, 'NOT_FOUND');
    assert.ok(body.error.requestId);
  });
});

test('CORS allows configured origins and denies others', async () => {
  await withServer(
    { async query() { return { rows: [] }; } },
    async (baseUrl) => {
      const allowed = await fetch(`${baseUrl}/api/v1/health/live`, {
        headers: { Origin: 'http://localhost:8080' },
      });
      assert.equal(
        allowed.headers.get('access-control-allow-origin'),
        'http://localhost:8080',
      );

      const denied = await fetch(`${baseUrl}/api/v1/health/live`, {
        headers: { Origin: 'https://evil.example' },
      });
      assert.equal(denied.headers.get('access-control-allow-origin'), null);
    },
    { corsOrigins: new Set(['http://localhost:8080']) },
  );
});

test('structured logger captures request metadata', async () => {
  const entries = [];
  const logger = {
    debug() {},
    info: (message, meta) => entries.push({ level: 'info', message, ...meta }),
    warn: (message, meta) => entries.push({ level: 'warn', message, ...meta }),
    error: (message, meta) => entries.push({ level: 'error', message, ...meta }),
  };

  await withServer(
    { async query() { return { rows: [] }; } },
    async (baseUrl) => {
      await fetch(`${baseUrl}/api/v1`, {
        headers: { 'X-Request-Id': 'test-req-123' },
      });
    },
    { logger },
  );

  assert.equal(entries.length, 1);
  assert.equal(entries[0].requestId, 'test-req-123');
  assert.equal(entries[0].path, '/api/v1');
  assert.equal(entries[0].statusCode, 200);
});
