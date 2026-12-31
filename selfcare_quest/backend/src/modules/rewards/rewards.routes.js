import { Router } from 'express';

import { ApiError } from '../../errors/api_error.js';
import { POINTS_PER_ACTIVITY, REWARD_CATALOG } from './rewards.catalog.js';

async function getUserPoints(pool, userId) {
  const result = await pool.query(
    `
      SELECT COUNT(*)::int AS completed_count
      FROM reminders
      WHERE user_id = $1 AND completed_at IS NOT NULL
    `,
    [userId],
  );
  const completedCount = Number(result.rows[0]?.completed_count ?? 0);
  return completedCount * POINTS_PER_ACTIVITY;
}

export function createRewardsRouter({ pool, requireAuth }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const [points, claimsResult] = await Promise.all([
      getUserPoints(pool, request.auth.userId),
      pool.query(
        'SELECT reward_id, claimed_at FROM reward_claims WHERE user_id = $1',
        [request.auth.userId],
      ),
    ]);

    const claimMap = new Map(
      claimsResult.rows.map((row) => [
        row.reward_id,
        row.claimed_at instanceof Date
          ? row.claimed_at.toISOString()
          : row.claimed_at,
      ]),
    );

    response.status(200).json({
      data: {
        points,
        items: REWARD_CATALOG.map((reward) => ({
          ...reward,
          unlocked: points >= reward.pointsRequired,
          claimed: claimMap.has(reward.id),
          claimedAt: claimMap.get(reward.id) ?? null,
        })),
      },
    });
  });

  router.post('/:id/claim', async (request, response) => {
    const rewardId = request.params.id;
    const reward = REWARD_CATALOG.find((item) => item.id === rewardId);
    if (!reward) {
      throw ApiError.notFound('Reward not found.');
    }

    const points = await getUserPoints(pool, request.auth.userId);
    if (points < reward.pointsRequired) {
      throw ApiError.conflict(
        `Earn ${reward.pointsRequired - points} more points to unlock this reward.`,
        'REWARD_LOCKED',
      );
    }

    const existing = await pool.query(
      'SELECT claimed_at FROM reward_claims WHERE user_id = $1 AND reward_id = $2',
      [request.auth.userId, rewardId],
    );
    if (existing.rows.length > 0) {
      throw ApiError.conflict('This reward has already been claimed.', 'REWARD_ALREADY_CLAIMED');
    }

    const inserted = await pool.query(
      `
        INSERT INTO reward_claims (user_id, reward_id)
        VALUES ($1, $2)
        RETURNING reward_id, claimed_at
      `,
      [request.auth.userId, rewardId],
    );

    const row = inserted.rows[0];
    response.status(201).json({
      data: {
        id: row.reward_id,
        claimed: true,
        claimedAt:
          row.claimed_at instanceof Date ? row.claimed_at.toISOString() : row.claimed_at,
      },
    });
  });

  return router;
}
