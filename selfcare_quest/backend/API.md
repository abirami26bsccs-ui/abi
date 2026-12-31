# SelfCareQuest REST API (v1)

Base URL: `http://localhost:3000/api/v1`

## Environment Variables

| Variable | Required | Default | Description |
| --- | --- | --- | --- |
| `NODE_ENV` | No | `development` | `development`, `test`, or `production` |
| `PORT` | No | `3000` | TCP port (`1`–`65535`) |
| `LOG_LEVEL` | No | `info` (`silent` in `test`) | `debug`, `info`, `warn`, `error`, or `silent` |
| `DATABASE_URL` | Yes | — | PostgreSQL connection string |
| `CORS_ORIGINS` | No | empty | Comma-separated exact allowed browser origins |
| `SESSION_TTL_DAYS` | No | `30` | Legacy alias for `REFRESH_TOKEN_TTL_DAYS` |
| `ACCESS_TOKEN_TTL_MINUTES` | No | `15` | Access token lifetime (`1`–`1440` min) |
| `REFRESH_TOKEN_TTL_DAYS` | No | `30` | Refresh token lifetime (`1`–`365` days) |
| `RESET_TOKEN_TTL_MINUTES` | No | `30` | Password reset token lifetime (`5`–`180` min) |
| `MIGRATIONS_DIR` | No | `../database/migrations` | Override SQL migrations directory |
| `PROOF_STORAGE_DIR` | No | `./storage/proofs` | Directory for uploaded proof images |

## Standard Formats

### Request & Response Headers
- `Content-Type: application/json` for JSON bodies (max `100kb`, or `8mb` for `POST /proofs`)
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
  - Passwords are hashed server-side with versioned `scrypt` (`scrypt$16384$8$1$<salt>$<hash>`) and verified using `crypto.timingSafeEqual`. Only SHA-256 hashes of opaque session tokens are stored in `sessions`.
  - Response: `{ "data": { "token": "...", "tokenType": "Bearer", "expiresAt": "...", "refreshToken": "...", "refreshExpiresAt": "...", "user": { "id", "email", "displayName", "soundsEnabled", "createdAt" } } }`
- `POST /api/v1/auth/login` (Public, `200`)
  - Body: `{ "email": "user@example.com", "password": "Password1" }`
  - Response: `{ "data": { "token": "...", "tokenType": "Bearer", "expiresAt": "...", "refreshToken": "...", "refreshExpiresAt": "...", "user": { ... } } }`
- `POST /api/v1/auth/refresh` (Public, `200`)
  - Body: `{ "refreshToken": "..." }`
  - Rotates both access and refresh tokens atomically; reusing a rotated token returns `401`.
- `POST /api/v1/auth/forgot-password` (Public, `202`)
  - Body: `{ "email": "user@example.com" }`
  - Always returns the same generic message to prevent account enumeration; never returns the reset token in the response body.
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
- `GET /api/v1/reminders` (`200`) — Optional query `?status=upcoming|completed|missed`
- `GET /api/v1/reminders/:id` (`200`)
- `POST /api/v1/reminders` (`201`) — `{ "title": "Drink water", "dueAt": "2026-12-31T10:00:00.000Z" }`
- `PATCH /api/v1/reminders/:id` (`200`) — `{ "title"?, "dueAt"?, "completed"? }`
- `DELETE /api/v1/reminders/:id` (`204`)

### Habits (Auth)
- `GET /api/v1/habits` (`200`)
- `POST /api/v1/habits` (`201`) — `{ "title": "Stretch for 5 minutes" }`
- `PATCH /api/v1/habits/:id` (`200`) — `{ "title"?, "isCompletedToday"? }`
- `DELETE /api/v1/habits/:id` (`204`)

### Quests (Public)
- `GET /api/v1/quests` (`200`) — `{ "data": [{ "id", "title", "description", "createdAt" }] }`

### Proofs (Auth)
- `GET /api/v1/proofs` (`200`) — `{ "data": [{ "id", "title", "mimeType", "sizeBytes", "imageUrl", "createdAt" }] }`
- `POST /api/v1/proofs` (`201`) — `{ "title": "Evening walk", "extension": "png", "contentBase64": "..." }` (max `5 MB` decoded)
- `GET /api/v1/proofs/:id/image` (`200`) — Raw binary image with `Content-Type`
- `DELETE /api/v1/proofs/:id` (`204`)

### Progress (Auth)
- `GET /api/v1/progress` (`200`)
  - Response: `{ "data": { "completedCount", "missedCount", "points", "streak", "proofCount", "weeklyCounts": [{ "date": "YYYY-MM-DD", "count": 0 }] } }`

### Rewards (Auth)
- `GET /api/v1/rewards` (`200`) — `{ "data": { "points", "items": [{ "id", "title", "description", "pointsRequired", "unlocked", "claimed", "claimedAt" }] } }`
- `POST /api/v1/rewards/:id/claim` (`201`) — Claims an unlocked badge (`404` unknown, `409` locked or already claimed)
