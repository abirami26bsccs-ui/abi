# SelfCareQuest

SelfCareQuest is a modular Flutter client, an independently deployable Express
API backed by SQLite, and a dedicated database schema directory organized as
a small monorepo.
The mobile app owns presentation and device integration; the API owns
application services and database access; SQL migrations live in their own
top-level `database/` folder; and OS alarm APIs stay strictly behind
`mobile/lib/platform/alarm/`.

## Repository layout

```text
selfcare_quest/
├── mobile/                  # Flutter/Dart client (package: selfcare_quest)
│   ├── lib/
│   │   ├── app/             # App composition, theme, startup
│   │   ├── core/            # Shared config, controller, repository, UI primitives
│   │   ├── features/        # Separate feature modules (clean architecture)
│   │   │   ├── auth/            # data / domain / presentation
│   │   │   ├── dashboard/       # presentation
│   │   │   ├── habits/          # data / domain / presentation
│   │   │   ├── missed_alerts/   # presentation
│   │   │   ├── profile/         # presentation
│   │   │   ├── progress/        # presentation
│   │   │   ├── proofs/          # domain / presentation
│   │   │   ├── quests/          # data / domain / presentation
│   │   │   ├── reminders/       # data / domain / presentation
│   │   │   ├── rewards/         # domain / presentation
│   │   │   ├── shell/           # presentation
│   │   │   └── sound_settings/  # presentation
│   │   └── platform/        # Device-specific boundaries (never imported by domain)
│   │       ├── alarm/           # AlarmChannelContract + MethodChannelAlarmScheduler
│   │       └── sound/           # SystemSoundPlayer
│   └── test/
├── backend/                 # Separate Node.js/Express API
│   ├── src/
│   │   ├── config/          # Environment validation
│   │   ├── database/        # SQLite initializer and migration runner
│   │   ├── middleware/      # 404 and error handling
│   │   ├── modules/         # Feature modules (auth, habits, quests, reminders)
│   │   ├── routes/          # Cross-cutting routes (health)
│   │   ├── app.js           # Express app factory
│   │   └── server.js        # HTTP server + graceful shutdown
│   └── test/
└── database/
    └── sqlite/              # Canonical SQLite schema and checksummed migrations
```

Feature code should depend inward: presentation calls domain use cases and
domain contracts; data implements those contracts. Device APIs are accessed
through the `platform/` boundary, never from domain logic, backend modules, or
database code. Database drivers and SQL remain inside `backend/` and
`database/`.

> **Note on Dart package naming:** Dart requires lowercase `snake_case` package
> names, so `mobile/pubspec.yaml` uses `name: selfcare_quest` while the app
> display name is `SelfCareQuest`.

The mobile client supports local persistence and an API-backed repository.
The Express API stores users, settings, activities, schedules, reminder events,
completions, proof metadata, and progression in SQLite; uploaded image bytes
are stored under `PROOF_STORAGE_DIR`. No demo users, activities, or progress
are inserted by database migrations. Sound preferences may remain device-local
in the mobile experience. The native alarm channel is a separate integration
boundary; see `mobile/lib/platform/alarm/README.md` for the Android/iOS handler
contract.

## Requirements

- Flutter SDK and Dart SDK compatible with `mobile/pubspec.yaml`
- Node.js 22.5 or newer and npm (`node:sqlite` is built in)

## Run the mobile client

The Flutter project is kept independent from the backend. Generate platform
wrappers for the targets you need from the mobile directory, then run it:

```powershell
cd mobile
flutter create --platforms android,ios .
flutter pub get
flutter run
```

The app currently targets Android and iOS for local proof-photo storage. After
generating iOS files, add the photo-library and camera usage descriptions
(`NSPhotoLibraryUsageDescription` and `NSCameraUsageDescription`) required by
`image_picker` to `ios/Runner/Info.plist`. The alarm method-channel boundary is
intentionally separate from feature and database code. Implement and register
native handlers for the target platforms before enabling OS alarm delivery.

## Run the API

```powershell
cd backend
npm install
Copy-Item .env.example .env
# Configure SQLITE_DB_PATH and optional production SMTP settings in .env.
npm run migrate
npm run dev
```

`npm run migrate` reads checksummed SQLite migrations from
`../database/sqlite/migrations` by default and tracks applied files in
`schema_migrations`. The server applies pending migrations before listening.
`SQLITE_DB_PATH` defaults to `../database/sqlite/selfcare_quest.db`; use
`MIGRATIONS_DIR` only when deploying the migration files elsewhere.

The API exposes `GET /api/v1/health/live` for process liveness and
`GET /api/v1/health/ready` for SQLite readiness. The latter returns HTTP 503
when the database is unavailable. Production password-reset delivery requires
`SMTP_HOST` and `SMTP_FROM`; development/test can inject a mail sender or leave
delivery unconfigured (in which case no reset token is created). Set
`CORS_ORIGINS` to a comma-separated list of exact allowed origins for browser
clients.

## Quality checks

```powershell
cd mobile
flutter analyze
flutter test
```

```powershell
cd backend
npm test
```
