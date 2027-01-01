import assert from 'node:assert/strict';
import test from 'node:test';

import {
  authHeaders,
  registerUser,
  startTestServer,
} from './sqlite_test_support.js';

test('SQLite-backed profile supports settings and avatar lifecycle', async () => {
  const context = await startTestServer();

  try {
    const registered = await registerUser(context.baseUrl, {
      displayName: 'Meera',
      email: 'meera@example.com',
    });
    const headers = authHeaders(registered.body.data.token);

    const badTz = await fetch(`${context.baseUrl}/profile`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ timezone: 'Mars/Olympus_Mons' }),
    });
    assert.equal(badTz.status, 400);

    const badTime = await fetch(`${context.baseUrl}/profile`, {
      method: 'PATCH',
      headers,
      body: JSON.stringify({ wakeTime: '25:99' }),
    });
    assert.equal(badTime.status, 400);

    const updated = await fetch(`${context.baseUrl}/profile`, {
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
    const profile = (await updated.json()).data;
    assert.equal(profile.timezone, 'Asia/Kolkata');
    assert.equal(profile.wakeTime, '06:30');
    assert.equal(profile.sleepTime, '22:00');
    assert.equal(profile.exactAlarmsEnabled, true);

    const upload = await fetch(`${context.baseUrl}/profile/avatar`, {
      method: 'PUT',
      headers,
      body: JSON.stringify({
        extension: 'png',
        contentBase64: Buffer.from([137, 80, 78, 71]).toString('base64'),
      }),
    });
    assert.equal(upload.status, 200);
    assert.equal((await upload.json()).data.avatarUrl, '/api/v1/profile/avatar');
    assert.equal(
      context.db.prepare('SELECT avatar_mime_type FROM settings').get()
        .avatar_mime_type,
      'image/png',
    );

    const avatarGet = await fetch(`${context.baseUrl}/profile/avatar`, {
      headers: { Authorization: `Bearer ${registered.body.data.token}` },
    });
    assert.equal(avatarGet.status, 200);
    assert.equal(avatarGet.headers.get('content-type'), 'image/png');

    const avatarDelete = await fetch(`${context.baseUrl}/profile/avatar`, {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${registered.body.data.token}` },
    });
    assert.equal(avatarDelete.status, 204);

    const afterDelete = await fetch(`${context.baseUrl}/profile/avatar`, {
      headers: { Authorization: `Bearer ${registered.body.data.token}` },
    });
    assert.equal(afterDelete.status, 404);
  } finally {
    await context.close();
  }
});
