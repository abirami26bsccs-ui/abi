-- Migration 008: Append-only completion lifecycle history.
-- Existing current-state completion rows are not fabricated into event history.

CREATE TABLE completion_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL,
  activity_id INTEGER NOT NULL,
  reminder_event_id INTEGER,
  completion_id INTEGER,
  event_type TEXT NOT NULL
    CHECK (event_type IN ('completed', 'reopened', 'skipped', 'unskipped')),
  completion_method TEXT
    CHECK (completion_method IS NULL OR
      completion_method IN ('tap', 'timer', 'check_in', 'proof')),
  occurred_at TEXT NOT NULL,
  scheduled_at TEXT,
  idempotency_key TEXT NOT NULL UNIQUE
    CHECK (length(trim(idempotency_key)) > 0),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (activity_id, user_id)
    REFERENCES activities(id, user_id) ON DELETE CASCADE,
  FOREIGN KEY (reminder_event_id, activity_id, user_id)
    REFERENCES reminder_events(id, activity_id, user_id) ON DELETE CASCADE,
  FOREIGN KEY (completion_id)
    REFERENCES completions(id) ON DELETE SET NULL
);

CREATE INDEX idx_completion_events_user_occurred
  ON completion_events(user_id, occurred_at DESC);
CREATE INDEX idx_completion_events_reminder_occurred
  ON completion_events(reminder_event_id, occurred_at DESC);
