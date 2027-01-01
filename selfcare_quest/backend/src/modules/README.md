# Backend Feature Modules

Each backend domain feature lives in its own folder under `src/modules/` so
API routes and SQL queries remain clearly separated from Express startup
(`src/app.js`, `src/server.js`) and the shared Node `node:sqlite` database
initializer (`src/database/database.js`).

```text
src/modules/
├── auth/        # Authentication & session handling
├── habits/      # Daily habit tracking endpoints & SQL repositories
├── quests/      # Guided self-care quests endpoints & SQL repositories
└── reminders/   # Activity reminder scheduling & missed-alert endpoints
```

Recommended files inside each module as it is implemented:

- `<feature>.repository.js` — parameterized SQLite queries using the shared database
- `<feature>.service.js` — domain rules and validation
- `<feature>.routes.js` — Express router mounted from `src/app.js` under `/api/v1/<feature>`
