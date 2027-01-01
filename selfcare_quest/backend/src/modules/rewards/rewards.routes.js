import { Router } from 'express';

import { withTransaction } from '../../../../database/sqlite/migrate.js';
import { ApiError } from '../../errors/api_error.js';
import { REWARD_CATALOG } from './rewards.catalog.js';

function getUserPoints(db, userId) {
  const row = db
    .prepare(
      `SELECT COALESCE(SUM(delta_xp), 0) AS points
       FROM xp_ledger
       WHERE user_id = ?`,
    )
    .get(userId);
  return Number(row?.points ?? 0);
}

export function createRewardsRouter({ db, requireAuth }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const points = getUserPoints(db, request.auth.userId);
    const claims = db
      .prepare('SELECT reward_id, claimed_at FROM reward_claims WHERE user_id = ?')
      .all(request.auth.userId);
    const claimMap = new Map(claims.map((row) => [row.reward_id, row.claimed_at]));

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
    if (!reward) throw ApiError.notFound('Reward not found.');

    const userId = request.auth.userId;
    const claim = withTransaction(db, () => {
      const points = getUserPoints(db, userId);
      if (points < reward.pointsRequired) {
        throw ApiError.conflict(
          `Earn ${reward.pointsRequired - points} more points to unlock this reward.`,
          'REWARD_LOCKED',
        );
      }

      try {
        return db
          .prepare(
            `INSERT INTO reward_claims (user_id, reward_id)
             VALUES (?, ?) RETURNING reward_id, claimed_at`,
          )
          .get(userId, rewardId);
      } catch (error) {
        if (/UNIQUE constraint failed:\s*reward_claims\./i.test(error.message)) {
          throw ApiError.conflict(
            'This reward has already been claimed.',
            'REWARD_ALREADY_CLAIMED',
          );
        }
        throw error;
      }
    });

    response.status(201).json({
      data: {
        id: claim.reward_id,
        claimed: true,
        claimedAt: claim.claimed_at,
      },
    });
  });

  return router;
}
