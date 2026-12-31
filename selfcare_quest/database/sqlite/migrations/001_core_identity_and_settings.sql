-- Migration 001: Core identity, refresh tokens/sessions, and user settings.
-- Pure DDL only: no sample users or seeded rows.

CREATE TABLE users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  email TEXT NOT NULL COLLATE NOCASE UNIQUE
    CHECK (length(trim(email)) > 3 AND instr(email, '@') > 1),
  display_name TEXT NOT NULL
    CHECK (length(trim(display_name)) > 0 AND length(display_name) <= 80),
  password_hash TEXT NOT NULL
    CHECK (length(password_hash) > 0),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE TABLE refresh_tokens (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL,
  token_hash TEXT NOT NULL UNIQUE
    CHECK (length(token_hash) >= 32),
  device_label TEXT,
  expires_at TEXT NOT NULL,
  revoked_at TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX idx_refresh_tokens_user_id ON refresh_tokens(user_id);
CREATE INDEX idx_refresh_tokens_expires_at ON refresh_tokens(expires_at);
CREATE INDEX idx_refresh_tokens_active
  ON refresh_tokens(user_id, expires_at)
  WHERE revoked_at IS NULL;

CREATE TABLE settings (
  user_id INTEGER PRIMARY KEY,
  sounds_enabled INTEGER NOT NULL DEFAULT 1
    CHECK (sounds_enabled IN (0, 1)),
  notifications_enabled INTEGER NOT NULL DEFAULT 1
    CHECK (notifications_enabled IN (0, 1)),
  alarm_channel_enabled INTEGER NOT NULL DEFAULT 0
    CHECK (alarm_channel_enabled IN (0, 1)),
  quiet_hours_start TEXT
    CHECK (quiet_hours_start IS NULL OR quiet_hours_start GLOB '[0-2][0-9]:[0-5][0-9]'),
  quiet_hours_end TEXT
    CHECK (quiet_hours_end IS NULL OR quiet_hours_end GLOB '[0-2][0-9]:[0-5][0-9]'),
  timezone TEXT NOT NULL DEFAULT 'UTC'
    CHECK (length(trim(timezone)) > 0),
  theme_mode TEXT NOT NULL DEFAULT 'system'
    CHECK (theme_mode IN ('system', 'light', 'dark')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);
