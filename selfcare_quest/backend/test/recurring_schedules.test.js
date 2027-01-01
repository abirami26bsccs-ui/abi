import assert from 'node:assert/strict';
import test from 'node:test';

import { nextOccurrence } from '../src/modules/reminders/recurrence.js';
import {
  authHeaders,
  registerUser,
  startTestServer,
} from './sqlite_test_support.js';

test('daily and weekday schedules preserve local time across daylight saving', () => {
  assert.equal(
    nextOccurrence(
      '2027-03-13T14:00:00.000Z',
      'daily',
      'America/Los_Angeles',
    ).toISOString(),
    '2027-03-14T13:00:00.000Z',
  );
  assert.equal(
    nextOccurrence(
      '2027-03-13T10:30:00.000Z',
      'daily',
      'America/Los_Angeles',
    ).toISOString(),
    '2027-03-14T10:30:00.000Z',
  );
  assert.equal(
    nextOccurrence(
      '2027-03-12T14:00:00.000Z',
      'weekdays',
      'America/Los_Angeles',
    ).toISOString(),
    '2027-03-15T13:00:00.000Z',
  );
});

test('reminder API persists and materializes recurring schedule instances', async () => {
  const context = await startTestServer();
  try {
    const { body } = await registerUser(context.baseUrl);
    const headers = authHeaders(body.data.token);
    const dueAt = new Date(Date.now() + 5 * 60_000).toISOString();
    const created = await fetch(`${context.baseUrl}/reminders`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        title: 'Daily water break',
        dueAt,
        recurrenceRule: 'daily',
      }),
    });
    assert.equal(created.status, 201);
    const reminder = (await created.json()).data;
    assert.equal(reminder.recurrenceRule, 'daily');
    assert.equal(reminder.timezone, 'UTC');

    const listed = await fetch(`${context.baseUrl}/reminders`, { headers });
    assert.equal(listed.status, 200);
    const instances = (await listed.json()).data.filter(
      (item) => item.title === 'Daily water break',
    );
    assert.ok(instances.length >= 28 && instances.length <= 31);
    assert.equal(
      context.db
        .prepare('SELECT recurrence_rule FROM schedules')
        .get().recurrence_rule,
      'daily',
    );
    assert.equal(
      context.db
        .prepare('SELECT COUNT(*) AS count FROM reminder_events')
        .get().count,
      instances.length,
    );
  } finally {
    await context.close();
  }
});
