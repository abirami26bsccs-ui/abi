import assert from 'node:assert/strict';
import test from 'node:test';

import {
  authHeaders,
  registerUser,
  startTestServer,
} from './sqlite_test_support.js';

test('monthly progress groups activity outcomes and XP in the user timezone', async () => {
  const context = await startTestServer();

  try {
    const { body } = await registerUser(context.baseUrl);
    const headers = authHeaders(body.data.token);
    const timezone = 'America/Los_Angeles';
    const profile = await fetch(`${context.baseUrl}/profile`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ timezone }),
    });
    assert.equal(profile.status, 200);

    const firstDueAt = new Date(Date.now() - 60_000).toISOString();
    const reminderIds = [];
    for (const title of ['Completed late', 'Skipped']) {
      const created = await fetch(`${context.baseUrl}/reminders`, {
        method: 'POST',
        headers,
        body: JSON.stringify({ title, dueAt: firstDueAt }),
      });
      assert.equal(created.status, 201);
      reminderIds.push((await created.json()).data.id);
    }

    const completed = await fetch(
      `${context.baseUrl}/reminders/${reminderIds[0]}`,
      {
        method: 'PATCH',
        headers,
        body: JSON.stringify({ status: 'completed', method: 'timer' }),
      },
    );
    assert.equal(completed.status, 200);
    const skipped = await fetch(
      `${context.baseUrl}/reminders/${reminderIds[1]}`,
      {
        method: 'PATCH',
        headers,
        body: JSON.stringify({ status: 'skipped' }),
      },
    );
    assert.equal(skipped.status, 200);

    const currentParts = new Intl.DateTimeFormat('en-CA', {
      timeZone: timezone,
      year: 'numeric',
      month: '2-digit',
    })
      .formatToParts(new Date());
    const year = currentParts.find((part) => part.type === 'year').value;
    const month = currentParts.find((part) => part.type === 'month').value;
    const localMonth = `${year}-${month}`;
    const report = await fetch(
      `${context.baseUrl}/progress/monthly?month=${localMonth}`,
      { headers },
    );
    assert.equal(report.status, 200);
    const result = (await report.json()).data;
    assert.equal(result.month, localMonth);
    assert.equal(result.timezone, timezone);
    assert.equal(
      result.days.length,
      new Date(Date.UTC(Number(year), Number(month), 0)).getUTCDate(),
    );
    assert.equal(result.summary.completedCount, 1);
    assert.equal(result.summary.skippedCount, 1);
    assert.equal(result.summary.missedCount, 0);
    assert.equal(result.summary.lateCount, 1);
    assert.equal(result.summary.points, 10);
    assert.equal(result.summary.xpEarned, 10);

    const daylightSavingReport = await fetch(
      `${context.baseUrl}/progress/monthly?month=2027-03`,
      { headers },
    );
    assert.equal(daylightSavingReport.status, 200);
    const daylightSavingMonth = (await daylightSavingReport.json()).data;
    assert.equal(daylightSavingMonth.days.length, 31);
    assert.equal(
      Date.parse(daylightSavingMonth.to) - Date.parse(daylightSavingMonth.from),
      31 * 24 * 60 * 60 * 1000 - 60 * 60 * 1000,
    );

    const invalidMonth = await fetch(
      `${context.baseUrl}/progress/monthly?month=2027-13`,
      { headers },
    );
    assert.equal(invalidMonth.status, 400);
    const unauthorized = await fetch(
      `${context.baseUrl}/progress/monthly?month=${localMonth}`,
    );
    assert.equal(unauthorized.status, 401);
  } finally {
    await context.close();
  }
});
