-- 0002 — Core identity: profiles, platform roles, consent tracking.

-- One profile row per Supabase auth user. profiles.id == auth.users.id.
create table profiles (
  id            uuid primary key references auth.users(id) on delete cascade,
  email         citext not null unique,
  full_name     text,
  avatar_url    text,
  phone         text,
  status        account_status not null default 'active',
  timezone      text not null default 'UTC',
  locale        text not null default 'en-AU',
  suspended_reason text,
  suspended_at  timestamptz,
  last_seen_at  timestamptz,
  deleted_at    timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint profiles_full_name_len check (full_name is null or char_length(full_name) <= 200)
);

create trigger trg_profiles_updated_at
  before update on profiles
  for each row execute function app.set_updated_at();

-- Platform-scoped roles. A user may hold several. Managed by admins / Edge Functions only.
create table user_roles (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references profiles(id) on delete cascade,
  role        app_role not null,
  granted_by  uuid references profiles(id),
  created_at  timestamptz not null default now(),
  unique (user_id, role)
);
create index idx_user_roles_user on user_roles(user_id);
create index idx_user_roles_role on user_roles(role);

-- Terms / privacy consent history (append-only in practice).
create table consent_records (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references profiles(id) on delete cascade,
  document     text not null,                 -- 'terms_of_service' | 'privacy_policy' | ...
  version      text not null,
  accepted_at  timestamptz not null default now(),
  ip_address   inet,
  user_agent   text,
  unique (user_id, document, version)
);
create index idx_consent_user on consent_records(user_id);
