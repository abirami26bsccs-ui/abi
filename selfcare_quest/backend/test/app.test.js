import assert from 'node:assert/strict';
import { once } from 'node:events';
import test from 'node:test';

import { createApp } from '../src/app.js';

async function withServer(pool, callback) {
  const server = createApp({ pool }).listen(0);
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
      assert.deepEqual(await response.json(), {
        error: {
          code: 'SERVICE_UNAVAILABLE',
          message: 'An unexpected error occurred.',
        },
      });
    },
  );
});
