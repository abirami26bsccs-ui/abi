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
│   │   ├── features/        # Feature modules (data/domain/presentation)
│   │   └── platform/alarm/  # Device alarm channel boundary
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

## Requirements

- Flutter SDK and Dart SDK compatible with `mobile/pubspec.yaml`
- Node.js 20 or newer and npm
- PostgreSQL 15 or newer for backend readiness and persistence

## Run the mobile client

The Flutter project is kept independent from the backend. Generate platform
wrappers for the targets you need from the mobile directory, then run it:

```powershell
cd mobile
flutter create --platforms android,ios,web .
flutter pub get
flutter run
```

The alarm method-channel boundary is intentionally separate from feature and
database code. Implement and register native handlers for the target platforms
before enabling device alarm scheduling.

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
