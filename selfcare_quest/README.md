# SelfCareQuest

SelfCareQuest is a modular Flutter client, an independently deployable Express
API, and a dedicated database schema directory organized as a small monorepo.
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
│   │   ├── database/        # PostgreSQL pool and migration runner
│   │   ├── middleware/      # 404 and error handling
│   │   ├── modules/         # Feature modules (auth, habits, quests, reminders)
│   │   ├── routes/          # Cross-cutting routes (health)
│   │   ├── app.js           # Express app factory
│   │   └── server.js        # HTTP server + graceful shutdown
│   └── test/
└── database/                # Isolated SQL schema migrations and seeds
    ├── migrations/          # Ordered forward-only SQL migrations
    └── seeds/               # Optional development seed scripts
```

Feature code should depend inward: presentation calls domain use cases and
domain contracts; data implements those contracts. Device APIs are accessed
through the `platform/` boundary, never from domain logic, backend modules, or
database code. Database drivers and SQL remain inside `backend/` and
`database/`.

> **Note on Dart package naming:** Dart requires lowercase `snake_case` package
> names, so `mobile/pubspec.yaml` uses `name: selfcare_quest` while the app
> display name is `SelfCareQuest`.

The mobile screens use persisted local data rather than sample content:
activities can be created/completed/rescheduled, missed alerts are derived from
due dates, proof photos are selected and stored locally, and progress/rewards
are calculated from completed activities. Sound preferences are saved on the
device. The native alarm channel is a separate integration boundary; see
`mobile/lib/platform/alarm/README.md` for the Android/iOS handler contract.

## Requirements

- Flutter SDK and Dart SDK compatible with `mobile/pubspec.yaml`
- Node.js 20 or newer and npm
- PostgreSQL 15 or newer for backend readiness and persistence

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
# Set DATABASE_URL in .env to a PostgreSQL database.
npm run migrate
npm run dev
```

`npm run migrate` reads `.sql` files from `../database/migrations` by default
(override with `MIGRATIONS_DIR` when deploying `backend/` standalone) and tracks
applied files in `schema_migrations`.

The API exposes `GET /api/v1/health/live` for process liveness and
`GET /api/v1/health/ready` for database readiness. The latter returns HTTP 503
when PostgreSQL is unavailable. Set `CORS_ORIGINS` to a comma-separated list of
exact allowed origins for browser clients.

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
