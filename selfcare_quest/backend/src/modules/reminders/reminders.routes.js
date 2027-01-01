import { Router } from 'express';

import { withTransaction } from '../../../../database/sqlite/migrate.js';
import { ApiError } from '../../errors/api_error.js';
import {
  ensureObjectBody,
  parsePositiveInt,
  requireBoolean,
  requireIsoDate,
  requireNonEmptyString,
} from '../../middleware/validate.js';
import { POINTS_PER_ACTIVITY } from '../rewards/rewards.catalog.js';

function toIso(value) {
  return value ?? null;
}

function mapReminder(row) {
  return {
    id: String(row.id),
    title: row.title,
    dueAt: toIso(row.scheduled_at),
    completedAt: toIso(row.completed_at),
    createdAt: toIso(row.created_at),
    updatedAt: toIso(row.updated_at),
  };
}

const reminderSelect = `
  SELECT re.id, a.title, re.scheduled_at, c.completed_at,
         re.created_at, re.updated_at
  FROM reminder_events re
  JOIN activities a ON a.id = re.activity_id AND a.user_id = re.user_id
                     AND a.activity_type = 'reminder'
  JOIN schedules s ON s.id = re.schedule_id AND s.activity_id = re.activity_id
                   AND s.user_id = re.user_id
  LEFT JOIN completions c
    ON c.reminder_event_id = re.id AND c.user_id = re.user_id
`;

function getReminder(db, id, userId) {
  return db.prepare(`${reminderSelect} WHERE re.id = ? AND re.user_id = ?`).get(
    id,
    userId,
  );
}

export function createRemindersRouter({ db, requireAuth }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const status = request.query.status;
    let filterSql = '';
    const now = new Date().toISOString();

    if (status === 'completed') {
      filterSql = "AND re.status = 'completed'";
    } else if (status === 'missed') {
      filterSql = "AND re.status <> 'completed' AND re.scheduled_at < ?";
    } else if (status === 'upcoming') {
      filterSql = "AND re.status <> 'completed' AND re.scheduled_at >= ?";
    } else if (status !== undefined) {
      throw ApiError.badRequest(
        'Query parameter "status" must be upcoming, completed, or missed.',
      );
    }

    const params = [request.auth.userId];
    if (status === 'missed' || status === 'upcoming') params.push(now);
    const rows = db
      .prepare(
        `${reminderSelect}
         WHERE re.user_id = ? ${filterSql}
         ORDER BY re.scheduled_at ASC`,
      )
      .all(...params);
    response.status(200).json({ data: rows.map(mapReminder) });
  });

  router.get('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'reminder id');
    const row = getReminder(db, id, request.auth.userId);
    if (!row) throw ApiError.notFound('Reminder not found.');
    response.status(200).json({ data: mapReminder(row) });
  });

  router.post('/', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const title = requireNonEmptyString(body.title, 'title', { maxLength: 140 });
    const dueAt = requireIsoDate(body.dueAt, 'dueAt').toISOString();

    const id = withTransaction(db, () => {
      const activity = db
        .prepare(
          `INSERT INTO activities (user_id, title, activity_type)
           VALUES (?, ?, 'reminder') RETURNING id`,
        )
        .get(request.auth.userId, title);
      const schedule = db
        .prepare(
          `INSERT INTO schedules (activity_id, user_id, scheduled_for, next_fire_at)
           VALUES (?, ?, ?, ?)
           RETURNING id`,
        )
        .get(activity.id, request.auth.userId, dueAt, dueAt);
      const event = db
        .prepare(
          `INSERT INTO reminder_events
             (schedule_id, activity_id, user_id, scheduled_at)
           VALUES (?, ?, ?, ?)
           RETURNING id`,
        )
        .get(schedule.id, activity.id, request.auth.userId, dueAt);
      return event.id;
    });

    response.status(201).json({
      data: mapReminder(getReminder(db, id, request.auth.userId)),
    });
  });

  router.patch('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'reminder id');
    const body = ensureObjectBody(request.body);
    const activity = db
      .prepare(
        `SELECT activity_id, schedule_id FROM reminder_events
         WHERE id = ? AND user_id = ?`,
      )
      .get(id, request.auth.userId);
    if (!activity) throw ApiError.notFound('Reminder not found.');

    const updates = [];
    const values = [];
    if (body.title !== undefined) {
      values.push(requireNonEmptyString(body.title, 'title', { maxLength: 140 }));
      updates.push('title = ?');
    }

    let dueAt;
    if (body.dueAt !== undefined) {
      dueAt = requireIsoDate(body.dueAt, 'dueAt').toISOString();
    }

    let completed;
    if (body.completed !== undefined) {
      completed = requireBoolean(body.completed, 'completed');
    }

    if (updates.length === 0 && dueAt === undefined && completed === undefined) {
      throw ApiError.badRequest(
        'Provide at least one field to update (title, dueAt, completed).',
      );
    }

    withTransaction(db, () => {
      if (updates.length > 0) {
        db.prepare(
          `UPDATE activities SET ${updates.join(', ')},
             updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
           WHERE id = ? AND user_id = ?`,
        ).run(...values, activity.activity_id, request.auth.userId);
      }

      if (dueAt !== undefined) {
        db.prepare(
          `UPDATE schedules
           SET scheduled_for = ?, next_fire_at = ?,
               updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
           WHERE id = ? AND user_id = ?`,
        ).run(dueAt, dueAt, activity.schedule_id, request.auth.userId);
        db.prepare(
          `UPDATE reminder_events
           SET scheduled_at = ?, updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
           WHERE id = ? AND user_id = ?`,
        ).run(dueAt, id, request.auth.userId);
      }

      if (completed !== undefined) {
        if (completed) {
          const existingCompletion = db
            .prepare('SELECT id FROM completions WHERE reminder_event_id = ?')
            .get(id);
          if (!existingCompletion) {
            const completion = db
              .prepare(
                `INSERT INTO completions
                   (user_id, activity_id, reminder_event_id, completed_at)
                 VALUES (?, ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
                 RETURNING id`,
              )
              .get(request.auth.userId, activity.activity_id, id);
            db.prepare(
              `INSERT INTO xp_ledger
                 (user_id, completion_id, delta_xp, reason, idempotency_key)
               VALUES (?, ?, ?, 'reminder_completed', ?)`,
            ).run(
              request.auth.userId,
              completion.id,
              POINTS_PER_ACTIVITY,
              `reminder:${id}:complete:${completion.id}`,
            );
          }
          db.prepare(
            `UPDATE reminder_events
             SET status = 'completed',
                 updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
             WHERE id = ? AND user_id = ?`,
          ).run(id, request.auth.userId);
        } else {
          const completion = db
            .prepare(
              `SELECT id, user_id FROM completions
               WHERE reminder_event_id = ? AND user_id = ?`,
            )
            .get(id, request.auth.userId);
          if (completion) {
            db.prepare(
              `INSERT INTO xp_ledger
                 (user_id, completion_id, delta_xp, reason, idempotency_key)
               VALUES (?, ?, ?, 'reminder_reopened', ?)`,
            ).run(
              completion.user_id,
              completion.id,
              -POINTS_PER_ACTIVITY,
              `reminder:${id}:reopen:${completion.id}`,
            );
            db.prepare('DELETE FROM completions WHERE id = ?').run(completion.id);
          }
          db.prepare(
            `UPDATE reminder_events
             SET status = 'pending',
                 updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
             WHERE id = ? AND user_id = ?`,
          ).run(id, request.auth.userId);
        }
      }
    });

    const row = getReminder(db, id, request.auth.userId);
    if (!row) throw ApiError.notFound('Reminder not found.');
    response.status(200).json({ data: mapReminder(row) });
  });

  router.delete('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'reminder id');
    const result = db
      .prepare(
        `DELETE FROM activities
         WHERE id = (
           SELECT activity_id FROM reminder_events
           WHERE id = ? AND user_id = ?
         ) AND user_id = ? AND activity_type = 'reminder'`,
      )
      .run(id, request.auth.userId, request.auth.userId);
    if (result.changes === 0) {
      throw ApiError.notFound('Reminder not found.');
    }
    response.status(204).end();
  });

  return router;
}
