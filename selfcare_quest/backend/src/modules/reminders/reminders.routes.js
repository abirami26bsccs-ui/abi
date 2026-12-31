import { Router } from 'express';

import { ApiError } from '../../errors/api_error.js';
import {
  ensureObjectBody,
  parsePositiveInt,
  requireBoolean,
  requireIsoDate,
  requireNonEmptyString,
} from '../../middleware/validate.js';

function toIso(value) {
  if (!value) return null;
  return value instanceof Date ? value.toISOString() : value;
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

export function createRemindersRouter({ pool, requireAuth }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const status = request.query.status;
    let filterSql = '';

    if (status === 'completed') {
      filterSql = 'AND completed_at IS NOT NULL';
    } else if (status === 'missed') {
      filterSql = 'AND completed_at IS NULL AND scheduled_at < NOW()';
    } else if (status === 'upcoming') {
      filterSql = 'AND completed_at IS NULL AND scheduled_at >= NOW()';
    } else if (status !== undefined) {
      throw ApiError.badRequest(
        'Query parameter "status" must be upcoming, completed, or missed.',
      );
    }

    const result = await pool.query(
      `
        SELECT id, title, scheduled_at, completed_at, created_at, updated_at
        FROM reminders
        WHERE user_id = $1 ${filterSql}
        ORDER BY scheduled_at ASC
      `,
      [request.auth.userId],
    );

    response.status(200).json({ data: result.rows.map(mapReminder) });
  });

  router.get('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'reminder id');
    const result = await pool.query(
      `
        SELECT id, title, scheduled_at, completed_at, created_at, updated_at
        FROM reminders
        WHERE id = $1 AND user_id = $2
      `,
      [id, request.auth.userId],
    );

    if (result.rows.length === 0) {
      throw ApiError.notFound('Reminder not found.');
    }

    response.status(200).json({ data: mapReminder(result.rows[0]) });
  });

  router.post('/', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const title = requireNonEmptyString(body.title, 'title', { maxLength: 140 });
    const dueAt = requireIsoDate(body.dueAt, 'dueAt');

    const result = await pool.query(
      `
        INSERT INTO reminders (user_id, title, scheduled_at)
        VALUES ($1, $2, $3)
        RETURNING id, title, scheduled_at, completed_at, created_at, updated_at
      `,
      [request.auth.userId, title, dueAt.toISOString()],
    );

    response.status(201).json({ data: mapReminder(result.rows[0]) });
  });

  router.patch('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'reminder id');
    const body = ensureObjectBody(request.body);
    const updates = [];
    const values = [];

    if (body.title !== undefined) {
      values.push(requireNonEmptyString(body.title, 'title', { maxLength: 140 }));
      updates.push(`title = $${values.length}`);
    }

    if (body.dueAt !== undefined) {
      values.push(requireIsoDate(body.dueAt, 'dueAt').toISOString());
      updates.push(`scheduled_at = $${values.length}`);
    }

    if (body.completed !== undefined) {
      const isComplete = requireBoolean(body.completed, 'completed');
      updates.push(isComplete ? 'completed_at = NOW()' : 'completed_at = NULL');
    }

    if (updates.length === 0) {
      throw ApiError.badRequest(
        'Provide at least one field to update (title, dueAt, completed).',
      );
    }

    values.push(id, request.auth.userId);
    const result = await pool.query(
      `
        UPDATE reminders
        SET ${updates.join(', ')}, updated_at = NOW()
        WHERE id = $${values.length - 1} AND user_id = $${values.length}
        RETURNING id, title, scheduled_at, completed_at, created_at, updated_at
      `,
      values,
    );

    if (result.rows.length === 0) {
      throw ApiError.notFound('Reminder not found.');
    }

    response.status(200).json({ data: mapReminder(result.rows[0]) });
  });

  router.delete('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'reminder id');
    const result = await pool.query(
      'DELETE FROM reminders WHERE id = $1 AND user_id = $2 RETURNING id',
      [id, request.auth.userId],
    );

    if (result.rows.length === 0) {
      throw ApiError.notFound('Reminder not found.');
    }

    response.status(204).end();
  });

  return router;
}
