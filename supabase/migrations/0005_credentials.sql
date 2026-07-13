-- 0005 — Credentials, documents, verification reviews.

-- Extensible lookup of credential kinds (seeded in supabase/seed).
create table credential_types (
  id              uuid primary key default gen_random_uuid(),
  code            text not null unique,        -- 'wwcc', 'first_aid', 'identity', ...
  name            text not null,
  category        text not null default 'other',
  requires_expiry boolean not null default true,
  is_active       boolean not null default true,
  created_at      timestamptz not null default now()
);

create table credentials (
  id            uuid primary key default gen_random_uuid(),
  owner_id      uuid not null references profiles(id) on delete cascade,
  type_id       uuid not null references credential_types(id),
  reference_no  text,
  issued_on     date,
  expires_on    date,
  status        credential_status not null default 'draft',
  rejection_reason text,
  submitted_at  timestamptz,
  reviewed_at   timestamptz,
  reviewed_by   uuid references profiles(id),
  version       integer not null default 1,
  deleted_at    timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint cred_expiry_after_issue check (
    issued_on is null or expires_on is null or expires_on >= issued_on
  )
);
create trigger trg_cred_version
  before update on credentials
  for each row execute function app.bump_version();
create index idx_cred_owner on credentials(owner_id);
create index idx_cred_status on credentials(status);
create index idx_cred_type on credentials(type_id);
create index idx_cred_expiry on credentials(expires_on) where status = 'approved';
-- A professional holds at most one active credential per type.
create unique index idx_cred_owner_type_active
  on credentials(owner_id, type_id) where deleted_at is null;

create table credential_documents (
  id            uuid primary key default gen_random_uuid(),
  credential_id uuid not null references credentials(id) on delete cascade,
  storage_bucket text not null default 'credentials',
  storage_path  text not null,
  file_name     text not null,
  mime_type     text not null,
  size_bytes    bigint not null check (size_bytes > 0 and size_bytes <= 15728640), -- 15 MB
  checksum_sha256 text,
  scan_status   document_scan_status not null default 'pending',
  version       integer not null default 1,
  uploaded_by   uuid not null references profiles(id),
  deleted_at    timestamptz,
  created_at    timestamptz not null default now(),
  constraint cred_doc_mime_allow check (
    mime_type in ('application/pdf','image/png','image/jpeg','image/webp')
  ),
  unique (storage_bucket, storage_path)
);
create index idx_creddoc_credential on credential_documents(credential_id);
create index idx_creddoc_scan on credential_documents(scan_status);

create table verification_reviews (
  id            uuid primary key default gen_random_uuid(),
  credential_id uuid not null references credentials(id) on delete cascade,
  reviewer_id   uuid not null references profiles(id),
  decision      review_decision not null,
  reason        text,
  created_at    timestamptz not null default now()
);
create index idx_review_credential on verification_reviews(credential_id);
create index idx_review_reviewer on verification_reviews(reviewer_id);
