import { Router } from 'express';

function mapQuest(row) {
  return {
    id: String(row.id),
    title: row.title,
    description: row.description,
    createdAt:
      row.created_at instanceof Date ? row.created_at.toISOString() : row.created_at,
  };
}

export function createQuestsRouter({ pool }) {
  const router = Router();

  router.get('/', async (_request, response) => {
    const result = await pool.query(
      `
        SELECT id, title, description, created_at
        FROM quests
        ORDER BY id ASC
      `,
    );
    response.status(200).json({ data: result.rows.map(mapQuest) });
  });

  return router;
}
