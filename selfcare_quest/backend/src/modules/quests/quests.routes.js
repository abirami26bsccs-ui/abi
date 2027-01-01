import { Router } from 'express';

function mapQuest(row) {
  return {
    id: String(row.id),
    title: row.title,
    description: row.description,
    createdAt: row.created_at,
  };
}

export function createQuestsRouter({ db }) {
  const router = Router();

  router.get('/', async (_request, response) => {
    const rows = db
      .prepare(
        'SELECT id, title, description, created_at FROM achievements ORDER BY id ASC',
      )
      .all();
    response.status(200).json({ data: rows.map(mapQuest) });
  });

  return router;
}
