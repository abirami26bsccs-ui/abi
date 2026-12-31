import assert from 'node:assert/strict';
import { once } from 'node:events';
import test from 'node:test';

import { createApp } from '../src/app.js';
import { hashSessionToken } from '../src/middleware/auth.js';
import { hashPassword, verifyPassword } from '../src/modules/auth/password.js';

function createAuthPool({ simulateDuplicateRace = false } = {}) {
  let nextId = 1;
  const users = [];
  const sessions = [];

  return {
    users,
    sessions,
    async query(rawSql, params = []) {
      const sql = rawSql.replace(/\s+/g, ' ').trim();

      if (sql.startsWith('SELECT id FROM users WHERE LOWER(email) = $1')) {
        if (simulateDuplicateRace) return { rows: [] };
        return {
          rows: users
            .filter((u) => u.email.toLowerCase() === params[0])
            .map((u) => ({ id: u.id })),
        };
      }

      if (sql.startsWith('INSERT INTO users')) {
        if (simulateDuplicateRace && users.some((u) => u.email === params[0])) {
          const error = new Error('duplicate key value violates unique constraint');
          error.code = '23505';
          throw error;
        }
        const user = {
          id: nextId++,
          email: params[0],
          display_name: params[1],
          password_hash: params[2],
          sounds_enabled: true,
          created_at: new Date(),
        };
        users.push(user);
        return { rows: [user] };
      }

      if (sql.includes('FROM users WHERE LOWER(email) = $1')) {
        return { rows: users.filter((u) => u.email.toLowerCase() === params[0]) };
      }

      if (sql.startsWith('INSERT INTO sessions')) {
        sessions.push({
          id: nextId++,
          user_id: Number(params[0]),
          token_hash: params[1],
          expires_at: new Date(params[2]),
        });
        return { rows: [] };
      }

      if (sql.includes('FROM sessions s JOIN users u')) {
        const session = sessions.find(
          (s) => s.token_hash === params[0] && s.expires_at.getTime() > Date.now(),
        );
        if (!session) return { rows: [] };
        const user = users.find((u) => u.id === session.user_id);
        return { rows: user ? [{ ...user, session_id: session.id }] : [] };
      }

      if (sql.startsWith('DELETE FROM sessions WHERE id = $1')) {
        const idx = sessions.findIndex((s) => s.id === Number(params[0]));
        if (idx >= 0) sessions.splice(idx, 1);
        return { rows: [] };
      }

      throw new Error(`Unhandled query: ${sql}`);
    },
  };
}

async function withAuthServer(pool, callback) {
  const server = createApp({ pool }).listen(0);
  await once(server, 'listening');
  try {
    await callback(`http://127.0.0.1:${server.address().port}/api/v1`);
  } finally {
    server.close();
    await once(server, 'close');
  }
}

test('scrypt password hashes are versioned, salted, and verified safely', async () => {
  const first = await hashPassword('CalmMind2026');
  const second = await hashPassword('CalmMind2026');

  assert.ok(first.startsWith('scrypt$16384$8$1$'));
  assert.notEqual(first, second);
  assert.equal(await verifyPassword('CalmMind2026', first), true);
  assert.equal(await verifyPassword('WrongPass2026', first), false);
  assert.equal(await verifyPassword('CalmMind2026', 'malformed'), false);
});

test('registration validates name, email, and password complexity', async () => {
  const pool = createAuthPool();
  await withAuthServer(pool, async (baseUrl) => {
    const cases = [
      { email: 'asha@example.com', password: 'Password1' }, // missing name
      { displayName: 'A', email: 'asha@example.com', password: 'Password1' }, // short name
      { displayName: 'Asha', email: 'invalid-email', password: 'Password1' }, // bad email
      { displayName: 'Asha', email: 'asha@example.com', password: 'short1' }, // too short
      { displayName: 'Asha', email: 'asha@example.com', password: 'onlyletters' }, // no digit
      { displayName: 'Asha', email: 'asha@example.com', password: '1234567890' }, // no letter
    ];

    for (const payload of cases) {
      const response = await fetch(`${baseUrl}/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      assert.equal(response.status, 400);
      const body = await response.json();
      assert.equal(body.error.code, 'VALIDATION_ERROR');
    }
    assert.equal(pool.users.length, 0);
  });
});

test('registration hashes password, stores hashed token, handles duplicates & expiry', async () => {
  const pool = createAuthPool();
  await withAuthServer(pool, async (baseUrl) => {
    const rawPassword = 'StrongPassword9';
    const register = await fetch(`${baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        displayName: 'Asha',
        email: 'Asha@Example.com',
        password: rawPassword,
      }),
    });
    assert.equal(register.status, 201);
    const body = await register.json();
    const rawJson = JSON.stringify(body);
    assert.equal(body.data.tokenType, 'Bearer');
    assert.ok(!rawJson.includes(rawPassword));
    assert.ok(!rawJson.includes('passwordHash'));
    assert.ok(!rawJson.includes('password_hash'));

    // Password stored hashed, never plaintext
    assert.notEqual(pool.users[0].password_hash, rawPassword);
    assert.equal(await verifyPassword(rawPassword, pool.users[0].password_hash), true);

    // Token stored strictly as SHA-256 hash
    assert.notEqual(pool.sessions[0].token_hash, body.data.token);
    assert.equal(pool.sessions[0].token_hash, hashSessionToken(body.data.token));

    // Case-insensitive duplicate rejected with EMAIL_EXISTS
    const dup = await fetch(`${baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        displayName: 'Asha Again',
        email: 'asha@example.com',
        password: 'OtherPassword9',
      }),
    });
    assert.equal(dup.status, 409);
    assert.equal((await dup.json()).error.code, 'EMAIL_EXISTS');

    // Valid token accesses /auth/me
    const me = await fetch(`${baseUrl}/auth/me`, {
      headers: { Authorization: `Bearer ${body.data.token}` },
    });
    assert.equal(me.status, 200);

    // Expired token is rejected
    pool.sessions[0].expires_at = new Date(Date.now() - 1000);
    const expired = await fetch(`${baseUrl}/auth/me`, {
      headers: { Authorization: `Bearer ${body.data.token}` },
    });
    assert.equal(expired.status, 401);
  });
});

test('registration maps concurrent unique-constraint race (23505) to 409 EMAIL_EXISTS', async () => {
  const pool = createAuthPool({ simulateDuplicateRace: true });
  await withAuthServer(pool, async (baseUrl) => {
    const first = await fetch(`${baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        displayName: 'Asha',
        email: 'asha@example.com',
        password: 'StrongPassword9',
      }),
    });
    assert.equal(first.status, 201);

    const race = await fetch(`${baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        displayName: 'Asha',
        email: 'asha@example.com',
        password: 'StrongPassword9',
      }),
    });
    assert.equal(race.status, 409);
    assert.equal((await race.json()).error.code, 'EMAIL_EXISTS');
  });
});
