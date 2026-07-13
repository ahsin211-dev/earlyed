-- 0007 — Availability: recurring rules + date-specific exceptions.

create table availability_rules (
  id              uuid primary key default gen_random_uuid(),
  professional_id uuid not null references professional_profiles(user_id) on delete cascade,
  weekday         smallint not null check (weekday between 0 and 6), -- 0=Sunday
  start_time      time not null,
  end_time        time not null,
  effective_from  date,
  effective_to    date,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  constraint avail_time_order check (end_time > start_time)
);
create trigger trg_avail_updated_at
  before update on availability_rules
  for each row execute function app.set_updated_at();
create index idx_avail_professional on availability_rules(professional_id);

create table availability_exceptions (
  id              uuid primary key default gen_random_uuid(),
  professional_id uuid not null references professional_profiles(user_id) on delete cascade,
  starts_at       timestamptz not null,
  ends_at         timestamptz not null,
  date_range      tstzrange generated always as (tstzrange(starts_at, ends_at)) stored,
  available       boolean not null default false,  -- false = leave/unavailable
  reason          text,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  constraint avail_exc_time_order check (ends_at > starts_at)
);
create trigger trg_availexc_updated_at
  before update on availability_exceptions
  for each row execute function app.set_updated_at();
create index idx_availexc_professional on availability_exceptions(professional_id);
create index idx_availexc_range on availability_exceptions using gist (date_range);

-- Optional prefs stored on professional_profiles.public_fields; max weekly hours here.
alter table professional_profiles
  add column if not exists max_weekly_hours smallint
  check (max_weekly_hours is null or max_weekly_hours between 1 and 168);
