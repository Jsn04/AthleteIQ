-- Run after supabase_device_tokens_migration.sql. Safe to run more than once.
alter table device_tokens add column if not exists role text not null default 'athlete';
alter table device_tokens add column if not exists coach_sport text not null default '';

create table if not exists sent_coach_alerts (
  academy_id uuid not null references academies(id) on delete cascade,
  athlete_name text not null,
  alert_day date not null,
  reason text not null,
  created_at timestamptz not null default now(),
  primary key (academy_id, athlete_name, alert_day, reason)
);
