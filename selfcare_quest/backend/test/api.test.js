import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

import { createApp } from '../src/app.js';

function createMemoryPool() {
  let nextId = 1;
  const users = [];
  const sessions = [];
  const reminders = [];
  const habits = [];
  const proofs = [];
  const rewardClaims = [];
  const quests = [
    {
      id: 1,
      title: 'Morning Hydration',
      description: 'Drink a glass of water.',
      created_at: new Date(),
    },
  ];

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
        return {
          rows: user ? [{ ...user, session_id: session.id }] : [],
        };
      }

      if (sql.startsWith('DELETE FROM sessions WHERE id = $1')) {
        const idx = sessions.findIndex((s) => s.id === Number(params[0]));
        if (idx >= 0) sessions.splice(idx, 1);
        return { rows: [] };
      }

      if (sql.includes('FROM users WHERE id = $1')) {
        return { rows: users.filter((u) => u.id === Number(params[0])) };
      }

      if (sql.startsWith('UPDATE users SET')) {
        const user = users.find((u) => u.id === Number(params[params.length - 1]));
        if (!user) return { rows: [] };
        if (sql.includes('display_name = $1')) user.display_name = params[0];
        const soundMatch = sql.match(/sounds_enabled = \$(\d+)/);
        if (soundMatch) user.sounds_enabled = params[Number(soundMatch[1]) - 1];
        user.updated_at = new Date();
        return { rows: [user] };
      }

      if (sql.includes('FROM quests')) {
        return { rows: quests };
      }

      if (sql.startsWith('INSERT INTO reminders')) {
        const reminder = {
          id: nextId++,
          user_id: Number(params[0]),
          title: params[1],
          scheduled_at: new Date(params[2]),
          completed_at: null,
          created_at: new Date(),
          updated_at: new Date(),
        };
        reminders.push(reminder);
        return { rows: [reminder] };
      }

      if (sql.startsWith('SELECT COUNT(*)::int AS completed_count FROM reminders')) {
        const count = reminders.filter(
          (r) => r.user_id === Number(params[0]) && r.completed_at !== null,
        ).length;
        return { rows: [{ completed_count: count }] };
      }

      if (sql.startsWith('SELECT scheduled_at, completed_at FROM reminders')) {
        return {
          rows: reminders.filter((r) => r.user_id === Number(params[0])),
        };
      }

      if (sql.includes('FROM reminders WHERE user_id = $1')) {
        let rows = reminders.filter((r) => r.user_id === Number(params[0]));
        if (sql.includes('completed_at IS NOT NULL')) {
          rows = rows.filter((r) => r.completed_at !== null);
        } else if (sql.includes('scheduled_at < NOW()')) {
          rows = rows.filter(
            (r) => r.completed_at === null && r.scheduled_at.getTime() < Date.now(),
          );
        }
        return { rows };
      }

      if (sql.startsWith('UPDATE reminders SET')) {
        const id = Number(params[params.length - 2]);
        const userId = Number(params[params.length - 1]);
        const reminder = reminders.find((r) => r.id === id && r.user_id === userId);
        if (!reminder) return { rows: [] };
        if (sql.includes('completed_at = NOW()')) reminder.completed_at = new Date();
        if (sql.includes('completed_at = NULL')) reminder.completed_at = null;
        reminder.updated_at = new Date();
        return { rows: [reminder] };
      }

      if (sql.startsWith('DELETE FROM reminders')) {
        const idx = reminders.findIndex(
          (r) => r.id === Number(params[0]) && r.user_id === Number(params[1]),
        );
        if (idx < 0) return { rows: [] };
        const [removed] = reminders.splice(idx, 1);
        return { rows: [{ id: removed.id }] };
      }

      if (sql.startsWith('INSERT INTO habits')) {
        const habit = {
          id: nextId++,
          user_id: Number(params[0]),
          title: params[1],
          completed_on: null,
          created_at: new Date(),
        };
        habits.push(habit);
        return { rows: [habit] };
      }

      if (sql.includes('FROM habits WHERE user_id = $1')) {
        return { rows: habits.filter((h) => h.user_id === Number(params[0])) };
      }

      if (sql.startsWith('INSERT INTO proofs')) {
        const proof = {
          id: nextId++,
          user_id: Number(params[0]),
          title: params[1],
          mime_type: params[2],
          file_name: params[3],
          size_bytes: params[4],
          created_at: new Date(),
        };
        proofs.push(proof);
        return { rows: [proof] };
      }

      if (sql.startsWith('SELECT COUNT(*)::int AS proof_count FROM proofs')) {
        return {
          rows: [
            { proof_count: proofs.filter((p) => p.user_id === Number(params[0])).length },
          ],
        };
      }

      if (sql.includes('FROM proofs WHERE id = $1 AND user_id = $2')) {
        return {
          rows: proofs.filter(
            (p) => p.id === Number(params[0]) && p.user_id === Number(params[1]),
          ),
        };
      }

      if (sql.includes('FROM proofs WHERE user_id = $1')) {
        return { rows: proofs.filter((p) => p.user_id === Number(params[0])) };
      }

      if (sql.startsWith('DELETE FROM proofs')) {
        const idx = proofs.findIndex(
          (p) => p.id === Number(params[0]) && p.user_id === Number(params[1]),
        );
        if (idx < 0) return { rows: [] };
        const [removed] = proofs.splice(idx, 1);
        return { rows: [{ file_name: removed.file_name }] };
      }

      if (sql.startsWith('SELECT reward_id, claimed_at FROM reward_claims WHERE user_id = $1')) {
        return { rows: rewardClaims.filter((c) => c.user_id === Number(params[0])) };
      }

      if (sql.includes('FROM reward_claims WHERE user_id = $1 AND reward_id = $2')) {
        return {
          rows: rewardClaims.filter(
            (c) => c.user_id === Number(params[0]) && c.reward_id === params[1],
          ),
        };
      }

      if (sql.startsWith('INSERT INTO reward_claims')) {
        const claim = {
          user_id: Number(params[0]),
          reward_id: params[1],
          claimed_at: new Date(),
        };
        rewardClaims.push(claim);
        return { rows: [claim] };
      }

      throw new Error(`Unhandled query in test double: ${sql}`);
    },
  };
}

test('full v1 REST lifecycle: auth, profile, reminders, habits, quests, proofs, progress, rewards', async () => {
  const proofDir = await mkdtemp(path.join(os.tmpdir(), 'scq-proofs-'));
  const pool = createMemoryPool();
  const server = createApp({ pool, proofStorageDir: proofDir }).listen(0);
  await once(server, 'listening');
  const baseUrl = `http://127.0.0.1:${server.address().port}/api/v1`;

  try {
    const unauth = await fetch(`${baseUrl}/reminders`);
    assert.equal(unauth.status, 401);

    const invalidRegister = await fetch(`${baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'bad', password: '123' }),
    });
    assert.equal(invalidRegister.status, 400);

    const register = await fetch(`${baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'asha@example.com',
        password: 'securepassword1',
        displayName: 'Asha',
      }),
    });
    assert.equal(register.status, 201);
    const { data: authData } = await register.json();
    const authHeaders = {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${authData.token}`,
    };

    const questsRes = await fetch(`${baseUrl}/quests`);
    assert.equal(questsRes.status, 200);
    assert.equal((await questsRes.json()).data.length, 1);

    const profilePatch = await fetch(`${baseUrl}/profile`, {
      method: 'PATCH',
      headers: authHeaders,
      body: JSON.stringify({ soundsEnabled: false }),
    });
    assert.equal(profilePatch.status, 200);
    assert.equal((await profilePatch.json()).data.soundsEnabled, false);

    const habitRes = await fetch(`${baseUrl}/habits`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({ title: 'Evening stretch' }),
    });
    assert.equal(habitRes.status, 201);

    const createdIds = [];
    for (let i = 0; i < 3; i += 1) {
      const remRes = await fetch(`${baseUrl}/reminders`, {
        method: 'POST',
        headers: authHeaders,
        body: JSON.stringify({
          title: `Care step ${i + 1}`,
          dueAt: new Date(Date.now() - 60_000).toISOString(),
        }),
      });
      assert.equal(remRes.status, 201);
      createdIds.push((await remRes.json()).data.id);
    }

    const lockedClaim = await fetch(`${baseUrl}/rewards/calm-starter/claim`, {
      method: 'POST',
      headers: authHeaders,
    });
    assert.equal(lockedClaim.status, 409);

    for (const id of createdIds) {
      const patch = await fetch(`${baseUrl}/reminders/${id}`, {
        method: 'PATCH',
        headers: authHeaders,
        body: JSON.stringify({ completed: true }),
      });
      assert.equal(patch.status, 200);
    }

    const pngBytes = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
    const proofRes = await fetch(`${baseUrl}/proofs`, {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({
        title: 'Quiet tea',
        extension: 'png',
        contentBase64: pngBytes.toString('base64'),
      }),
    });
    assert.equal(proofRes.status, 201);
    const proofData = (await proofRes.json()).data;

    const imageRes = await fetch(
      `http://127.0.0.1:${server.address().port}${proofData.imageUrl}`,
      { headers: { Authorization: `Bearer ${authData.token}` } },
    );
    assert.equal(imageRes.status, 200);
    assert.equal(imageRes.headers.get('content-type'), 'image/png');

    const progressRes = await fetch(`${baseUrl}/progress`, {
      headers: authHeaders,
    });
    assert.equal(progressRes.status, 200);
    const progress = (await progressRes.json()).data;
    assert.equal(progress.completedCount, 3);
    assert.equal(progress.points, 30);
    assert.equal(progress.proofCount, 1);

    const claimRes = await fetch(`${baseUrl}/rewards/calm-starter/claim`, {
      method: 'POST',
      headers: authHeaders,
    });
    assert.equal(claimRes.status, 201);

    const dupClaim = await fetch(`${baseUrl}/rewards/calm-starter/claim`, {
      method: 'POST',
      headers: authHeaders,
    });
    assert.equal(dupClaim.status, 409);

    const logoutRes = await fetch(`${baseUrl}/auth/logout`, {
      method: 'POST',
      headers: authHeaders,
    });
    assert.equal(logoutRes.status, 204);

    const afterLogout = await fetch(`${baseUrl}/auth/me`, {
      headers: authHeaders,
    });
    assert.equal(afterLogout.status, 401);
  } finally {
    server.close();
    await once(server, 'close');
    await rm(proofDir, { recursive: true, force: true });
  }
});
