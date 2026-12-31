import { Router } from 'express';

import { POINTS_PER_ACTIVITY } from '../rewards/rewards.catalog.js';

function dateKey(value) {
  const date = value instanceof Date ? value : new Date(value);
  return date.toISOString().slice(0, 10);
}

function calculateStreak(activeDays, now) {
  const cursor = new Date(
    Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()),
  );
  if (!activeDays.has(dateKey(cursor))) {
    cursor.setUTCDate(cursor.getUTCDate() - 1);
  }
  let streak = 0;
  while (activeDays.has(dateKey(cursor))) {
    streak += 1;
    cursor.setUTCDate(cursor.getUTCDate() - 1);
  }
  return streak;
}

export function createProgressRouter({ pool, requireAuth }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const [remindersResult, proofsResult] = await Promise.all([
      pool.query(
        'SELECT scheduled_at, completed_at FROM reminders WHERE user_id = $1',
        [request.auth.userId],
      ),
      pool.query(
        'SELECT COUNT(*)::int AS proof_count FROM proofs WHERE user_id = $1',
        [request.auth.userId],
      ),
    ]);

    const now = new Date();
    const completed = [];
    let missedCount = 0;

    for (const row of remindersResult.rows) {
      if (row.completed_at) {
        completed.push(new Date(row.completed_at));
      } else if (new Date(row.scheduled_at).getTime() < now.getTime()) {
        missedCount += 1;
      }
    }

    const activeDays = new Set(completed.map(dateKey));
    const weeklyCounts = [];
    for (let offset = 6; offset >= 0; offset -= 1) {
      const day = new Date(
        Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()),
      );
      day.setUTCDate(day.getUTCDate() - offset);
      const key = dateKey(day);
      weeklyCounts.push({
        date: key,
        count: completed.filter((value) => dateKey(value) === key).length,
      });
    }

    response.status(200).json({
      data: {
        completedCount: completed.length,
        missedCount,
        points: completed.length * POINTS_PER_ACTIVITY,
        streak: calculateStreak(activeDays, now),
        proofCount: Number(proofsResult.rows[0]?.proof_count ?? 0),
        weeklyCounts,
      },
    });
  });

  return router;
}
