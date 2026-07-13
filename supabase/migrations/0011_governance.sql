-- 0011 — Governance: audit log, deletion requests, exports, reports, support cases.

-- Append-only audit trail. No UPDATE/DELETE policy is ever created (see 0022_rls).
create table audit_logs (
  id            bigint generated always as identity primary key,
  actor_id      uuid references profiles(id),      -- null for system/anon actions
  action        text not null,                      -- 'credential.approved', ...
  resource_type text not null,
  resource_id   text,
  before        jsonb,
  after         jsonb,
  metadata      jsonb not null default '{}'::jsonb,
  ip_address    inet,
  request_id    text,
  created_at    timestamptz not null default now()
);
create index idx_audit_actor on audit_logs(actor_id);
create index idx_audit_resource on audit_logs(resource_type, resource_id);
create index idx_audit_action on audit_logs(action);
create index idx_audit_created on audit_logs(created_at desc);

create table deletion_requests (
  id                 uuid primary key default gen_random_uuid(),
  user_id            uuid references profiles(id) on delete set null,
  org_id             uuid references organizations(id) on delete set null,
  requested_by       uuid references profiles(id),
  status             deletion_status not null default 'requested',
  reason             text,
  scheduled_purge_at timestamptz,
  legal_hold         boolean not null default false,
  completed_at       timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint deletion_target check (user_id is not null or org_id is not null)
);
create trigger trg_deletion_updated_at
  before update on deletion_requests
  for each row execute function app.set_updated_at();
create index idx_deletion_status on deletion_requests(status);

create table data_exports (
  id            uuid primary key default gen_random_uuid(),
  requester_id  uuid not null references profiles(id) on delete cascade,
  scope         export_scope not null,
  org_id        uuid references organizations(id) on delete set null,
  status        export_status not null default 'requested',
  storage_bucket text not null default 'exports',
  storage_path  text,
  expires_at    timestamptz,
  error         text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create trigger trg_export_updated_at
  before update on data_exports
  for each row execute function app.set_updated_at();
create index idx_export_requester on data_exports(requester_id);

-- Cached/aggregated report rows (populated by scheduled jobs / materialized views).
create table reports (
  id          uuid primary key default gen_random_uuid(),
  kind        text not null,
  scope       export_scope not null default 'platform',
  org_id      uuid references organizations(id) on delete cascade,
  period_start date,
  period_end   date,
  payload     jsonb not null default '{}'::jsonb,
  generated_at timestamptz not null default now()
);
create index idx_reports_kind on reports(kind, period_start);
create index idx_reports_org on reports(org_id);

create table support_cases (
  id          uuid primary key default gen_random_uuid(),
  opener_id   uuid not null references profiles(id) on delete cascade,
  assignee_id uuid references profiles(id) on delete set null,
  org_id      uuid references organizations(id) on delete set null,
  subject     text not null,
  status      support_status not null default 'open',
  priority    smallint not null default 3 check (priority between 1 and 5),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create trigger trg_support_updated_at
  before update on support_cases
  for each row execute function app.set_updated_at();
create index idx_support_opener on support_cases(opener_id);
create index idx_support_assignee on support_cases(assignee_id);
create index idx_support_status on support_cases(status);
