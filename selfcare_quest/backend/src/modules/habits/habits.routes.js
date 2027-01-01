import { Router } from 'express';

import { withTransaction } from '../../../../database/sqlite/migrate.js';
import { ApiError } from '../../errors/api_error.js';
import {
  ensureObjectBody,
  parsePositiveInt,
  requireBoolean,
  requireNonEmptyString,
} from '../../middleware/validate.js';
import { appendCompletionEvent } from '../completions/completion_events.js';
import { POINTS_PER_ACTIVITY } from '../rewards/rewards.catalog.js';

function todayIsoDate() {
  return new Date().toISOString().slice(0, 10);
}

function mapHabit(row) {
  const completedOn = row.completed_on ?? null;
  return {
    id: String(row.id),
    title: row.title,
    isCompletedToday: completedOn === todayIsoDate(),
    completedOn,
    createdAt: row.created_at,
  };
}

function getHabit(db, id, userId) {
  return db
    .prepare(
      `SELECT a.id, a.title, substr(MAX(c.completed_at), 1, 10) AS completed_on,
              a.created_at
       FROM activities a
       LEFT JOIN completions c
         ON c.activity_id = a.id AND c.user_id = a.user_id
            AND c.reminder_event_id IS NULL
       WHERE a.id = ? AND a.user_id = ? AND a.activity_type = 'habit'
         AND a.is_archived = 0
       GROUP BY a.id`,
    )
    .get(id, userId);
}

export function createHabitsRouter({ db, requireAuth }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const rows = db
      .prepare(
        `SELECT a.id, a.title, substr(MAX(c.completed_at), 1, 10) AS completed_on,
                a.created_at
         FROM activities a
         LEFT JOIN completions c
           ON c.activity_id = a.id AND c.user_id = a.user_id
              AND c.reminder_event_id IS NULL
         WHERE a.user_id = ? AND a.activity_type = 'habit' AND a.is_archived = 0
         GROUP BY a.id
         ORDER BY a.created_at ASC`,
      )
      .all(request.auth.userId);
    response.status(200).json({ data: rows.map(mapHabit) });
  });

  router.post('/', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const title = requireNonEmptyString(body.title, 'title', { maxLength: 140 });
    const row = db
      .prepare(
        `INSERT INTO activities (user_id, title, activity_type)
         VALUES (?, ?, 'habit')
         RETURNING id, title, created_at`,
      )
      .get(request.auth.userId, title);
    response.status(201).json({
      data: mapHabit({ ...row, completed_on: null }),
    });
  });

  router.patch('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'habit id');
    const body = ensureObjectBody(request.body);
    const updates = [];
    const values = [];

    if (body.title !== undefined) {
      values.push(requireNonEmptyString(body.title, 'title', { maxLength: 140 }));
      updates.push('title = ?');
    }

    let completion;
    if (body.isCompletedToday !== undefined) {
      completion = requireBoolean(body.isCompletedToday, 'isCompletedToday');
    }

    if (updates.length === 0 && completion === undefined) {
      throw ApiError.badRequest(
        'Provide at least one field to update (title, isCompletedToday).',
      );
    }

    values.push(id, request.auth.userId);
    withTransaction(db, () => {
      if (updates.length > 0) {
        const result = db
          .prepare(
            `UPDATE activities
             SET ${updates.join(', ')},
                 updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
             WHERE id = ? AND user_id = ? AND activity_type = 'habit'
               AND is_archived = 0`,
          )
          .run(...values);
        if (result.changes === 0) throw ApiError.notFound('Habit not found.');
      } else if (!getHabit(db, id, request.auth.userId)) {
        throw ApiError.notFound('Habit not found.');
      }

      if (completion === true) {
        const completionRow = db.prepare(
          `INSERT INTO completions
             (user_id, activity_id, completed_at, completion_method)
           SELECT ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ', 'now'), 'tap'
           WHERE NOT EXISTS (
             SELECT 1 FROM completions
             WHERE user_id = ? AND activity_id = ? AND reminder_event_id IS NULL
               AND substr(completed_at, 1, 10) = ?
           )
           RETURNING id, completed_at`,
        ).run(
          request.auth.userId,
          id,
          request.auth.userId,
          id,
          todayIsoDate(),
        );
        if (completionRow.changes > 0) {
          const created = db
            .prepare(
              `SELECT id, completed_at FROM completions
               WHERE user_id = ? AND activity_id = ? AND reminder_event_id IS NULL
                 AND substr(completed_at, 1, 10) = ?`,
            )
            .get(request.auth.userId, id, todayIsoDate());
          db.prepare(
            `INSERT INTO xp_ledger
               (user_id, completion_id, delta_xp, reason, idempotency_key)
             VALUES (?, ?, ?, 'habit_completed', ?)`,
          ).run(
            request.auth.userId,
            created.id,
            POINTS_PER_ACTIVITY,
            `habit:${id}:complete:${created.id}`,
          );
          appendCompletionEvent(db, {
            userId: request.auth.userId,
            activityId: id,
            completionId: created.id,
            eventType: 'completed',
            completionMethod: 'tap',
            occurredAt: created.completed_at,
            idempotencyKey: `habit:${id}:complete:${created.id}`,
          });
        }
      } else if (completion === false) {
        const completionRow = db
          .prepare(
            `SELECT id, completion_method
             FROM completions
             WHERE user_id = ? AND activity_id = ? AND reminder_event_id IS NULL
               AND substr(completed_at, 1, 10) = ?`,
          )
          .get(request.auth.userId, id, todayIsoDate());
        if (completionRow) {
          db.prepare(
            `INSERT INTO xp_ledger
               (user_id, completion_id, delta_xp, reason, idempotency_key)
             VALUES (?, ?, ?, 'habit_reopened', ?)`,
          ).run(
            request.auth.userId,
            completionRow.id,
            -POINTS_PER_ACTIVITY,
            `habit:${id}:reopen:${completionRow.id}`,
          );
          appendCompletionEvent(db, {
            userId: request.auth.userId,
            activityId: id,
            completionId: completionRow.id,
            eventType: 'reopened',
            completionMethod: completionRow.completion_method,
            occurredAt: new Date().toISOString(),
            idempotencyKey: `habit:${id}:reopen:${completionRow.id}`,
          });
          db.prepare('DELETE FROM completions WHERE id = ?').run(
            completionRow.id,
          );
        }
      }
    });

    const row = getHabit(db, id, request.auth.userId);
    if (!row) throw ApiError.notFound('Habit not found.');
    response.status(200).json({ data: mapHabit(row) });
  });

  router.delete('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'habit id');
    const result = db
      .prepare(
        `DELETE FROM activities
         WHERE id = ? AND user_id = ? AND activity_type = 'habit'
           AND is_archived = 0`,
      )
      .run(id, request.auth.userId);
    if (result.changes === 0) {
      throw ApiError.notFound('Habit not found.');
    }
    response.status(204).end();
  });

  return router;
}
