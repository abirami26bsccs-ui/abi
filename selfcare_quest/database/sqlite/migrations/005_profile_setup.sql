-- Migration 005: Profile avatar metadata and preferred wake/sleep hours.
-- Pure DDL only: no seeded rows.

ALTER TABLE settings
  ADD COLUMN avatar_storage_key TEXT;

ALTER TABLE settings
  ADD COLUMN wake_time TEXT NOT NULL DEFAULT '07:00'
    CHECK (wake_time GLOB '[0-2][0-9]:[0-5][0-9]');

ALTER TABLE settings
  ADD COLUMN sleep_time TEXT NOT NULL DEFAULT '22:30'
    CHECK (sleep_time GLOB '[0-2][0-9]:[0-5][0-9]');
