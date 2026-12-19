-- What the coach is called, so the app can greet them by name instead of
-- "coach". Nullable: every existing academy keeps working without it, and
-- the app falls back when it is blank.
alter table academies add column if not exists coach_name text;
