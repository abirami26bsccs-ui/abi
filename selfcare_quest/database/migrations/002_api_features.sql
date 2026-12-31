ALTER TABLE users
  ADD COLUMN IF NOT EXISTS display_name TEXT NOT NULL DEFAULT 'SelfCare Explorer',
  ADD COLUMN IF NOT EXISTS password_hash TEXT,
  ADD COLUMN IF NOT EXISTS sounds_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE IF NOT EXISTS sessions (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE,
  expires_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS sessions_user_id_idx ON sessions(user_id);
CREATE INDEX IF NOT EXISTS sessions_expires_at_idx ON sessions(expires_at);

ALTER TABLE habits
  ADD COLUMN IF NOT EXISTS completed_on DATE,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE reminders
  ADD COLUMN IF NOT EXISTS completed_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE IF NOT EXISTS proofs (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title TEXT NOT NULL CHECK (length(trim(title)) > 0),
  mime_type TEXT NOT NULL,
  file_name TEXT NOT NULL,
  size_bytes INTEGER NOT NULL CHECK (size_bytes > 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS proofs_user_id_created_at_idx
  ON proofs(user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS reward_claims (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reward_id TEXT NOT NULL,
  claimed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, reward_id)
);

CREATE INDEX IF NOT EXISTS reward_claims_user_id_idx ON reward_claims(user_id);

INSERT INTO quests (title, description)
SELECT seed.title, seed.description
FROM (
  VALUES
    ('Morning Hydration', 'Drink a full glass of water right after waking up.'),
    ('Mindful Breathing', 'Take five slow breaths before opening your messages.'),
    ('Gentle Movement', 'Stretch your shoulders and neck or take a short walk.'),
    ('Screen-Free Wind-Down', 'Step away from bright screens 30 minutes before sleep.')
) AS seed(title, description)
WHERE NOT EXISTS (
  SELECT 1 FROM quests WHERE quests.title = seed.title
);
