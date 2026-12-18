-- Push notification targets, one row per phone.
--
-- The FCM token is the primary key: it is what Google gives us and what we
-- send to. A phone handed to another athlete re-registers the same token
-- against the new name, which is why this upserts rather than inserts.

create table if not exists device_tokens (
  token        text primary key,
  academy_id   uuid not null references academies(id) on delete cascade,
  athlete_name text not null,
  platform     text not null default 'mobile',
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create index if not exists device_tokens_academy_idx
  on device_tokens (academy_id);

-- The reminder job looks up "who in this academy has not checked in today",
-- so it reads by academy and athlete together.
create index if not exists device_tokens_academy_athlete_idx
  on device_tokens (academy_id, athlete_name);

create or replace function touch_device_tokens_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

drop trigger if exists device_tokens_updated_at on device_tokens;
create trigger device_tokens_updated_at
  before update on device_tokens
  for each row execute function touch_device_tokens_updated_at();
