import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

import { createApp } from '../src/app.js';

function createProfilePool() {
  let nextId = 1;
  const users = [];
  const sessions = [];

  return {
    async query(rawSql, params = []) {
      const sql = rawSql.replace(/\s+/g, ' ').trim();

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
          avatar_file_name: null,
          avatar_mime_type: null,
          timezone: 'UTC',
          wake_time: '07:00',
          sleep_time: '22:30',
          sounds_enabled: true,
          notifications_enabled: true,
          exact_alarms_enabled: false,
          created_at: new Date(),
          updated_at: new Date(),
        };
        users.push(user);
        return { rows: [user] };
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
      if (sql.includes('FROM sessions s JOIN users u')) {
        const session = sessions.find(
          (s) => s.token_hash === params[0] && s.expires_at.getTime() > Date.now(),
        );
        if (!session) return { rows: [] };
        const user = users.find((u) => u.id === session.user_id);
        return { rows: user ? [{ ...user, session_id: session.id }] : [] };
      }
      if (sql.includes('FROM users WHERE id = $1')) {
        return { rows: users.filter((u) => u.id === Number(params[0])) };
      }
      if (sql.startsWith('UPDATE users SET avatar_file_name = NULL')) {
        const user = users.find((u) => u.id === Number(params[0]));
        if (user) {
          user.avatar_file_name = null;
          user.avatar_mime_type = null;
        }
        return { rows: [] };
      }
      if (sql.startsWith('UPDATE users SET avatar_file_name = $1')) {
        const user = users.find((u) => u.id === Number(params[2]));
        if (!user) return { rows: [] };
        user.avatar_file_name = params[0];
        user.avatar_mime_type = params[1];
        return { rows: [user] };
      }
      if (sql.startsWith('UPDATE users SET')) {
        const user = users.find((u) => u.id === Number(params[params.length - 1]));
        if (!user) return { rows: [] };
        const setFields = ['display_name', 'timezone', 'wake_time', 'sleep_time', 'notifications_enabled', 'exact_alarms_enabled'];
        for (const field of setFields) {
          const match = sql.match(new RegExp(`${field} = \\$(\\d+)`));
          if (match) user[field] = params[Number(match[1]) - 1];
        }
        user.updated_at = new Date();
        return { rows: [user] };
      }
      throw new Error(`Unhandled query: ${sql}`);
    },
  };
}

test('profile setup validates timezone/hours and supports avatar upload/fetch/delete', async () => {
  const tempRoot = await mkdtemp(path.join(os.tmpdir(), 'scq-prof-'));
  const pool = createProfilePool();
  const server = createApp({
    pool,
    proofStorageDir: path.join(tempRoot, 'proofs'),
  }).listen(0);
  await once(server, 'listening');
  const baseUrl = `http://127.0.0.1:${server.address().port}/api/v1`;

  try {
    const reg = await (
      await fetch(`${baseUrl}/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          displayName: 'Meera',
          email: 'meera@example.com',
          password: 'Password1',
        }),
      })
    ).json();
    const headers = {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${reg.data.token}`,
    };

    const badTz = await fetch(`${baseUrl}/profile`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ timezone: 'Mars/Olympus_Mons' }),
    });
    assert.equal(badTz.status, 400);

    const badTime = await fetch(`${baseUrl}/profile`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ wakeTime: '25:99' }),
    });
    assert.equal(badTime.status, 400);

    const updated = await fetch(`${baseUrl}/profile`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({
        displayName: 'Meera V',
        timezone: 'Asia/Kolkata',
        wakeTime: '06:30',
        sleepTime: '22:00',
        notificationsEnabled: true,
        exactAlarmsEnabled: true,
      }),
    });
    assert.equal(updated.status, 200);
    const prof = (await updated.json()).data;
    assert.equal(prof.timezone, 'Asia/Kolkata');
    assert.equal(prof.wakeTime, '06:30');
    assert.equal(prof.sleepTime, '22:00');
    assert.equal(prof.exactAlarmsEnabled, true);

    const upload = await fetch(`${baseUrl}/profile/avatar`, {
      method: 'PUT',
      headers,
      body: JSON.stringify({
        extension: 'png',
        contentBase64: Buffer.from([137, 80, 78, 71]).toString('base64'),
      }),
    });
    assert.equal(upload.status, 200);
    assert.equal((await upload.json()).data.avatarUrl, '/api/v1/profile/avatar');

    const avatarGet = await fetch(`${baseUrl}/profile/avatar`, {
      headers: { Authorization: `Bearer ${reg.data.token}` },
    });
    assert.equal(avatarGet.status, 200);
    assert.equal(avatarGet.headers.get('content-type'), 'image/png');

    const avatarDel = await fetch(`${baseUrl}/profile/avatar`, {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${reg.data.token}` },
    });
    assert.equal(avatarDel.status, 204);

    const afterDel = await fetch(`${baseUrl}/profile/avatar`, {
      headers: { Authorization: `Bearer ${reg.data.token}` },
    });
    assert.equal(afterDel.status, 404);
  } finally {
    server.close();
    await once(server, 'close');
    await rm(tempRoot, { recursive: true, force: true });
  }
});
