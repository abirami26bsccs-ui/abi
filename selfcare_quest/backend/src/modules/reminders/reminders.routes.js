import { Router } from 'express';
import { randomUUID } from 'node:crypto';

import { withTransaction } from '../../../../database/sqlite/migrate.js';
import { ApiError } from '../../errors/api_error.js';
import {
  ensureObjectBody,
  parsePositiveInt,
  requireBoolean,
  requireIsoDate,
  requireNonEmptyString,
} from '../../middleware/validate.js';
import { appendCompletionEvent } from '../completions/completion_events.js';
import { POINTS_PER_ACTIVITY } from '../rewards/rewards.catalog.js';
import { ensureUpcomingOccurrences, nextOccurrence } from './recurrence.js';

function toIso(value) {
  return value ?? null;
}

function mapReminder(row) {
  const completedAt = toIso(row.completed_at);
  const skippedAt = toIso(row.skipped_at);
  const dueAt = toIso(row.scheduled_at);
  const status = completedAt
    ? 'completed'
    : skippedAt
      ? 'skipped'
      : new Date(dueAt).getTime() < Date.now()
        ? 'missed'
        : 'pending';
  return {
    id: String(row.id),
    title: row.title,
    dueAt,
    completedAt,
    completionMethod: row.completion_method ?? null,
    recurrenceRule: row.recurrence_rule ?? 'once',
    timezone: row.timezone ?? 'UTC',
    status,
    isLate: completedAt != null && new Date(completedAt) > new Date(dueAt),
    createdAt: toIso(row.created_at),
    updatedAt: toIso(row.updated_at),
  };
}

const reminderSelect = `
  SELECT re.id, a.title, re.scheduled_at, re.skipped_at, c.completed_at,
         c.completion_method,
         s.recurrence_rule, s.timezone,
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
    withTransaction(db, () => {
      ensureUpcomingOccurrences(db, request.auth.userId);
    });

    if (status === 'completed') {
      filterSql = 'AND c.completed_at IS NOT NULL';
    } else if (status === 'missed') {
      filterSql =
        'AND c.completed_at IS NULL AND re.skipped_at IS NULL AND re.scheduled_at < ?';
    } else if (status === 'upcoming') {
      filterSql =
        'AND c.completed_at IS NULL AND re.skipped_at IS NULL AND re.scheduled_at >= ?';
    } else if (status === 'skipped') {
      filterSql = 'AND re.skipped_at IS NOT NULL';
    } else if (status === 'pending') {
      filterSql =
        'AND c.completed_at IS NULL AND re.skipped_at IS NULL AND re.scheduled_at >= ?';
    } else if (status !== undefined) {
      throw ApiError.badRequest(
        'Query parameter "status" must be upcoming, completed, missed, skipped, or pending.',
      );
    }

    const params = [request.auth.userId];
    if (
      status === 'missed' ||
      status === 'upcoming' ||
      status === 'pending'
    ) {
      params.push(now);
    }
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

  router.get('/:id/history', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'reminder id');
    const reminder = db
      .prepare(
        'SELECT id FROM reminder_events WHERE id = ? AND user_id = ?',
      )
      .get(id, request.auth.userId);
    if (!reminder) throw ApiError.notFound('Reminder not found.');

    const events = db
      .prepare(
        `SELECT id, event_type, completion_method, occurred_at, scheduled_at
         FROM completion_events
         WHERE reminder_event_id = ? AND user_id = ?
         ORDER BY occurred_at ASC, id ASC`,
      )
      .all(id, request.auth.userId)
      .map((event) => ({
        id: String(event.id),
        status: event.event_type,
        completionMethod: event.completion_method,
        occurredAt: event.occurred_at,
        scheduledAt: event.scheduled_at,
      }));
    response.status(200).json({ data: events });
  });

  router.post('/', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const title = requireNonEmptyString(body.title, 'title', { maxLength: 140 });
    const dueAt = requireIsoDate(body.dueAt, 'dueAt').toISOString();
    const recurrenceRule = body.recurrenceRule ?? 'once';
    if (!['once', 'daily', 'weekdays', 'weekly'].includes(recurrenceRule)) {
      throw ApiError.badRequest(
        'Validation failed.',
        [{
          field: 'recurrenceRule',
          message: 'Must be once, daily, weekdays, or weekly.',
        }],
      );
    }

    const id = withTransaction(db, () => {
      const timezone =
        db
          .prepare('SELECT timezone FROM settings WHERE user_id = ?')
          .get(request.auth.userId)?.timezone ?? 'UTC';
      const nextFireAt =
        nextOccurrence(dueAt, recurrenceRule, timezone)?.toISOString() ?? null;
      const activity = db
        .prepare(
          `INSERT INTO activities (user_id, title, activity_type)
           VALUES (?, ?, 'reminder') RETURNING id`,
        )
        .get(request.auth.userId, title);
      const schedule = db
        .prepare(
          `INSERT INTO schedules
             (activity_id, user_id, scheduled_for, recurrence_rule, timezone,
              next_fire_at)
           VALUES (?, ?, ?, ?, ?, ?)
           RETURNING id`,
        )
        .get(
          activity.id,
          request.auth.userId,
          dueAt,
          recurrenceRule,
          timezone,
          nextFireAt,
        );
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
        `SELECT re.activity_id, re.schedule_id, re.scheduled_at, re.skipped_at,
                s.recurrence_rule
         FROM reminder_events re
         JOIN schedules s ON s.id = re.schedule_id
                          AND s.activity_id = re.activity_id
                          AND s.user_id = re.user_id
         WHERE re.id = ? AND re.user_id = ?`,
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
    if (body.status !== undefined) {
      if (!['completed', 'skipped', 'pending'].includes(body.status)) {
        throw ApiError.badRequest(
          'Validation failed.',
          [{ field: 'status', message: 'Must be completed, skipped, or pending.' }],
        );
      }
      const statusCompletion = body.status === 'completed';
      if (completed !== undefined && completed !== statusCompletion) {
        throw ApiError.badRequest(
          'Provide either status or completed, not conflicting values.',
        );
      }
      completed = statusCompletion;
    }
    const method = body.method === undefined
      ? 'tap'
      : requireNonEmptyString(body.method, 'method', { maxLength: 20 });
    if (!['tap', 'timer', 'check_in', 'proof'].includes(method)) {
      throw ApiError.badRequest(
        'Validation failed.',
        [{ field: 'method', message: 'Must be tap, timer, check_in, or proof.' }],
      );
    }
    if (body.method !== undefined && completed !== true) {
      throw ApiError.badRequest('A completion method requires status completed.');
    }
    const note = body.note === undefined
      ? ''
      : requireNonEmptyString(body.note, 'note', { maxLength: 1000 });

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
        if (activity.recurrence_rule === 'once') {
          db.prepare(
            `UPDATE schedules
             SET scheduled_for = ?, next_fire_at = ?,
                 updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
             WHERE id = ? AND user_id = ?`,
          ).run(dueAt, dueAt, activity.schedule_id, request.auth.userId);
        }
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
                   (user_id, activity_id, reminder_event_id, completed_at,
                    completion_method, note)
                 VALUES (?, ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ', 'now'), ?, ?)
                 RETURNING id, completed_at`,
              )
              .get(request.auth.userId, activity.activity_id, id, method, note);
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
            appendCompletionEvent(db, {
              userId: request.auth.userId,
              activityId: activity.activity_id,
              reminderEventId: id,
              completionId: completion.id,
              eventType: 'completed',
              completionMethod: method,
              occurredAt: completion.completed_at,
              scheduledAt: dueAt ?? activity.scheduled_at,
              idempotencyKey: `reminder:${id}:complete:${completion.id}`,
            });
          }
          db.prepare(
            `UPDATE reminder_events
             SET status = 'completed',
                 skipped_at = NULL,
                 updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
             WHERE id = ? AND user_id = ?`,
          ).run(id, request.auth.userId);
        } else {
          const completion = db
            .prepare(
              `SELECT id, user_id, completed_at, completion_method
               FROM completions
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
            appendCompletionEvent(db, {
              userId: completion.user_id,
              activityId: activity.activity_id,
              reminderEventId: id,
              completionId: completion.id,
              eventType: 'reopened',
              completionMethod: completion.completion_method,
              occurredAt: new Date().toISOString(),
              scheduledAt: dueAt ?? activity.scheduled_at,
              idempotencyKey: `reminder:${id}:reopen:${completion.id}`,
            });
            db.prepare('DELETE FROM completions WHERE id = ?').run(completion.id);
          }
          if (body.status === 'skipped' && activity.skipped_at === null) {
            const occurredAt = new Date().toISOString();
            appendCompletionEvent(db, {
              userId: request.auth.userId,
              activityId: activity.activity_id,
              reminderEventId: id,
              eventType: 'skipped',
              occurredAt,
              scheduledAt: dueAt ?? activity.scheduled_at,
              idempotencyKey: `reminder:${id}:skip:${randomUUID()}`,
            });
          } else if (
            body.status !== 'skipped' &&
            activity.skipped_at !== null
          ) {
            appendCompletionEvent(db, {
              userId: request.auth.userId,
              activityId: activity.activity_id,
              reminderEventId: id,
              eventType: 'unskipped',
              occurredAt: new Date().toISOString(),
              scheduledAt: dueAt ?? activity.scheduled_at,
              idempotencyKey: `reminder:${id}:unskip:${randomUUID()}`,
            });
          }
          db.prepare(
            `UPDATE reminder_events
             SET status = 'pending',
                 skipped_at = CASE WHEN ? THEN COALESCE(skipped_at, ?)
                                   ELSE NULL END,
                 updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
             WHERE id = ? AND user_id = ?`,
          ).run(
            body.status === 'skipped' ? 1 : 0,
            new Date().toISOString(),
            id,
            request.auth.userId,
          );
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
