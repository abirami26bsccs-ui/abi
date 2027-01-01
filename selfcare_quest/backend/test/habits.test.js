import assert from 'node:assert/strict';
import test from 'node:test';

import {
  authHeaders,
  registerUser,
  startTestServer,
} from './sqlite_test_support.js';

test('habit completion awards XP once and reversing it appends a compensating entry', async () => {
  const context = await startTestServer();

  try {
    const { body } = await registerUser(context.baseUrl);
    const headers = authHeaders(body.data.token);
    const created = await fetch(`${context.baseUrl}/habits`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ title: 'Take a stretch break' }),
    });
    const habit = (await created.json()).data;

    for (const completed of [true, true]) {
      const response = await fetch(`${context.baseUrl}/habits/${habit.id}`, {
        method: 'PATCH',
        headers,
        body: JSON.stringify({ isCompletedToday: completed }),
      });
      assert.equal(response.status, 200);
    }
    assert.equal(
      context.db
        .prepare('SELECT SUM(delta_xp) AS points FROM xp_ledger')
        .get().points,
      10,
    );

    const reopened = await fetch(`${context.baseUrl}/habits/${habit.id}`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ isCompletedToday: false }),
    });
    assert.equal(reopened.status, 200);
    assert.equal(
      context.db
        .prepare('SELECT SUM(delta_xp) AS points FROM xp_ledger')
        .get().points,
      0,
    );

    const completedAgain = await fetch(
      `${context.baseUrl}/habits/${habit.id}`,
      {
        method: 'PATCH',
        headers,
        body: JSON.stringify({ isCompletedToday: true }),
      },
    );
    assert.equal(completedAgain.status, 200);
    assert.equal(
      context.db
        .prepare('SELECT SUM(delta_xp) AS points FROM xp_ledger')
        .get().points,
      10,
    );
    assert.equal(
      context.db.prepare('SELECT COUNT(*) AS count FROM xp_ledger').get().count,
      3,
    );
    assert.deepEqual(
      context.db
        .prepare(
          `SELECT event_type FROM completion_events
           WHERE activity_id = ? ORDER BY id`,
        )
        .all(Number(habit.id))
        .map((event) => event.event_type),
      ['completed', 'reopened', 'completed'],
    );
  } finally {
    await context.close();
  }
});
