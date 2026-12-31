-- Migration 003: Append-only XP ledger, achievement definitions, and user achievement unlocks.
-- Pure DDL only: no fabricated XP, completions, or achievement unlocks.

CREATE TABLE xp_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL,
  completion_id INTEGER,
  delta_xp INTEGER NOT NULL
    CHECK (delta_xp <> 0),
  reason TEXT NOT NULL
    CHECK (length(trim(reason)) > 0 AND length(reason) <= 120),
  idempotency_key TEXT NOT NULL UNIQUE
    CHECK (length(trim(idempotency_key)) > 0),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (completion_id)
    REFERENCES completions(id) ON DELETE SET NULL
);

CREATE INDEX idx_xp_ledger_user_created ON xp_ledger(user_id, created_at DESC);
CREATE INDEX idx_xp_ledger_completion_id ON xp_ledger(completion_id);

CREATE TABLE achievements (
  id TEXT PRIMARY KEY
    CHECK (length(trim(id)) > 0),
  code TEXT NOT NULL UNIQUE
    CHECK (length(trim(code)) > 0),
  title TEXT NOT NULL
    CHECK (length(trim(title)) > 0 AND length(title) <= 100),
  description TEXT NOT NULL DEFAULT '',
  xp_threshold INTEGER NOT NULL
    CHECK (xp_threshold >= 0),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE TABLE user_achievements (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL,
  achievement_id TEXT NOT NULL,
  unlocked_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  claimed_at TEXT,
  UNIQUE (user_id, achievement_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (achievement_id) REFERENCES achievements(id) ON DELETE CASCADE
);

CREATE INDEX idx_user_achievements_user_id ON user_achievements(user_id);
CREATE INDEX idx_user_achievements_achievement_id
  ON user_achievements(achievement_id);
