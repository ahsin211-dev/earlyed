-- 0004 — Organizations, team members, locations.

create table organizations (
  id                  uuid primary key default gen_random_uuid(),
  legal_name          text not null,
  trading_name        text,
  org_type            org_type not null default 'childcare_centre',
  abn                 text,                    -- ABN / registration number
  description         text,
  logo_url            text,
  contact_email       citext,
  contact_phone       text,
  website             text,
  billing_email       citext,
  verification_status verification_status not null default 'unverified',
  operating_hours     jsonb not null default '{}'::jsonb,
  created_by          uuid references profiles(id),
  deleted_at          timestamptz,
  version             integer not null default 1,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint org_legal_name_len check (char_length(legal_name) between 2 and 200)
);
create trigger trg_org_version
  before update on organizations
  for each row execute function app.bump_version();
create unique index idx_org_abn on organizations(abn) where abn is not null and deleted_at is null;
create index idx_org_type on organizations(org_type);
create index idx_org_verification on organizations(verification_status);

create table organization_members (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references organizations(id) on delete cascade,
  user_id     uuid not null references profiles(id) on delete cascade,
  role        org_role not null default 'recruiter',
  invited_by  uuid references profiles(id),
  accepted_at timestamptz,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (org_id, user_id)
);
create trigger trg_orgmem_updated_at
  before update on organization_members
  for each row execute function app.set_updated_at();
create index idx_orgmem_user on organization_members(user_id);
create index idx_orgmem_org on organization_members(org_id);

-- Guarantee every organization keeps at least one owner (enforced in Edge Function on
-- role change/removal; partial index aids the check).
create index idx_orgmem_owner on organization_members(org_id) where role = 'owner';

create table organization_locations (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references organizations(id) on delete cascade,
  label       text not null,
  address     text,
  city        text,
  state       text,
  postcode    text,
  country     text not null default 'AU',
  latitude    numeric(9,6),
  longitude   numeric(9,6),
  is_primary  boolean not null default false,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create trigger trg_orgloc_updated_at
  before update on organization_locations
  for each row execute function app.set_updated_at();
create index idx_orgloc_org on organization_locations(org_id);
create index idx_orgloc_geo on organization_locations(latitude, longitude);
