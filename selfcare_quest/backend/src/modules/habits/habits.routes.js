import { Router } from 'express';

import { ApiError } from '../../errors/api_error.js';
import {
  ensureObjectBody,
  parsePositiveInt,
  requireBoolean,
  requireNonEmptyString,
} from '../../middleware/validate.js';

function todayIsoDate() {
  return new Date().toISOString().slice(0, 10);
}

function mapHabit(row) {
  const completedOn =
    row.completed_on instanceof Date
      ? row.completed_on.toISOString().slice(0, 10)
      : row.completed_on;
  return {
    id: String(row.id),
    title: row.title,
    isCompletedToday: completedOn === todayIsoDate(),
    completedOn: completedOn ?? null,
    createdAt:
      row.created_at instanceof Date ? row.created_at.toISOString() : row.created_at,
  };
}

export function createHabitsRouter({ pool, requireAuth }) {
  const router = Router();
  router.use(requireAuth);

  router.get('/', async (request, response) => {
    const result = await pool.query(
      `
        SELECT id, title, completed_on, created_at
        FROM habits
        WHERE user_id = $1
        ORDER BY created_at ASC
      `,
      [request.auth.userId],
    );
    response.status(200).json({ data: result.rows.map(mapHabit) });
  });

  router.post('/', async (request, response) => {
    const body = ensureObjectBody(request.body);
    const title = requireNonEmptyString(body.title, 'title', { maxLength: 140 });

    const result = await pool.query(
      `
        INSERT INTO habits (user_id, title)
        VALUES ($1, $2)
        RETURNING id, title, completed_on, created_at
      `,
      [request.auth.userId, title],
    );
    response.status(201).json({ data: mapHabit(result.rows[0]) });
  });

  router.patch('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'habit id');
    const body = ensureObjectBody(request.body);
    const updates = [];
    const values = [];

    if (body.title !== undefined) {
      values.push(requireNonEmptyString(body.title, 'title', { maxLength: 140 }));
      updates.push(`title = $${values.length}`);
    }

    if (body.isCompletedToday !== undefined) {
      const done = requireBoolean(body.isCompletedToday, 'isCompletedToday');
      values.push(done ? todayIsoDate() : null);
      updates.push(`completed_on = $${values.length}`);
    }

    if (updates.length === 0) {
      throw ApiError.badRequest(
        'Provide at least one field to update (title, isCompletedToday).',
      );
    }

    values.push(id, request.auth.userId);
    const result = await pool.query(
      `
        UPDATE habits
        SET ${updates.join(', ')}, updated_at = NOW()
        WHERE id = $${values.length - 1} AND user_id = $${values.length}
        RETURNING id, title, completed_on, created_at
      `,
      values,
    );

    if (result.rows.length === 0) {
      throw ApiError.notFound('Habit not found.');
    }
    response.status(200).json({ data: mapHabit(result.rows[0]) });
  });

  router.delete('/:id', async (request, response) => {
    const id = parsePositiveInt(request.params.id, 'habit id');
    const result = await pool.query(
      'DELETE FROM habits WHERE id = $1 AND user_id = $2 RETURNING id',
      [id, request.auth.userId],
    );
    if (result.rows.length === 0) {
      throw ApiError.notFound('Habit not found.');
    }
    response.status(204).end();
  });

  return router;
}
