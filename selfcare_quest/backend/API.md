# SelfCareQuest REST API (v1)

Base URL: `http://localhost:3000/api/v1`

## Environment Variables

| Variable | Required | Default | Description |
| --- | --- | --- | --- |
| `NODE_ENV` | No | `development` | `development`, `test`, or `production` |
| `PORT` | No | `3000` | TCP port (`1`–`65535`) |
| `LOG_LEVEL` | No | `info` (`silent` in `test`) | `debug`, `info`, `warn`, `error`, or `silent` |
| `SQLITE_DB_PATH` | No | `../database/sqlite/selfcare_quest.db` | SQLite file path; `:memory:` is supported for tests |
| `CORS_ORIGINS` | No | empty | Comma-separated exact allowed browser origins |
| `SESSION_TTL_DAYS` | No | `30` | Legacy alias for `REFRESH_TOKEN_TTL_DAYS` |
| `ACCESS_TOKEN_TTL_MINUTES` | No | `15` | Access token lifetime (`1`–`1440` min) |
| `REFRESH_TOKEN_TTL_DAYS` | No | `30` | Refresh token lifetime (`1`–`365` days) |
| `RESET_TOKEN_TTL_MINUTES` | No | `30` | Password reset token lifetime (`5`–`180` min) |
| `MIGRATIONS_DIR` | No | `../database/sqlite/migrations` | Override SQLite migrations directory |
| `PROOF_STORAGE_DIR` | No | `./storage/proofs` | Directory for uploaded proof images |
| `SMTP_HOST` | Production | — | SMTP server hostname for password reset delivery |
| `SMTP_PORT` | No | `587` | SMTP server port (`1`–`65535`) |
| `SMTP_SECURE` | No | `false` | Use implicit TLS when `true` (typically port 465) |
| `SMTP_USER` / `SMTP_PASSWORD` | No | — | Optional SMTP credentials; must be set together |
| `SMTP_FROM` | Production | — | Sender address used for password reset emails |

The API uses Node's built-in `node:sqlite` (Node.js 22.5 or newer). Startup
applies checksummed, forward-only SQLite migrations before opening the HTTP
listener. SQLite foreign keys, WAL mode (for file-backed databases), and a
5-second busy timeout are enabled by the database initializer.

Password reset delivery is injected into the auth module. The server uses the
SMTP settings above in production; `SMTP_HOST` and `SMTP_FROM` are required
there. In development/test, SMTP is optional: without an injected sender or
SMTP settings, the endpoint still returns the same generic `202` response,
does not create a reset token, and logs only that delivery is unavailable.
Test applications should inject `sendPasswordResetEmail` into `createApp` to
capture reset messages. Delivery failures invalidate the generated token and
return the same generic response. Reset tokens are never included in API
responses or application logs.

## Standard Formats

### Request & Response Headers
- `Content-Type: application/json` for JSON bodies (max `100kb`; legacy JSON proof uploads allow `8mb`) or `multipart/form-data` for proof uploads (image max `5 MB`)
- `Authorization: Bearer <token>` on all protected routes
- `X-Request-Id` is echoed or generated on every response for log correlation

### Success Envelope
```json
{
  "data": {}
}
```
Health endpoints return `{ "status": "ok" }` directly. `DELETE` and `/auth/logout` return `204 No Content`.

### Error Envelope
```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Validation failed.",
    "requestId": "9c2e8e88-...",
    "details": [
      { "field": "title", "message": "Must not be empty." }
    ]
  }
}
```

### Status Codes
| Code | Meaning |
| --- | --- |
| `200` | Request succeeded |
| `201` | Resource created |
| `204` | Action succeeded with no body |
| `400` | Validation error, invalid JSON, or malformed ID |
| `401` | Missing, invalid, or expired bearer token |
| `404` | Route or resource not found |
| `409` | Conflict (duplicate email, locked reward, already claimed) |
| `413` | Payload or image exceeds size limit |
| `500` | Unexpected server error |
| `503` | Database readiness check failed |

---

## Endpoints

### Index & Health (Public)
- `GET /api/v1` — Lists API version and endpoint groups (`200`)
- `GET /api/v1/health/live` — Process liveness (`200`)
- `GET /api/v1/health/ready` — Database readiness (`200` or `503`)

### Auth
- `POST /api/v1/auth/register` (Public, `201`)
  - Body: `{ "displayName": "Asha", "email": "user@example.com", "password": "Password1" }`
  - Rules: `displayName` 2–80 chars (also accepts `name`), valid case-insensitive unique email, password 8–128 chars with at least one letter and one number. Returns `409 EMAIL_EXISTS` on duplicate account (including concurrent unique-constraint races).
  - Passwords are hashed server-side with versioned `scrypt` (`scrypt$16384$8$1$<salt>$<hash>`) and verified using `crypto.timingSafeEqual`. Only SHA-256 hashes of opaque access and refresh tokens are stored in SQLite `sessions` and `refresh_tokens`.
  - Response: `{ "data": { "token": "...", "tokenType": "Bearer", "expiresAt": "...", "refreshToken": "...", "refreshExpiresAt": "...", "user": { "id", "email", "displayName", "soundsEnabled", "createdAt" } } }`
- `POST /api/v1/auth/login` (Public, `200`)
  - Body: `{ "email": "user@example.com", "password": "Password1" }`
  - Response: `{ "data": { "token": "...", "tokenType": "Bearer", "expiresAt": "...", "refreshToken": "...", "refreshExpiresAt": "...", "user": { ... } } }`
- `POST /api/v1/auth/refresh` (Public, `200`)
  - Body: `{ "refreshToken": "..." }`
  - Rotates both access and refresh tokens atomically; reusing a rotated token returns `401`.
- `POST /api/v1/auth/forgot-password` (Public, `202`)
  - Body: `{ "email": "user@example.com" }`
  - Always returns the same generic message to prevent account enumeration; sends a single-use token through the configured mail sender and never returns or logs the token.
- `POST /api/v1/auth/reset-password` (Public, `200`)
  - Body: `{ "token": "...", "password": "NewPassword2" }`
  - Single-use expiring token (`400 INVALID_RESET_TOKEN` otherwise). Hashes the new password and revokes **all** existing sessions for the account.
- `POST /api/v1/auth/logout` (Auth, `204`)
- `GET /api/v1/auth/me` (Auth, `200`) — `{ "data": { "user": { ... } } }`

### Profile (Auth)
- `GET /api/v1/profile` (`200`) — `{ "data": { "id", "email", "displayName", "avatarUrl", "timezone", "wakeTime", "sleepTime", "soundsEnabled", "notificationsEnabled", "exactAlarmsEnabled", "updatedAt" } }`
- `PATCH /api/v1/profile` (`200`) — Partial update (`timezone` must be a valid IANA name; `wakeTime`/`sleepTime` must be 24-hour `HH:MM`)
- `PUT /api/v1/profile/avatar` (`200`) — `{ "extension": "jpg|jpeg|png|webp", "contentBase64": "..." }` (max `2 MB` decoded)
- `GET /api/v1/profile/avatar` (`200` / `404`) — Authenticated binary image stream
- `DELETE /api/v1/profile/avatar` (`204`) — Removes the user's profile avatar

### Reminders (Auth)
- `GET /api/v1/reminders` (`200`) — Optional query `?status=pending|upcoming|completed|missed|skipped`
- `GET /api/v1/reminders/:id` (`200`)
- `GET /api/v1/reminders/:id/history` (`200`) — Returns append-only lifecycle events with status, completion method, occurrence time, and the scheduled instance time.
- `POST /api/v1/reminders` (`201`) — `{ "title": "Drink water", "dueAt": "2026-12-31T10:00:00.000Z", "recurrenceRule": "daily" }`. `recurrenceRule` is optional and accepts `once`, `daily`, `weekdays`, or `weekly`; recurring instances are materialized up to 30 days ahead in the account timezone when reminders are listed.
- `PATCH /api/v1/reminders/:id` (`200`) — `{ "title"?, "dueAt"?, "completed"?, "status"?: "completed|skipped|pending", "method"?: "tap|timer|check_in|proof", "note"? }`. A completion uses the server timestamp, links the schedule instance, and records its method. Reopening reverses XP without erasing the lifecycle history. Late status is computed against the scheduled deadline. Completing remains an explicit user action; uploading proof alone does not complete an activity.
- `DELETE /api/v1/reminders/:id` (`204`)

### Habits (Auth)
- `GET /api/v1/habits` (`200`)
- `POST /api/v1/habits` (`201`) — `{ "title": "Stretch for 5 minutes" }`
- `PATCH /api/v1/habits/:id` (`200`) — `{ "title"?, "isCompletedToday"? }`
- `DELETE /api/v1/habits/:id` (`204`)

### Quests (Public)
- `GET /api/v1/quests` (`200`) — `{ "data": [{ "id", "title", "description", "createdAt" }] }`; returns an empty list until achievement/quest definitions exist (no sample definitions are seeded).

### Proofs (Auth)
- `GET /api/v1/proofs` (`200`) — `{ "data": [{ "id", "title", "mimeType", "sizeBytes", "imageUrl", "createdAt", "verificationStatus", "activityId" }] }`
- `POST /api/v1/proofs` (`201`) — `multipart/form-data` with `title`, an `image` file, and optional `activityId`/`completionId` fields (max `5 MB`). A legacy JSON base64 body is also accepted. The server validates image signatures and checks ownership before associating an activity or completion. `verificationStatus` is `uploaded`; it does not imply completion or proof approval.
- `GET /api/v1/proofs/:id/image` (`200`) — Raw binary image with `Content-Type`
- `DELETE /api/v1/proofs/:id` (`204`)

Proof metadata and ownership are persisted in SQLite; image bytes are stored
under `PROOF_STORAGE_DIR`.

### Progress (Auth)
- `GET /api/v1/progress` (`200`)
  - Response: `{ "data": { "completedCount", "missedCount", "skippedCount", "lateCount", "points", "streak", "proofCount", "weeklyCounts": [{ "date": "YYYY-MM-DD", "count": 0 }] } }`. Completed counts, streaks, and weekly totals include both habit and reminder completions; missed counts include overdue, incomplete, non-skipped reminders only. Points are the net sum of the XP ledger, so reopening a completion reverses its earned XP.
- `GET /api/v1/progress/monthly?month=YYYY-MM` (`200`) — Returns every local calendar day in the requested month using the authenticated user's IANA timezone, with completed, late, missed, skipped, pending, net XP, earned XP, and reversed XP totals. `month` defaults to the current month for that user; invalid values return `400`.

### Rewards (Auth)
- `GET /api/v1/rewards` (`200`) — `{ "data": { "points", "items": [{ "id", "title", "description", "pointsRequired", "unlocked", "claimed", "claimedAt" }] } }`
- `POST /api/v1/rewards/:id/claim` (`201`) — Claims an unlocked badge (`404` unknown, `409` locked or already claimed)
