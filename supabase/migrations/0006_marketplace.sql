-- 0006 — Jobs, shifts, requirements, applications, invitations, bookings.

create table jobs (
  id             uuid primary key default gen_random_uuid(),
  org_id         uuid not null references organizations(id) on delete cascade,
  location_id    uuid references organization_locations(id) on delete set null,
  title          text not null,
  job_type       job_type not null,
  role_type      text,
  description    text,
  latitude       numeric(9,6),
  longitude      numeric(9,6),
  pay_rate_min   numeric(8,2) check (pay_rate_min is null or pay_rate_min >= 0),
  pay_rate_max   numeric(8,2) check (pay_rate_max is null or pay_rate_max >= 0),
  workers_needed integer not null default 1 check (workers_needed >= 1),
  application_deadline timestamptz,
  visibility     job_visibility not null default 'public',
  status         job_status not null default 'draft',
  published_at   timestamptz,
  created_by     uuid references profiles(id),
  version        integer not null default 1,
  deleted_at     timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint jobs_pay_order check (
    pay_rate_min is null or pay_rate_max is null or pay_rate_max >= pay_rate_min
  ),
  constraint jobs_title_len check (char_length(title) between 2 and 200)
);
create trigger trg_jobs_version
  before update on jobs
  for each row execute function app.bump_version();
create index idx_jobs_org on jobs(org_id);
create index idx_jobs_status on jobs(status) where deleted_at is null;
create index idx_jobs_type on jobs(job_type);
create index idx_jobs_published on jobs(published_at) where status = 'published';
create index idx_jobs_geo on jobs(latitude, longitude);

create table shifts (
  id            uuid primary key default gen_random_uuid(),
  job_id        uuid not null references jobs(id) on delete cascade,
  starts_at     timestamptz not null,
  ends_at       timestamptz not null,
  slots         integer not null default 1 check (slots >= 1),
  booked_count  integer not null default 0 check (booked_count >= 0),
  notes         text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint shifts_time_order check (ends_at > starts_at),
  constraint shifts_not_overbooked check (booked_count <= slots)
);
create trigger trg_shifts_updated_at
  before update on shifts
  for each row execute function app.set_updated_at();
create index idx_shifts_job on shifts(job_id);
create index idx_shifts_starts on shifts(starts_at);

create table job_requirements (
  id                 uuid primary key default gen_random_uuid(),
  job_id             uuid not null references jobs(id) on delete cascade,
  credential_type_id uuid references credential_types(id),
  skill              text,
  is_mandatory       boolean not null default true,
  created_at         timestamptz not null default now(),
  constraint job_req_target check (credential_type_id is not null or skill is not null)
);
create index idx_jobreq_job on job_requirements(job_id);

create table applications (
  id              uuid primary key default gen_random_uuid(),
  job_id          uuid not null references jobs(id) on delete cascade,
  shift_id        uuid references shifts(id) on delete cascade,
  professional_id uuid not null references profiles(id) on delete cascade,
  status          application_status not null default 'submitted',
  cover_note      text,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  -- Prevent duplicate applications to the same job by the same professional.
  unique (job_id, professional_id)
);
create trigger trg_app_updated_at
  before update on applications
  for each row execute function app.set_updated_at();
create index idx_app_job on applications(job_id);
create index idx_app_professional on applications(professional_id);
create index idx_app_status on applications(status);

create table invitations (
  id              uuid primary key default gen_random_uuid(),
  job_id          uuid not null references jobs(id) on delete cascade,
  professional_id uuid not null references profiles(id) on delete cascade,
  invited_by      uuid references profiles(id),
  status          invitation_status not null default 'sent',
  message         text,
  expires_at      timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  unique (job_id, professional_id)
);
create trigger trg_inv_updated_at
  before update on invitations
  for each row execute function app.set_updated_at();
create index idx_inv_professional on invitations(professional_id);
create index idx_inv_job on invitations(job_id);

create table bookings (
  id              uuid primary key default gen_random_uuid(),
  shift_id        uuid not null references shifts(id) on delete cascade,
  job_id          uuid not null references jobs(id) on delete cascade,
  org_id          uuid not null references organizations(id) on delete cascade,
  professional_id uuid not null references profiles(id) on delete cascade,
  application_id  uuid references applications(id) on delete set null,
  status          booking_status not null default 'confirmed',
  starts_at       timestamptz not null,
  ends_at         timestamptz not null,
  -- Generated range used by the overlap exclusion constraint.
  time_range      tstzrange generated always as (tstzrange(starts_at, ends_at)) stored,
  idempotency_key text,
  cancelled_reason text,
  cancelled_at    timestamptz,
  version         integer not null default 1,
  created_by      uuid references profiles(id),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  constraint bookings_time_order check (ends_at > starts_at),
  -- No duplicate booking of the same professional on the same shift.
  unique (shift_id, professional_id)
);
create trigger trg_bookings_version
  before update on bookings
  for each row execute function app.bump_version();

-- Idempotency: a replayed accept request returns the existing booking.
create unique index idx_bookings_idem
  on bookings(idempotency_key) where idempotency_key is not null;

-- Core concurrency guard: a professional cannot have two overlapping *active* bookings.
alter table bookings
  add constraint bookings_no_overlap
  exclude using gist (
    professional_id with =,
    time_range with &&
  ) where (status in ('confirmed', 'in_progress'));

create index idx_bookings_professional on bookings(professional_id);
create index idx_bookings_org on bookings(org_id);
create index idx_bookings_shift on bookings(shift_id);
create index idx_bookings_status on bookings(status);
