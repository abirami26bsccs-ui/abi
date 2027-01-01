-- Migration 007: Persist completion method, skipped reminder instances, and proof review state.
-- Existing completion records remain user data and are not backfilled as verified proofs.

ALTER TABLE completions
  ADD COLUMN completion_method TEXT NOT NULL DEFAULT 'tap'
    CHECK (completion_method IN ('tap', 'timer', 'check_in', 'proof'));

ALTER TABLE reminder_events
  ADD COLUMN skipped_at TEXT;

ALTER TABLE proof_metadata
  ADD COLUMN verification_status TEXT NOT NULL DEFAULT 'uploaded'
    CHECK (verification_status IN ('uploaded', 'accepted', 'rejected'));
