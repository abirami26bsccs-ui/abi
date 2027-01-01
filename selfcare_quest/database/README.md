# SelfCareQuest Database

The backend's canonical persistence layer is SQLite through Node.js's built-in
`node:sqlite` module (Node.js 22.5 or newer). The Flutter client remains
independent and does not access this database directly.

## Structure

```text
database/
└── sqlite/
    ├── migrations/   # Ordered, forward-only, checksummed pure-DDL migrations
    ├── migrate.js    # SQLite migration runner
    └── README.md     # Schema and migration details
```

The schema covers users, access/refresh sessions, settings, activities,
schedules, reminder events, completions, proof metadata, XP ledger entries,
achievements, and reward claims. Foreign keys, ownership constraints, checks,
and indexes enforce integrity. Migrations do not seed users, activities, or
progress.

## Run the backend

```powershell
cd backend
npm install
Copy-Item .env.example .env
npm run migrate
npm run dev
```

`SQLITE_DB_PATH` defaults to `../database/sqlite/selfcare_quest.db` when running
from `backend/`. The server runs the same migration runner before listening.
Set `MIGRATIONS_DIR` only when the SQLite migrations are stored elsewhere.

The database initializer enables SQLite foreign keys, WAL for file-backed
databases, and a 5-second busy timeout. Uploaded avatar/proof image bytes
remain in `PROOF_STORAGE_DIR`; their metadata and ownership are stored in
SQLite.
