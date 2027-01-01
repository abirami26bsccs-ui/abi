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

The mobile client has a SharedPreferences-backed local repository and an
API-backed repository. The current app startup selects the API-backed
repository; it does not yet queue offline mutations or sync a local SQLite
outbox.
The Express API stores users, settings, activities, schedules, reminder events,
completions, proof metadata, and progression in SQLite; uploaded image bytes
are stored under `PROOF_STORAGE_DIR`. No demo users, activities, or progress
are inserted by database migrations. Sound preferences may remain device-local
in the mobile experience. The native alarm channel currently has only its Dart
contract and adapter; there is no generated Android wrapper or native alarm
handler in this repository yet. Do not rely on it for delivered alarms.

## Requirements

- Flutter SDK with Dart `>=3.8.0 <4.0.0`
- Android Studio or Android command-line tools, Android SDK/platform tools, and
  a supported JDK for Android builds
- Node.js 22.5 or newer and npm (`node:sqlite` is built in)

## Run the mobile client

The Flutter project is kept independent from the backend. The Android wrapper is generated from the Flutter project. From the mobile
directory:

```powershell
cd selfcare_quest\mobile
flutter doctor -v
flutter create --platforms android .
flutter pub get
flutter analyze
flutter test
```

Start the API in a separate terminal before signing in. Android Emulator
clients should use `http://10.0.2.2:3000/api/v1`; physical devices need the
development computer's LAN address and a reachable API port. Supply the URL
at run/build time:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

Use HTTPS for release builds. Do not embed credentials or signing secrets in
`--dart-define` values. The photo picker/camera permissions are requested when
the user chooses those actions; review the generated Android manifest and
plugin setup before release.

The app's alarm adapter has no native Android implementation yet. Android
exact-alarm permission, notification channel, reboot recovery, and stop/snooze
actions must be implemented and tested on a device before presenting alarms as
reliable. Android may defer or suppress alarms due to permission state,
force-stop, battery policies, and OS version.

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
The monthly progress contract is
`GET /api/v1/progress/monthly?month=YYYY-MM`; date buckets use the user's saved
timezone. See `backend/API.md` for request/response details.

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
npm audit --omit=dev
```

## Android release APK

After installing the Flutter and Android toolchains, generating the Android
wrapper, running tests, and implementing/testing the native alarm integration,
build an APK with the production API URL:

```powershell
cd selfcare_quest\mobile
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com/api/v1
```

The APK is written to
`build\app\outputs\flutter-apk\app-release.apk`. Configure Android signing
through local Gradle properties or a CI secret store; never commit keystores or
passwords. This repository does not currently include a verified release APK,
native alarm implementation, offline mutation queue, or recurring schedule
editor. Verify those features on physical devices before release.
