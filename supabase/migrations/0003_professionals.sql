-- 0003 — Professional profiles and references.

create table professional_profiles (
  user_id             uuid primary key references profiles(id) on delete cascade,
  headline            text,
  biography           text,
  location_label      text,
  latitude            numeric(9,6),
  longitude           numeric(9,6),
  travel_radius_km    integer not null default 25 check (travel_radius_km between 0 and 500),
  employment_prefs    text[] not null default '{}',   -- e.g. permanent, casual, temp
  skills              text[] not null default '{}',
  qualifications      text[] not null default '{}',
  years_experience    numeric(4,1) check (years_experience is null or years_experience >= 0),
  preferred_age_groups text[] not null default '{}',
  specializations     text[] not null default '{}',
  languages           text[] not null default '{}',
  hourly_rate_min     numeric(8,2) check (hourly_rate_min is null or hourly_rate_min >= 0),
  hourly_rate_max     numeric(8,2) check (hourly_rate_max is null or hourly_rate_max >= 0),
  work_eligibility    text,
  verification_status verification_status not null default 'unverified',
  visibility          profile_visibility not null default 'private',
  -- Column-level visibility toggles: which sections the professional exposes.
  public_fields       jsonb not null default '{}'::jsonb,
  profile_completeness smallint not null default 0 check (profile_completeness between 0 and 100),
  open_to_work        boolean not null default true,
  deleted_at          timestamptz,
  version             integer not null default 1,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint prof_rate_order check (
    hourly_rate_min is null or hourly_rate_max is null or hourly_rate_max >= hourly_rate_min
  )
);

create trigger trg_prof_version
  before update on professional_profiles
  for each row execute function app.bump_version();

create index idx_prof_visibility on professional_profiles(visibility) where deleted_at is null;
create index idx_prof_verification on professional_profiles(verification_status);
create index idx_prof_open on professional_profiles(open_to_work) where deleted_at is null;
create index idx_prof_geo on professional_profiles(latitude, longitude);
create index idx_prof_skills on professional_profiles using gin (skills);
create index idx_prof_langs on professional_profiles using gin (languages);
create index idx_prof_age_groups on professional_profiles using gin (preferred_age_groups);

create table professional_references (
  id              uuid primary key default gen_random_uuid(),
  professional_id uuid not null references professional_profiles(user_id) on delete cascade,
  referee_name    text not null,
  referee_contact text,
  relationship    text,
  status          verification_status not null default 'unverified',
  notes           text,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);
create trigger trg_ref_updated_at
  before update on professional_references
  for each row execute function app.set_updated_at();
create index idx_ref_professional on professional_references(professional_id);
