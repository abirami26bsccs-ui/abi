-- Migration 006: API sessions, profile avatar metadata, and reward claims.
-- Existing domain tables remain the source of truth for habits, reminders,
-- completions, and proof metadata. No user or progress rows are seeded.

CREATE TABLE sessions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL,
  token_hash TEXT NOT NULL UNIQUE
    CHECK (length(token_hash) = 64),
  expires_at TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX idx_sessions_user_id ON sessions(user_id);
CREATE INDEX idx_sessions_expires_at ON sessions(expires_at);

ALTER TABLE refresh_tokens
  ADD COLUMN session_id INTEGER REFERENCES sessions(id) ON DELETE CASCADE;

CREATE UNIQUE INDEX idx_refresh_tokens_session_id
  ON refresh_tokens(session_id)
  WHERE session_id IS NOT NULL;
CREATE INDEX idx_refresh_tokens_token_expiry
  ON refresh_tokens(token_hash, expires_at)
  WHERE revoked_at IS NULL;

ALTER TABLE settings
  ADD COLUMN avatar_mime_type TEXT
    CHECK (avatar_mime_type IS NULL OR avatar_mime_type IN ('image/jpeg', 'image/png', 'image/webp'));

CREATE TABLE reward_claims (
  user_id INTEGER NOT NULL,
  reward_id TEXT NOT NULL
    CHECK (length(trim(reward_id)) > 0),
  claimed_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (user_id, reward_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX idx_reward_claims_user_claimed
  ON reward_claims(user_id, claimed_at DESC);

ALTER TABLE activities
  ADD COLUMN activity_type TEXT NOT NULL DEFAULT 'habit'
    CHECK (activity_type IN ('habit', 'reminder'));

CREATE INDEX idx_activities_user_type
  ON activities(user_id, activity_type, is_archived);

CREATE UNIQUE INDEX idx_completions_activity_day
  ON completions(activity_id, substr(completed_at, 1, 10))
  WHERE reminder_event_id IS NULL;
