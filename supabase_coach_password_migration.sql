-- Lets each academy choose its own coach password. Safe to run more than
-- once, and changes nothing for an academy that hasn't chosen one: the first
-- password keeps working for them.
--
-- Holds one hash for the head coach ("head") and one for each coach who looks
-- after a single sport ("skating"). The passwords themselves are never kept.
alter table academies add column if not exists coach_passwords jsonb not null default '{}'::jsonb;

-- What the coach is called. An earlier file adds this too; it was never run.
alter table academies add column if not exists coach_name text;

-- If a head coach forgets theirs, this puts the academy back to the first
-- password. Run it for that one academy only:
--   update academies set coach_passwords = coach_passwords - 'head' where name = 'Academy name here';
