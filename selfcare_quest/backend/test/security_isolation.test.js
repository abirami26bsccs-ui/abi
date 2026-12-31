import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

import { createApp } from '../src/app.js';

function createSecurityPool() {
  let nextId = 1;
  const users = [];
  const sessions = [];
  const resetTokens = [];
  const reminders = [];
  const habits = [];
  const proofs = [];
  const rewardClaims = [];

  return {
    users,
    sessions,
    resetTokens,
    async query(rawSql, params = []) {
      const sql = rawSql.replace(/\s+/g, ' ').trim();

      if (sql.startsWith('SELECT id, email FROM users WHERE LOWER(email) = $1')) {
        return {
          rows: users
            .filter((u) => u.email.toLowerCase() === params[0])
            .map((u) => ({ id: u.id, email: u.email })),
        };
      }

      if (sql.startsWith('SELECT id FROM users WHERE LOWER(email) = $1')) {
        return {
          rows: users
            .filter((u) => u.email.toLowerCase() === params[0])
            .map((u) => ({ id: u.id })),
        };
      }

      if (sql.startsWith('INSERT INTO users')) {
        const user = {
          id: nextId++,
          email: params[0],
          display_name: params[1],
          password_hash: params[2],
          sounds_enabled: true,
          created_at: new Date(),
          updated_at: new Date(),
        };
        users.push(user);
        return { rows: [user] };
      }

      if (sql.includes('FROM users WHERE LOWER(email) = $1')) {
        return { rows: users.filter((u) => u.email.toLowerCase() === params[0]) };
      }

      if (sql.startsWith('UPDATE users SET password_hash = $1')) {
        const user = users.find((u) => u.id === Number(params[1]));
        if (user) user.password_hash = params[0];
        return { rows: [] };
      }

      if (sql.startsWith('INSERT INTO sessions')) {
        sessions.push({
          id: nextId++,
          user_id: Number(params[0]),
          token_hash: params[1],
          expires_at: new Date(params[2]),
          refresh_token_hash: params[3],
          refresh_expires_at: new Date(params[4]),
        });
        return { rows: [] };
      }

      if (sql.includes('WHERE s.refresh_token_hash = $1')) {
        const session = sessions.find(
          (s) =>
            s.refresh_token_hash === params[0] &&
            s.refresh_expires_at.getTime() > Date.now(),
        );
        if (!session) return { rows: [] };
        const user = users.find((u) => u.id === session.user_id);
        return { rows: user ? [{ ...user, session_id: session.id }] : [] };
      }

      if (sql.startsWith('UPDATE sessions SET token_hash = $1')) {
        const session = sessions.find(
          (s) =>
            s.id === Number(params[4]) && s.refresh_token_hash === params[5],
        );
        if (!session) return { rows: [] };
        session.token_hash = params[0];
        session.expires_at = new Date(params[1]);
        session.refresh_token_hash = params[2];
        session.refresh_expires_at = new Date(params[3]);
        return { rows: [{ id: session.id }] };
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

      if (sql.startsWith('DELETE FROM sessions WHERE user_id = $1')) {
        for (let i = sessions.length - 1; i >= 0; i -= 1) {
          if (sessions[i].user_id === Number(params[0])) sessions.splice(i, 1);
        }
        return { rows: [] };
      }

      if (sql.startsWith('UPDATE password_reset_tokens SET used_at = NOW() WHERE user_id = $1')) {
        for (const rt of resetTokens) {
          if (rt.user_id === Number(params[0]) && rt.used_at === null) {
            rt.used_at = new Date();
          }
        }
        return { rows: [] };
      }

      if (sql.startsWith('INSERT INTO password_reset_tokens')) {
        resetTokens.push({
          id: nextId++,
          user_id: Number(params[0]),
          token_hash: params[1],
          expires_at: new Date(params[2]),
          used_at: null,
        });
        return { rows: [] };
      }

      if (sql.includes('FROM password_reset_tokens WHERE token_hash = $1')) {
        return {
          rows: resetTokens.filter(
            (rt) =>
              rt.token_hash === params[0] &&
              rt.used_at === null &&
              rt.expires_at.getTime() > Date.now(),
          ),
        };
      }

      if (sql.startsWith('UPDATE password_reset_tokens SET used_at = NOW() WHERE id = $1')) {
        const rt = resetTokens.find((item) => item.id === Number(params[0]));
        if (rt) rt.used_at = new Date();
        return { rows: [] };
      }

      if (sql.startsWith('INSERT INTO reminders')) {
        const r = {
          id: nextId++,
          user_id: Number(params[0]),
          title: params[1],
          scheduled_at: new Date(params[2]),
          completed_at: null,
          created_at: new Date(),
          updated_at: new Date(),
        };
        reminders.push(r);
        return { rows: [r] };
      }

      if (sql.includes('FROM reminders WHERE id = $1 AND user_id = $2')) {
        return {
          rows: reminders.filter(
            (r) => r.id === Number(params[0]) && r.user_id === Number(params[1]),
          ),
        };
      }

      if (sql.includes('FROM reminders WHERE user_id = $1')) {
        return { rows: reminders.filter((r) => r.user_id === Number(params[0])) };
      }

      if (sql.startsWith('UPDATE reminders SET')) {
        const id = Number(params[params.length - 2]);
        const userId = Number(params[params.length - 1]);
        const r = reminders.find((item) => item.id === id && item.user_id === userId);
        if (!r) return { rows: [] };
        if (sql.includes('completed_at = NOW()')) r.completed_at = new Date();
        r.updated_at = new Date();
        return { rows: [r] };
      }

      if (sql.startsWith('DELETE FROM reminders')) {
        const idx = reminders.findIndex(
          (r) => r.id === Number(params[0]) && r.user_id === Number(params[1]),
        );
        if (idx < 0) return { rows: [] };
        reminders.splice(idx, 1);
        return { rows: [{ id: params[0] }] };
      }

      if (sql.startsWith('INSERT INTO habits')) {
        const h = {
          id: nextId++,
          user_id: Number(params[0]),
          title: params[1],
          completed_on: null,
          created_at: new Date(),
        };
        habits.push(h);
        return { rows: [h] };
      }

      if (sql.startsWith('UPDATE habits SET')) {
        const id = Number(params[params.length - 2]);
        const userId = Number(params[params.length - 1]);
        const h = habits.find((item) => item.id === id && item.user_id === userId);
        if (!h) return { rows: [] };
        return { rows: [h] };
      }

      if (sql.startsWith('DELETE FROM habits')) {
        const idx = habits.findIndex(
          (h) => h.id === Number(params[0]) && h.user_id === Number(params[1]),
        );
        if (idx < 0) return { rows: [] };
        habits.splice(idx, 1);
        return { rows: [{ id: params[0] }] };
      }

      if (sql.startsWith('INSERT INTO proofs')) {
        const p = {
          id: nextId++,
          user_id: Number(params[0]),
          title: params[1],
          mime_type: params[2],
          file_name: params[3],
          size_bytes: params[4],
          created_at: new Date(),
        };
        proofs.push(p);
        return { rows: [p] };
      }

      if (sql.includes('FROM proofs WHERE id = $1 AND user_id = $2')) {
        return {
          rows: proofs.filter(
            (p) => p.id === Number(params[0]) && p.user_id === Number(params[1]),
          ),
        };
      }

      if (sql.startsWith('DELETE FROM proofs')) {
        const idx = proofs.findIndex(
          (p) => p.id === Number(params[0]) && p.user_id === Number(params[1]),
        );
        if (idx < 0) return { rows: [] };
        const [removed] = proofs.splice(idx, 1);
        return { rows: [{ file_name: removed.file_name }] };
      }

      if (sql.includes('FROM reward_claims WHERE user_id = $1')) {
        return { rows: rewardClaims.filter((c) => c.user_id === Number(params[0])) };
      }

      if (sql.includes('FROM users WHERE id = $1')) {
        return { rows: users.filter((u) => u.id === Number(params[0])) };
      }

      throw new Error(`Unhandled query: ${sql}`);
    },
  };
}

test('token refresh rotates tokens and rejects reuse of old refresh token', async () => {
  const pool = createSecurityPool();
  const server = createApp({ pool }).listen(0);
  await once(server, 'listening');
  const baseUrl = `http://127.0.0.1:${server.address().port}/api/v1`;

  try {
    const reg = await fetch(`${baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        displayName: 'Maya',
        email: 'maya@example.com',
        password: 'Password1',
      }),
    });
    assert.equal(reg.status, 201);
    const initial = (await reg.json()).data;

    // Expire the access token while keeping the refresh token valid.
    pool.sessions[0].expires_at = new Date(Date.now() - 1000);
    const expiredAccess = await fetch(`${baseUrl}/auth/me`, {
      headers: { Authorization: `Bearer ${initial.token}` },
    });
    assert.equal(expiredAccess.status, 401);

    const refreshRes = await fetch(`${baseUrl}/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: initial.refreshToken }),
    });
    assert.equal(refreshRes.status, 200);
    const rotated = (await refreshRes.json()).data;
    assert.notEqual(rotated.token, initial.token);
    assert.notEqual(rotated.refreshToken, initial.refreshToken);

    // Reusing the old refresh token fails.
    const reuseRes = await fetch(`${baseUrl}/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: initial.refreshToken }),
    });
    assert.equal(reuseRes.status, 401);

    // New access token works immediately.
    const meRes = await fetch(`${baseUrl}/auth/me`, {
      headers: { Authorization: `Bearer ${rotated.token}` },
    });
    assert.equal(meRes.status, 200);
  } finally {
    server.close();
    await once(server, 'close');
  }
});

test('password reset does not enumerate accounts, is single-use, and revokes sessions', async () => {
  const pool = createSecurityPool();
  const emittedTokens = [];
  const server = createApp({
    pool,
    onPasswordResetRequested: async (payload) => emittedTokens.push(payload),
  }).listen(0);
  await once(server, 'listening');
  const baseUrl = `http://127.0.0.1:${server.address().port}/api/v1`;

  try {
    const reg = await fetch(`${baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        displayName: 'Kavi',
        email: 'kavi@example.com',
        password: 'OldPassword1',
      }),
    });
    const session = (await reg.json()).data;

    const unknownRes = await fetch(`${baseUrl}/auth/forgot-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'nobody@example.com' }),
    });
    const knownRes = await fetch(`${baseUrl}/auth/forgot-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'kavi@example.com' }),
    });

    assert.equal(unknownRes.status, 202);
    assert.equal(knownRes.status, 202);
    assert.deepEqual(await unknownRes.json(), await knownRes.json());
    assert.equal(emittedTokens.length, 1);

    const resetToken = emittedTokens[0].resetToken;

    const resetRes = await fetch(`${baseUrl}/auth/reset-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token: resetToken, password: 'NewPassword2' }),
    });
    assert.equal(resetRes.status, 200);

    // Token is single-use.
    const replayRes = await fetch(`${baseUrl}/auth/reset-password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token: resetToken, password: 'AnotherPassword3' }),
    });
    assert.equal(replayRes.status, 400);

    // Old session is revoked.
    const oldSessionRes = await fetch(`${baseUrl}/auth/me`, {
      headers: { Authorization: `Bearer ${session.token}` },
    });
    assert.equal(oldSessionRes.status, 401);

    // Old password fails, new password succeeds.
    const oldLogin = await fetch(`${baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'kavi@example.com',
        password: 'OldPassword1',
      }),
    });
    assert.equal(oldLogin.status, 401);

    const newLogin = await fetch(`${baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'kavi@example.com',
        password: 'NewPassword2',
      }),
    });
    assert.equal(newLogin.status, 200);
  } finally {
    server.close();
    await once(server, 'close');
  }
});

test('user-specific APIs isolate resources across accounts', async () => {
  const proofDir = await mkdtemp(path.join(os.tmpdir(), 'scq-iso-'));
  const pool = createSecurityPool();
  const server = createApp({ pool, proofStorageDir: proofDir }).listen(0);
  await once(server, 'listening');
  const baseUrl = `http://127.0.0.1:${server.address().port}/api/v1`;

  try {
    const regA = await (
      await fetch(`${baseUrl}/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          displayName: 'User A',
          email: 'a@example.com',
          password: 'Password1',
        }),
      })
    ).json();
    const regB = await (
      await fetch(`${baseUrl}/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          displayName: 'User B',
          email: 'b@example.com',
          password: 'Password1',
        }),
      })
    ).json();

    const headersA = {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${regA.data.token}`,
    };
    const headersB = {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${regB.data.token}`,
    };

    const reminderA = (
      await (
        await fetch(`${baseUrl}/reminders`, {
          method: 'POST',
          headers: headersA,
          body: JSON.stringify({
            title: 'Private reminder',
            dueAt: new Date().toISOString(),
          }),
        })
      ).json()
    ).data;

    const habitA = (
      await (
        await fetch(`${baseUrl}/habits`, {
          method: 'POST',
          headers: headersA,
          body: JSON.stringify({ title: 'Private habit' }),
        })
      ).json()
    ).data;

    const proofA = (
      await (
        await fetch(`${baseUrl}/proofs`, {
          method: 'POST',
          headers: headersA,
          body: JSON.stringify({
            title: 'Private photo',
            extension: 'png',
            contentBase64: Buffer.from([137, 80, 78, 71]).toString('base64'),
          }),
        })
      ).json()
    ).data;

    // User B cannot read, edit, or delete User A's resources.
    assert.equal(
      (await fetch(`${baseUrl}/reminders/${reminderA.id}`, { headers: headersB }))
        .status,
      404,
    );
    assert.equal(
      (
        await fetch(`${baseUrl}/reminders/${reminderA.id}`, {
          method: 'PATCH',
          headers: headersB,
          body: JSON.stringify({ completed: true }),
        })
      ).status,
      404,
    );
    assert.equal(
      (
        await fetch(`${baseUrl}/reminders/${reminderA.id}`, {
          method: 'DELETE',
          headers: headersB,
        })
      ).status,
      404,
    );
    assert.equal(
      (
        await fetch(`${baseUrl}/habits/${habitA.id}`, {
          method: 'DELETE',
          headers: headersB,
        })
      ).status,
      404,
    );
    assert.equal(
      (
        await fetch(`${baseUrl}/proofs/${proofA.id}/image`, {
          headers: headersB,
        })
      ).status,
      404,
    );
    assert.equal(
      (
        await fetch(`${baseUrl}/proofs/${proofA.id}`, {
          method: 'DELETE',
          headers: headersB,
        })
      ).status,
      404,
    );
    assert.deepEqual(
      (await (await fetch(`${baseUrl}/reminders`, { headers: headersB })).json())
        .data,
      [],
    );
  } finally {
    server.close();
    await once(server, 'close');
    await rm(proofDir, { recursive: true, force: true });
  }
});
