-- Migration 002: Activities, schedules, reminder events, completions, and proof metadata.
-- Composite foreign keys (id, user_id) enforce tenant/user ownership integrity.
-- Pure DDL only: no dummy activities or fabricated progress.

CREATE TABLE activities (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL,
  title TEXT NOT NULL
    CHECK (length(trim(title)) > 0 AND length(title) <= 140),
  description TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT 'general'
    CHECK (length(trim(category)) > 0 AND length(category) <= 40),
  xp_reward INTEGER NOT NULL DEFAULT 10
    CHECK (xp_reward > 0 AND xp_reward <= 1000),
  is_archived INTEGER NOT NULL DEFAULT 0
    CHECK (is_archived IN (0, 1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  UNIQUE (id, user_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX idx_activities_user_archived ON activities(user_id, is_archived);
CREATE INDEX idx_activities_user_category ON activities(user_id, category);

CREATE TABLE schedules (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  activity_id INTEGER NOT NULL,
  user_id INTEGER NOT NULL,
  scheduled_for TEXT NOT NULL,
  recurrence_rule TEXT NOT NULL DEFAULT 'once'
    CHECK (recurrence_rule IN ('once', 'daily', 'weekdays', 'weekly')),
  timezone TEXT NOT NULL DEFAULT 'UTC'
    CHECK (length(trim(timezone)) > 0),
  is_enabled INTEGER NOT NULL DEFAULT 1
    CHECK (is_enabled IN (0, 1)),
  next_fire_at TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  UNIQUE (id, activity_id, user_id),
  FOREIGN KEY (activity_id, user_id)
    REFERENCES activities(id, user_id) ON DELETE CASCADE
);

CREATE INDEX idx_schedules_user_enabled_next
  ON schedules(user_id, is_enabled, next_fire_at);
CREATE INDEX idx_schedules_activity_id ON schedules(activity_id);

CREATE TABLE reminder_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  schedule_id INTEGER NOT NULL,
  activity_id INTEGER NOT NULL,
  user_id INTEGER NOT NULL,
  scheduled_at TEXT NOT NULL,
  fired_at TEXT,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'fired', 'snoozed', 'completed', 'missed', 'cancelled')),
  snoozed_until TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  UNIQUE (schedule_id, scheduled_at),
  UNIQUE (id, activity_id, user_id),
  FOREIGN KEY (schedule_id, activity_id, user_id)
    REFERENCES schedules(id, activity_id, user_id) ON DELETE CASCADE
);

CREATE INDEX idx_reminder_events_user_status_scheduled
  ON reminder_events(user_id, status, scheduled_at);
CREATE INDEX idx_reminder_events_activity_id ON reminder_events(activity_id);

CREATE TABLE completions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL,
  activity_id INTEGER NOT NULL,
  reminder_event_id INTEGER UNIQUE,
  completed_at TEXT NOT NULL,
  note TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  UNIQUE (id, user_id),
  FOREIGN KEY (activity_id, user_id)
    REFERENCES activities(id, user_id) ON DELETE CASCADE,
  FOREIGN KEY (reminder_event_id)
    REFERENCES reminder_events(id) ON DELETE SET NULL
);

CREATE INDEX idx_completions_user_completed_at
  ON completions(user_id, completed_at DESC);
CREATE INDEX idx_completions_activity_id ON completions(activity_id);

CREATE TABLE proof_metadata (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL,
  completion_id INTEGER,
  activity_id INTEGER,
  title TEXT NOT NULL
    CHECK (length(trim(title)) > 0 AND length(title) <= 140),
  storage_key TEXT NOT NULL UNIQUE
    CHECK (length(trim(storage_key)) > 0),
  mime_type TEXT NOT NULL
    CHECK (mime_type IN ('image/jpeg', 'image/png', 'image/webp')),
  size_bytes INTEGER NOT NULL
    CHECK (size_bytes > 0 AND size_bytes <= 5242880),
  sha256_checksum TEXT
    CHECK (sha256_checksum IS NULL OR length(sha256_checksum) = 64),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (completion_id)
    REFERENCES completions(id) ON DELETE SET NULL,
  FOREIGN KEY (activity_id)
    REFERENCES activities(id) ON DELETE SET NULL
);

CREATE INDEX idx_proof_metadata_user_created
  ON proof_metadata(user_id, created_at DESC);
CREATE INDEX idx_proof_metadata_completion_id ON proof_metadata(completion_id);
CREATE INDEX idx_proof_metadata_activity_id ON proof_metadata(activity_id);
