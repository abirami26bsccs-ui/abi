# Selfcare Quest

Selfcare Quest is a Flutter client and independently deployable Express API
organized as a small monorepo. The mobile app owns presentation and device
integration; the API owns application services and PostgreSQL persistence.

## Repository layout

```text
selfcare_quest/
├── mobile/                 # Flutter/Dart client
│   ├── lib/
│   │   ├── app/             # App composition, routing and theme
│   │   ├── core/            # Shared primitives and configuration
│   │   ├── features/        # Dashboard, reminders, proof, progress, rewards, profile
│   │   └── platform/        # Separate alarm and sound adapters
│   └── test/
└── backend/                # Node.js/Express API
    ├── src/
    │   ├── config/
    │   ├── database/        # PostgreSQL pool and migrations
    │   ├── middleware/
    │   ├── routes/
    │   └── app.js
    └── test/
```

Feature code should depend inward: presentation calls domain use cases and
domain contracts; data implements those contracts. Device APIs are accessed
through the platform boundary, never from feature UI or backend code. Database
drivers and SQL remain inside the backend.

The mobile screens use persisted local data rather than sample content:
activities can be created/completed/rescheduled, missed alerts are derived from
due dates, proof photos are selected and stored locally, and progress/rewards
are calculated from completed activities. Sound preferences are saved on the
device. The native alarm channel is a separate integration boundary; OS alarm
delivery still needs platform handlers and permissions before it is enabled.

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
