import assert from 'node:assert/strict';
import test from 'node:test';

import {
  authHeaders,
  registerUser,
  startTestServer,
} from './sqlite_test_support.js';

test('SQLite-backed v1 API lifecycle preserves REST envelopes and stores real activity', async () => {
  const context = await startTestServer();
  const { baseUrl, db } = context;

  try {
    assert.equal(db.prepare('SELECT COUNT(*) AS count FROM users').get().count, 0);
    assert.equal(
      db.prepare('SELECT COUNT(*) AS count FROM activities').get().count,
      0,
    );
    assert.equal(
      db.prepare('SELECT COUNT(*) AS count FROM achievements').get().count,
      0,
    );

    const unauth = await fetch(`${baseUrl}/reminders`);
    assert.equal(unauth.status, 401);

    const invalidRegister = await fetch(`${baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'bad', password: '123' }),
    });
    assert.equal(invalidRegister.status, 400);

    const { response: register, body } = await registerUser(baseUrl);
    assert.equal(register.status, 201);
    const authData = body.data;
    const headers = authHeaders(authData.token);

    assert.equal(
      db.prepare('SELECT COUNT(*) AS count FROM settings').get().count,
      1,
    );
    assert.equal(
      db.prepare('SELECT COUNT(*) AS count FROM sessions').get().count,
      1,
    );
    assert.equal(
      db.prepare('SELECT COUNT(*) AS count FROM refresh_tokens').get().count,
      1,
    );

    const questsRes = await fetch(`${baseUrl}/quests`);
    assert.equal(questsRes.status, 200);
    assert.deepEqual((await questsRes.json()).data, []);

    const profilePatch = await fetch(`${baseUrl}/profile`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ soundsEnabled: false }),
    });
    assert.equal(profilePatch.status, 200);
    assert.equal((await profilePatch.json()).data.soundsEnabled, false);

    const habitRes = await fetch(`${baseUrl}/habits`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ title: 'Evening stretch' }),
    });
    assert.equal(habitRes.status, 201);
    const habit = (await habitRes.json()).data;

    const completedHabit = await fetch(`${baseUrl}/habits/${habit.id}`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ isCompletedToday: true }),
    });
    assert.equal(completedHabit.status, 200);
    assert.equal((await completedHabit.json()).data.isCompletedToday, true);

    const createdIds = [];
    for (let i = 0; i < 3; i += 1) {
      const remRes = await fetch(`${baseUrl}/reminders`, {
        method: 'POST',
        headers,
        body: JSON.stringify({
          title: `Care step ${i + 1}`,
          dueAt: new Date(Date.now() - 60_000).toISOString(),
        }),
      });
      assert.equal(remRes.status, 201);
      createdIds.push((await remRes.json()).data.id);
    }

    const habits = await fetch(`${baseUrl}/habits`, { headers });
    assert.deepEqual(
      (await habits.json()).data.map((item) => item.title),
      ['Evening stretch'],
    );

    const lockedClaim = await fetch(`${baseUrl}/rewards/calm-starter/claim`, {
      method: 'POST',
      headers,
    });
    assert.equal(lockedClaim.status, 409);

    for (const id of createdIds) {
      const patch = await fetch(`${baseUrl}/reminders/${id}`, {
        method: 'PATCH',
        headers,
        body: JSON.stringify({ completed: true }),
      });
      assert.equal(patch.status, 200);
    }

    await fetch(`${baseUrl}/reminders/${createdIds[0]}`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ completed: true }),
    });
    assert.equal(db.prepare('SELECT COUNT(*) AS count FROM xp_ledger').get().count, 3);
    const reopened = await fetch(`${baseUrl}/reminders/${createdIds[0]}`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ completed: false }),
    });
    assert.equal(reopened.status, 200);
    const completedAgain = await fetch(`${baseUrl}/reminders/${createdIds[0]}`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ completed: true }),
    });
    assert.equal(completedAgain.status, 200);
    assert.equal(db.prepare('SELECT COUNT(*) AS count FROM xp_ledger').get().count, 5);
    assert.equal(
      db.prepare('SELECT SUM(delta_xp) AS points FROM xp_ledger').get().points,
      30,
    );

    const completedList = await fetch(`${baseUrl}/reminders?status=completed`, {
      headers,
    });
    assert.equal((await completedList.json()).data.length, 3);

    const pngBytes = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
    const proofRes = await fetch(`${baseUrl}/proofs`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        title: 'Quiet tea',
        extension: 'png',
        contentBase64: pngBytes.toString('base64'),
      }),
    });
    assert.equal(proofRes.status, 201);
    const proofData = (await proofRes.json()).data;
    assert.equal(
      db.prepare('SELECT COUNT(*) AS count FROM proof_metadata').get().count,
      1,
    );

    const imageRes = await fetch(`http://127.0.0.1:${context.server.address().port}${proofData.imageUrl}`, {
      headers: { Authorization: `Bearer ${authData.token}` },
    });
    assert.equal(imageRes.status, 200);
    assert.equal(imageRes.headers.get('content-type'), 'image/png');

    const progressRes = await fetch(`${baseUrl}/progress`, { headers });
    assert.equal(progressRes.status, 200);
    const progress = (await progressRes.json()).data;
    assert.equal(progress.completedCount, 3);
    assert.equal(progress.points, 30);
    assert.equal(progress.proofCount, 1);

    const claimRes = await fetch(`${baseUrl}/rewards/calm-starter/claim`, {
      method: 'POST',
      headers,
    });
    assert.equal(claimRes.status, 201);

    const duplicateClaim = await fetch(`${baseUrl}/rewards/calm-starter/claim`, {
      method: 'POST',
      headers,
    });
    assert.equal(duplicateClaim.status, 409);

    const logoutRes = await fetch(`${baseUrl}/auth/logout`, {
      method: 'POST',
      headers,
    });
    assert.equal(logoutRes.status, 204);
    assert.equal(
      db.prepare('SELECT COUNT(*) AS count FROM refresh_tokens').get().count,
      0,
    );

    const afterLogout = await fetch(`${baseUrl}/auth/me`, {
      headers,
    });
    assert.equal(afterLogout.status, 401);
  } finally {
    await context.close();
  }
});
