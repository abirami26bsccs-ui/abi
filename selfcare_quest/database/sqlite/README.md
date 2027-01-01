# SelfCareQuest SQLite Schema & Migrations

Pure DDL SQLite schema with foreign keys, unique constraints, `CHECK`
constraints, indexes, transactional execution, and SHA-256 checksummed
versioned migrations. **No sample users, dummy activities, or fabricated
progress rows are created.**

## Entity Relationship Overview

```mermaid
erDiagram
  users ||--o{ refresh_tokens : holds
  users ||--o{ sessions : authenticates
  users ||--|| settings : configures
  users ||--o{ activities : owns
  activities ||--o{ schedules : defines
  schedules ||--o{ reminder_events : emits
  activities ||--o{ completions : logs
  reminder_events |o--o| completions : resolves
  completions |o--o{ proof_metadata : attaches
  activities |o--o{ proof_metadata : references
  users ||--o{ xp_ledger : accrues
  completions |o--o{ xp_ledger : awards
  users ||--o{ user_achievements : unlocks
  achievements ||--o{ user_achievements : defines
```

## Migrations

| Version | File | Tables |
| --- | --- | --- |
| `001` | `migrations/001_core_identity_and_settings.sql` | `users`, `refresh_tokens`, `settings` |
| `002` | `migrations/002_activities_and_scheduling.sql` | `activities`, `schedules`, `reminder_events`, `completions`, `proof_metadata` |
| `003` | `migrations/003_progression_and_achievements.sql` | `xp_ledger`, `achievements`, `user_achievements` |
| `004` | `migrations/004_password_reset_tokens.sql` | `password_reset_tokens` |
| `005` | `migrations/005_profile_setup.sql` | Profile avatar storage key and preferred wake/sleep times |
| `006` | `migrations/006_backend_api_support.sql` | `sessions`, refresh-token/session link, avatar MIME metadata, `reward_claims`, activity types, daily habit-completion index |

## Running Migrations

Uses Node.js built-in `node:sqlite` (Node 22.5+, verified on Node 26.15.0 /
SQLite 3.54.1) with `PRAGMA foreign_keys = ON`, `WAL` journal mode for file
databases, and `BEGIN IMMEDIATE` transactions per migration.

```powershell
cd selfcare_quest\database\sqlite
# Defaults to ./selfcare_quest.db
node migrate.js
# Or specify a custom file path:
$env:SQLITE_DB_PATH = 'C:\path\to\selfcare_quest.db'
node migrate.js
```

The Express backend invokes the same checksummed migration runner before
starting, and readiness checks the live SQLite connection. Its default
`SQLITE_DB_PATH` points to `database/sqlite/selfcare_quest.db`; `:memory:` is
intended for tests.

## Design Notes

- **Ownership integrity:** Composite foreign keys `(activity_id, user_id)` on
  `schedules` and `completions`, and `(schedule_id, activity_id, user_id)` on
  `reminder_events`, prevent cross-user references.
- **No accidental null cascades:** Optional `ON DELETE SET NULL` references
  (`completions.reminder_event_id`, `proof_metadata.completion_id`,
  `proof_metadata.activity_id`, `xp_ledger.completion_id`) use single-column
  nullable foreign keys so `NOT NULL` owner columns are preserved on delete.
- **Idempotency & auditability:** `reminder_events` enforces
  `UNIQUE(schedule_id, scheduled_at)`, `completions` enforces unique
  `reminder_event_id`, `xp_ledger` enforces unique `idempotency_key`, and
  `schema_migrations` verifies SHA-256 checksums of already-applied files.
- **Empty by design:** None of the migration files contain `INSERT` statements.
  The public quests endpoint also remains empty until definitions are added;
  users, activities, completions, and other progress are never seeded.
- **API ownership:** Habits and reminders are persisted as typed activities,
  schedules, reminder events, and completions. Proof metadata is stored here;
  image bytes remain in the configured file storage directory.
