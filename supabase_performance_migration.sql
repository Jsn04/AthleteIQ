-- Results a coach writes down about an athlete, and changing an athlete's
-- name. Safe to run more than once, and changes no existing row.
create table if not exists performance_logs (
  id uuid primary key default gen_random_uuid(),
  academy_id uuid not null references academies(id) on delete cascade,
  athlete_name text not null,
  metric text not null,
  value numeric not null,
  unit text not null default '',
  lower_is_better boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists performance_logs_athlete_idx
  on performance_logs (academy_id, athlete_name, created_at);
-- Same as every other table here: the server does the filtering by academy.
alter table performance_logs disable row level security;

-- Everything about an athlete is filed under their name, so a new name has to
-- reach every table at once or not at all.
create or replace function rename_athlete(p_athlete uuid, p_academy uuid, p_name text)
returns text language plpgsql as $$
declare
  old text;
  t text;
begin
  select name into old from athletes
    where id = p_athlete and academy_id = p_academy and is_deleted = false for update;
  if old is null then raise exception 'athlete not found'; end if;
  if old = p_name then return old; end if;
  delete from sent_coach_alerts
    where academy_id = p_academy and athlete_name = lower(trim(p_name)) and lower(trim(p_name)) <> lower(trim(old));
  update sent_coach_alerts set athlete_name = lower(trim(p_name))
    where academy_id = p_academy and athlete_name = lower(trim(old));
  -- Worked out again under the new name.
  foreach t in array array['ai_insights_cache', 'ai_injury_cache'] loop
    execute format('delete from %I where academy_id::text = $1 and athlete_name in ($2, $3)', t)
      using p_academy::text, old, p_name;
  end loop;
  foreach t in array array['checkins', 'training_logs', 'performance_logs', 'injury_logs',
                           'attendance_logs', 'vitals', 'messages', 'weekly_reports', 'device_tokens'] loop
    execute format('update %I set athlete_name = $1 where academy_id::text = $2 and trim(athlete_name) = trim($3)', t)
      using p_name, p_academy::text, old;
  end loop;
  update weekly_reports set report_data = jsonb_set(report_data::jsonb, '{athlete_name}', to_jsonb(p_name))
    where academy_id::text = p_academy::text and athlete_name = p_name;
  update athletes set name = p_name where id = p_athlete;
  return old;
end;
$$;
notify pgrst, 'reload schema';
