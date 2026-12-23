-- Run this in Supabase SQL Editor before athletes make their own profiles.

-- 1. What an athlete can say about themselves. Everything is optional, so the
--    athletes a coach has already added stay as they are. `age` is still
--    filled in from the date of birth, because the website reads it.
ALTER TABLE athletes
  ADD COLUMN IF NOT EXISTS date_of_birth   date,
  ADD COLUMN IF NOT EXISTS gender          text,
  ADD COLUMN IF NOT EXISTS phone           text,
  ADD COLUMN IF NOT EXISTS position        text,
  ADD COLUMN IF NOT EXISTS level           text,
  ADD COLUMN IF NOT EXISTS height_cm       numeric,
  ADD COLUMN IF NOT EXISTS weight_kg       numeric,
  ADD COLUMN IF NOT EXISTS goal            text,
  ADD COLUMN IF NOT EXISTS medical_notes   text,
  ADD COLUMN IF NOT EXISTS parent_name     text,
  ADD COLUMN IF NOT EXISTS parent_phone    text,
  ADD COLUMN IF NOT EXISTS parent_email    text,
  ADD COLUMN IF NOT EXISTS emergency_name  text,
  ADD COLUMN IF NOT EXISTS emergency_phone text,
  -- bcrypt. NULL means the default password still applies.
  ADD COLUMN IF NOT EXISTS password_hash   text,
  ADD COLUMN IF NOT EXISTS photo_at        timestamptz;

-- 2. Photos sit in a table of their own, so that listing a squad does not
--    fetch every picture in it.
CREATE TABLE IF NOT EXISTS athlete_photos (
  athlete_id text PRIMARY KEY,
  academy_id text NOT NULL,
  image      text NOT NULL,          -- a small JPEG or PNG in base64
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Tenant isolation is enforced in the backend, the same as for messages.
ALTER TABLE athlete_photos DISABLE ROW LEVEL SECURITY;

-- 3. The API keeps its own copy of the table layout. Refresh it now.
NOTIFY pgrst, 'reload schema';
