import assert from 'node:assert/strict';
import test from 'node:test';

import {
  authHeaders,
  registerUser,
  startTestServer,
} from './sqlite_test_support.js';

test('SQLite tenant ownership isolates activities, reminders, proofs, and sessions', async () => {
  const context = await startTestServer();

  try {
    const [registeredA, registeredB] = await Promise.all([
      registerUser(context.baseUrl, {
        displayName: 'User A',
        email: 'a@example.com',
      }),
      registerUser(context.baseUrl, {
        displayName: 'User B',
        email: 'b@example.com',
      }),
    ]);
    const headersA = authHeaders(registeredA.body.data.token);
    const headersB = authHeaders(registeredB.body.data.token);

    const reminderResponse = await fetch(`${context.baseUrl}/reminders`, {
      method: 'POST',
      headers: headersA,
      body: JSON.stringify({
        title: 'Private reminder',
        dueAt: new Date().toISOString(),
      }),
    });
    const reminder = (await reminderResponse.json()).data;
    const habitResponse = await fetch(`${context.baseUrl}/habits`, {
      method: 'POST',
      headers: headersA,
      body: JSON.stringify({ title: 'Private habit' }),
    });
    const habit = (await habitResponse.json()).data;
    const proofResponse = await fetch(`${context.baseUrl}/proofs`, {
      method: 'POST',
      headers: headersA,
      body: JSON.stringify({
        title: 'Private photo',
        extension: 'png',
        contentBase64: Buffer.from([137, 80, 78, 71]).toString('base64'),
      }),
    });
    const proof = (await proofResponse.json()).data;
    assert.equal(reminderResponse.status, 201);
    assert.equal(habitResponse.status, 201);
    assert.equal(proofResponse.status, 201);

    assert.equal(
      (
        await fetch(`${context.baseUrl}/reminders/${reminder.id}`, {
          headers: headersB,
        })
      ).status,
      404,
    );
    assert.equal(
      (
        await fetch(`${context.baseUrl}/reminders/${reminder.id}`, {
          method: 'PATCH',
          headers: headersB,
          body: JSON.stringify({ completed: true }),
        })
      ).status,
      404,
    );
    assert.equal(
      (
        await fetch(`${context.baseUrl}/reminders/${reminder.id}`, {
          method: 'DELETE',
          headers: headersB,
        })
      ).status,
      404,
    );
    assert.equal(
      (
        await fetch(`${context.baseUrl}/habits/${habit.id}`, {
          method: 'DELETE',
          headers: headersB,
        })
      ).status,
      404,
    );
    assert.equal(
      (
        await fetch(`${context.baseUrl}/proofs/${proof.id}/image`, {
          headers: headersB,
        })
      ).status,
      404,
    );
    assert.equal(
      (
        await fetch(`${context.baseUrl}/proofs/${proof.id}`, {
          method: 'DELETE',
          headers: headersB,
        })
      ).status,
      404,
    );
    assert.deepEqual(
      (
        await (
          await fetch(`${context.baseUrl}/reminders`, { headers: headersB })
        ).json()
      ).data,
      [],
    );

    assert.equal(
      context.db
        .prepare(
          `SELECT COUNT(*) AS count FROM sessions s
           JOIN users u ON u.id = s.user_id WHERE u.email = 'a@example.com'`,
        )
        .get().count,
      1,
    );
    assert.equal(
      context.db
        .prepare(
          `SELECT COUNT(*) AS count FROM sessions s
           JOIN users u ON u.id = s.user_id WHERE u.email = 'b@example.com'`,
        )
        .get().count,
      1,
    );
  } finally {
    await context.close();
  }
});
