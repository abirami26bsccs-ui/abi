# SelfCareQuest Database

This directory owns all database schema artifacts, isolated from the Flutter
client (`../mobile/`) and Express application code (`../backend/`).

## Structure

```text
database/
├── migrations/   # Ordered, forward-only PostgreSQL migrations
├── seeds/        # Optional local/development seed scripts (PostgreSQL)
└── sqlite/       # SQLite schema, versioned pure-DDL migrations & runner
    ├── migrations/
    ├── migrate.js
    └── README.md
```

## Running migrations

The backend migration runner (`../backend/src/database/migrate.js`) loads `.sql`
files from this directory in lexicographical order and tracks applied files in a
`schema_migrations` table.

```powershell
cd ..\backend
npm run migrate
```

When deploying `backend/` standalone (for example inside a container), copy
`database/migrations/` into the image and set `MIGRATIONS_DIR` to its path.
