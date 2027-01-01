import assert from 'node:assert/strict';
import test from 'node:test';

import { hashSessionToken } from '../src/middleware/auth.js';
import { hashPassword, verifyPassword } from '../src/modules/auth/password.js';
import {
  authHeaders,
  registerUser,
  startTestServer,
} from './sqlite_test_support.js';

test('scrypt password hashes are versioned, salted, and verified safely', async () => {
  const first = await hashPassword('CalmMind2026');
  const second = await hashPassword('CalmMind2026');

  assert.ok(first.startsWith('scrypt$16384$8$1$'));
  assert.notEqual(first, second);
  assert.equal(await verifyPassword('CalmMind2026', first), true);
  assert.equal(await verifyPassword('WrongPass2026', first), false);
  assert.equal(await verifyPassword('CalmMind2026', 'malformed'), false);
});

test('SQLite authentication validates registration, hashes credentials, and rejects duplicates', async () => {
  const context = await startTestServer();

  try {
    const invalid = await fetch(`${context.baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        displayName: 'A',
        email: 'bad-email',
        password: 'short',
      }),
    });
    assert.equal(invalid.status, 400);

    const { response, body } = await registerUser(context.baseUrl, {
      displayName: 'Asha',
      email: 'Asha@Example.com',
      password: 'StrongPassword9',
    });
    assert.equal(response.status, 201);
    const resultJson = JSON.stringify(body);
    assert.ok(!resultJson.includes('StrongPassword9'));
    assert.ok(!resultJson.includes('password_hash'));
    assert.notEqual(
      context.db.prepare('SELECT password_hash FROM users').get().password_hash,
      'StrongPassword9',
    );
    assert.equal(
      await verifyPassword(
        'StrongPassword9',
        context.db.prepare('SELECT password_hash FROM users').get().password_hash,
      ),
      true,
    );

    const tokenHash = context.db
      .prepare('SELECT token_hash FROM sessions')
      .get().token_hash;
    const refreshHash = context.db
      .prepare('SELECT token_hash FROM refresh_tokens')
      .get().token_hash;
    assert.equal(tokenHash, hashSessionToken(body.data.token));
    assert.equal(refreshHash, hashSessionToken(body.data.refreshToken));
    assert.notEqual(tokenHash, body.data.token);

    const duplicate = await registerUser(context.baseUrl, {
      displayName: 'Another',
      email: 'asha@example.com',
      password: 'OtherPassword9',
    });
    assert.equal(duplicate.response.status, 409);
    assert.equal(duplicate.body.error.code, 'EMAIL_EXISTS');

    const login = await fetch(`${context.baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'asha@example.com',
        password: 'StrongPassword9',
      }),
    });
    assert.equal(login.status, 200);
    assert.equal((await login.json()).data.user.email, 'asha@example.com');

    const badLogin = await fetch(`${context.baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'asha@example.com',
        password: 'WrongPassword9',
      }),
    });
    assert.equal(badLogin.status, 401);
  } finally {
    await context.close();
  }
});

test('refresh tokens rotate atomically and reject reuse', async () => {
  const context = await startTestServer();

  try {
    const registered = await registerUser(context.baseUrl, {
      email: 'rotate@example.com',
    });
    const initial = registered.body.data;
    context.db
      .prepare('UPDATE sessions SET expires_at = ?')
      .run(new Date(Date.now() - 1000).toISOString());

    const expiredAccess = await fetch(`${context.baseUrl}/auth/me`, {
      headers: authHeaders(initial.token),
    });
    assert.equal(expiredAccess.status, 401);

    const refresh = await fetch(`${context.baseUrl}/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: initial.refreshToken }),
    });
    assert.equal(refresh.status, 200);
    const rotated = (await refresh.json()).data;
    assert.notEqual(rotated.token, initial.token);
    assert.notEqual(rotated.refreshToken, initial.refreshToken);

    const reuse = await fetch(`${context.baseUrl}/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: initial.refreshToken }),
    });
    assert.equal(reuse.status, 401);
    assert.equal(
      context.db.prepare('SELECT COUNT(*) AS count FROM sessions').get().count,
      1,
    );

    const me = await fetch(`${context.baseUrl}/auth/me`, {
      headers: authHeaders(rotated.token),
    });
    assert.equal(me.status, 200);
  } finally {
    await context.close();
  }
});

test('password reset delivers only through injected mailer, is single-use, and revokes sessions', async () => {
  const emitted = [];
  const logs = [];
  const logger = {
    debug() {},
    info(message, metadata) {
      logs.push({ message, metadata });
    },
    warn(message, metadata) {
      logs.push({ message, metadata });
    },
    error(message, metadata) {
      logs.push({ message, metadata });
    },
  };
  const context = await startTestServer({
    logger,
    sendPasswordResetEmail: async (message) => emitted.push(message),
  });

  try {
    const registered = await registerUser(context.baseUrl, {
      email: 'recover@example.com',
      password: 'OldPassword1',
    });
    const session = registered.body.data;
    const unknown = await fetch(`${context.baseUrl}/auth/forgot-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'nobody@example.com' }),
    });
    const known = await fetch(`${context.baseUrl}/auth/forgot-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'recover@example.com' }),
    });
    assert.equal(unknown.status, 202);
    assert.equal(known.status, 202);
    const unknownBody = await unknown.json();
    assert.deepEqual(await known.json(), unknownBody);
    assert.equal(emitted.length, 1);
    assert.equal(emitted[0].email, 'recover@example.com');
    assert.ok(!JSON.stringify(unknownBody).includes(emitted[0].resetToken));

    const reset = await fetch(`${context.baseUrl}/auth/reset-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        token: emitted[0].resetToken,
        password: 'NewPassword2',
      }),
    });
    assert.equal(reset.status, 200);
    assert.equal(
      context.db.prepare('SELECT COUNT(*) AS count FROM sessions').get().count,
      0,
    );
    assert.equal(
      context.db.prepare('SELECT COUNT(*) AS count FROM refresh_tokens').get().count,
      0,
    );

    const replay = await fetch(`${context.baseUrl}/auth/reset-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        token: emitted[0].resetToken,
        password: 'AnotherPassword3',
      }),
    });
    assert.equal(replay.status, 400);

    const oldSession = await fetch(`${context.baseUrl}/auth/me`, {
      headers: authHeaders(session.token),
    });
    assert.equal(oldSession.status, 401);

    const oldLogin = await fetch(`${context.baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'recover@example.com',
        password: 'OldPassword1',
      }),
    });
    assert.equal(oldLogin.status, 401);
    const newLogin = await fetch(`${context.baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'recover@example.com',
        password: 'NewPassword2',
      }),
    });
    assert.equal(newLogin.status, 200);
    assert.ok(!JSON.stringify(logs).includes(emitted[0].resetToken));
    assert.ok(
      !logs.some((entry) => entry.message === 'password_reset_delivery_failed'),
    );
  } finally {
    await context.close();
  }
});

test('failed reset delivery invalidates the token and never logs its value', async () => {
  const logs = [];
  const context = await startTestServer({
    logger: {
      debug() {},
      info() {},
      warn(message, metadata) {
        logs.push({ message, metadata });
      },
      error() {},
    },
    sendPasswordResetEmail: async ({ resetToken }) => {
      throw new Error(`delivery failed for ${resetToken}`);
    },
  });

  try {
    await registerUser(context.baseUrl, { email: 'failed@example.com' });
    const response = await fetch(`${context.baseUrl}/auth/forgot-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'failed@example.com' }),
    });
    assert.equal(response.status, 202);
    assert.equal(
      context.db.prepare('SELECT COUNT(*) AS count FROM password_reset_tokens WHERE used_at IS NULL').get().count,
      0,
    );
    assert.equal(logs[0].message, 'password_reset_delivery_failed');
    assert.ok(!JSON.stringify(logs).includes('delivery failed for'));
  } finally {
    await context.close();
  }
});
