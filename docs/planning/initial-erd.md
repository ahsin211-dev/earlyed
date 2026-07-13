# Initial database ERD and table definitions

## 1. Modeling principles

- Use UUID primary keys on all application tables.
- Mirror Supabase Auth users through `profiles.user_id`.
- Prefer normalized relational tables for permissions, bookings, and workflow
  state.
- Use enums or constrained text columns for finite status fields.
- Use `created_at`, `updated_at`, and actor fields consistently.
- Use soft delete only where operational recovery or legal retention justifies
  it.
- Store timestamps in UTC using `timestamptz`.

## 2. Initial ERD

```mermaid
erDiagram
    auth_users ||--|| profiles : has
    profiles ||--o{ user_roles : assigned
    profiles ||--|| professional_profiles : extends

    organizations ||--o{ organization_members : has
    profiles ||--o{ organization_members : joins
    organizations ||--o{ organization_locations : has

    professional_profiles ||--o{ credentials : owns
    credential_types ||--o{ credentials : classifies
    credentials ||--o{ credential_documents : versions
    credentials ||--o{ verification_reviews : reviewed_by
    profiles ||--o{ verification_reviews : performs

    organizations ||--o{ jobs : posts
    organization_locations ||--o{ jobs : located_at
    jobs ||--o{ job_requirements : requires
    jobs ||--o{ shifts : expands_to
    jobs ||--o{ applications : receives
    profiles ||--o{ applications : submits
    jobs ||--o{ invitations : sends
    profiles ||--o{ invitations : receives

    shifts ||--o{ bookings : fills
    organizations ||--o{ bookings : owns
    profiles ||--o{ bookings : fulfills
    applications o|--o{ bookings : may_convert_to
    invitations o|--o{ bookings : may_convert_to

    profiles ||--o{ availability_rules : sets
    profiles ||--o{ availability_exceptions : sets

    conversations ||--o{ conversation_members : has
    profiles ||--o{ conversation_members : participates
    conversations ||--o{ messages : contains
    profiles ||--o{ messages : sends
    messages ||--o{ message_attachments : attaches

    profiles ||--o{ notifications : receives
    profiles ||--o{ notification_preferences : configures

    organizations ||--o{ subscriptions : owns
    subscriptions ||--o{ stripe_events : synchronized_by

    profiles ||--o{ audit_logs : acts
    profiles ||--o{ deletion_requests : requests
    organizations ||--o{ deletion_requests : requests_for
    profiles ||--o{ data_exports : requests
    organizations ||--o{ data_exports : requests_for
    organizations ||--o{ reports : scopes
    profiles ||--o{ support_cases : opens
    organizations ||--o{ support_cases : relates_to
```

## 3. Table definitions

### Identity and access

#### `profiles`

Primary profile record for each authenticated user.

Key columns:

- `id uuid primary key`
- `user_id uuid unique not null` references `auth.users(id)`
- `account_type text not null` check in (`professional`, `organization_user`, `admin`, `hybrid`)
- `first_name text not null`
- `last_name text not null`
- `phone_e164 text`
- `avatar_path text`
- `status text not null` check in (`pending_verification`, `active`, `suspended`, `deactivated`, `deleted`)
- `email_verified_at timestamptz`
- `terms_accepted_at timestamptz`
- `privacy_accepted_at timestamptz`
- `last_login_at timestamptz`
- `deleted_at timestamptz`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Constraints and indexes:

- unique on `user_id`
- index on `status`
- index on `deleted_at`

#### `user_roles`

Platform-level roles for internal administration and reviewers.

Key columns:

- `id uuid primary key`
- `profile_id uuid not null`
- `role_code text not null`
- `scope jsonb not null default '{}'::jsonb`
- `granted_by_profile_id uuid`
- `granted_at timestamptz not null default now()`
- `revoked_at timestamptz`

Constraints and indexes:

- unique active role per `profile_id, role_code`
- partial index on active roles where `revoked_at is null`

#### `professional_profiles`

Professional marketplace attributes separated from account identity.

Key columns:

- `id uuid primary key`
- `profile_id uuid unique not null`
- `headline text`
- `biography text`
- `location_point geography(point, 4326)` or numeric lat/lng pair
- `travel_radius_km integer`
- `years_experience integer`
- `employment_preferences text[]`
- `skills text[]`
- `preferred_age_groups text[]`
- `specializations text[]`
- `languages text[]`
- `hourly_rate_min numeric(10,2)`
- `hourly_rate_max numeric(10,2)`
- `work_eligibility_status text`
- `verification_status text not null`
- `profile_completeness_percent integer not null default 0`
- `public_visibility jsonb not null default '{}'::jsonb`
- `search_visibility boolean not null default false`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Indexes:

- index on `verification_status`
- geospatial index on location
- GIN indexes for array search fields where justified

### Organizations

#### `organizations`

- `id uuid primary key`
- `legal_name text not null`
- `trading_name text`
- `organization_type text not null`
- `abn_or_registration_number text`
- `description text`
- `logo_path text`
- `contact_email text`
- `contact_phone_e164 text`
- `billing_email text`
- `verification_status text not null`
- `subscription_status text not null`
- `operating_hours jsonb`
- `created_by_profile_id uuid`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Constraints and indexes:

- unique where business rules require unique ABN or registration numbers
- index on `organization_type`
- index on `verification_status`
- index on `subscription_status`

#### `organization_members`

- `id uuid primary key`
- `organization_id uuid not null`
- `profile_id uuid not null`
- `member_role text not null` check in (`owner`, `manager`, `recruiter_scheduler`)
- `permission_overrides jsonb not null default '{}'::jsonb`
- `status text not null` check in (`invited`, `active`, `suspended`, `removed`)
- `invited_by_profile_id uuid`
- `joined_at timestamptz`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Constraints and indexes:

- unique on `organization_id, profile_id`
- index on `organization_id, status`

#### `organization_locations`

- `id uuid primary key`
- `organization_id uuid not null`
- `name text`
- `address_line_1 text not null`
- `address_line_2 text`
- `suburb text`
- `state_region text`
- `postal_code text`
- `country_code text not null`
- `location_point geography(point, 4326)`
- `time_zone text not null`
- `is_primary boolean not null default false`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Indexes:

- geospatial index on location
- index on `organization_id`

### Credentials and verification

#### `credential_types`

- `id uuid primary key`
- `code text unique not null`
- `name text not null`
- `category text not null`
- `region_code text`
- `requires_expiry boolean not null default false`
- `is_mandatory_for_roles jsonb not null default '[]'::jsonb`
- `created_at timestamptz not null default now()`

#### `credentials`

- `id uuid primary key`
- `professional_profile_id uuid not null`
- `credential_type_id uuid not null`
- `reference_number text`
- `issuing_authority text`
- `issued_at date`
- `expires_at date`
- `status text not null` check in (`draft`, `submitted`, `under_review`, `approved`, `rejected`, `expired`, `renewal_required`)
- `current_document_id uuid`
- `approval_notes text`
- `rejection_reason text`
- `last_reviewed_at timestamptz`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Constraints and indexes:

- unique on `professional_profile_id, credential_type_id, reference_number` when reference number exists
- index on `status`
- index on `expires_at`

#### `credential_documents`

- `id uuid primary key`
- `credential_id uuid not null`
- `version_no integer not null`
- `storage_provider text not null`
- `bucket_name text not null`
- `storage_path text not null`
- `file_name text not null`
- `mime_type text not null`
- `file_size_bytes bigint not null`
- `sha256_checksum text`
- `upload_status text not null` check in (`pending_upload`, `uploaded`, `scan_pending`, `clean`, `flagged`, `deleted`)
- `uploaded_by_profile_id uuid`
- `uploaded_at timestamptz`
- `deleted_at timestamptz`
- `created_at timestamptz not null default now()`

Constraints and indexes:

- unique on `credential_id, version_no`
- unique on `storage_provider, bucket_name, storage_path`

#### `verification_reviews`

- `id uuid primary key`
- `credential_id uuid not null`
- `reviewer_profile_id uuid not null`
- `review_status text not null` check in (`queued`, `in_review`, `approved`, `rejected`, `needs_more_information`)
- `decision_reason text`
- `metadata jsonb not null default '{}'::jsonb`
- `review_started_at timestamptz`
- `review_completed_at timestamptz`
- `created_at timestamptz not null default now()`

Indexes:

- index on `review_status`
- index on `reviewer_profile_id`

### Jobs, shifts, applications, invitations, bookings

#### `jobs`

- `id uuid primary key`
- `organization_id uuid not null`
- `organization_location_id uuid`
- `created_by_profile_id uuid not null`
- `title text not null`
- `role_type text not null`
- `description text not null`
- `visibility text not null`
- `employment_type text not null`
- `pay_rate_min numeric(10,2)`
- `pay_rate_max numeric(10,2)`
- `worker_count_required integer not null default 1`
- `application_deadline_at timestamptz`
- `status text not null` check in (`draft`, `published`, `paused`, `filled`, `completed`, `cancelled`, `archived`)
- `starts_at timestamptz`
- `ends_at timestamptz`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Indexes:

- index on `organization_id, status`
- index on `application_deadline_at`
- geospatial support through related location

#### `shifts`

- `id uuid primary key`
- `job_id uuid not null`
- `organization_id uuid not null`
- `organization_location_id uuid`
- `starts_at timestamptz not null`
- `ends_at timestamptz not null`
- `worker_count_required integer not null default 1`
- `filled_count integer not null default 0`
- `status text not null` check in (`draft`, `published`, `paused`, `filled`, `completed`, `cancelled`)
- `notes text`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Constraints and indexes:

- check `ends_at > starts_at`
- index on `organization_id, starts_at`
- index on `job_id`

#### `job_requirements`

- `id uuid primary key`
- `job_id uuid not null`
- `requirement_type text not null`
- `credential_type_id uuid`
- `skill_code text`
- `minimum_years_experience integer`
- `is_mandatory boolean not null default true`
- `created_at timestamptz not null default now()`

Constraints:

- one of `credential_type_id`, `skill_code`, or experience fields must define the rule

#### `applications`

- `id uuid primary key`
- `job_id uuid not null`
- `professional_profile_id uuid not null`
- `status text not null` check in (`submitted`, `withdrawn`, `shortlisted`, `rejected`, `accepted`, `converted_to_booking`)
- `applied_at timestamptz not null default now()`
- `decision_at timestamptz`
- `notes text`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Constraints and indexes:

- unique on `job_id, professional_profile_id`
- index on `status`

#### `invitations`

- `id uuid primary key`
- `job_id uuid`
- `shift_id uuid`
- `organization_id uuid not null`
- `professional_profile_id uuid not null`
- `invited_by_profile_id uuid not null`
- `status text not null` check in (`sent`, `viewed`, `accepted`, `declined`, `expired`, `cancelled`)
- `message text`
- `expires_at timestamptz`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Constraints:

- at least one of `job_id` or `shift_id` must be present

#### `bookings`

- `id uuid primary key`
- `shift_id uuid not null`
- `job_id uuid`
- `organization_id uuid not null`
- `professional_profile_id uuid not null`
- `application_id uuid`
- `invitation_id uuid`
- `status text not null` check in (`pending_confirmation`, `confirmed`, `cancelled`, `completed`, `no_show`, `disputed`)
- `booking_source text not null`
- `starts_at timestamptz not null`
- `ends_at timestamptz not null`
- `time_span tstzrange not null`
- `idempotency_key text`
- `cancelled_by_profile_id uuid`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Constraints and indexes:

- check `ends_at > starts_at`
- unique on `idempotency_key`
- index on `organization_id, starts_at`
- index on `professional_profile_id, starts_at`
- GiST exclusion constraint for overlapping confirmed bookings by professional

### Availability and scheduling

#### `availability_rules`

- `id uuid primary key`
- `professional_profile_id uuid not null`
- `day_of_week smallint not null`
- `start_local_time time not null`
- `end_local_time time not null`
- `time_zone text not null`
- `is_available boolean not null default true`
- `effective_from date`
- `effective_to date`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

#### `availability_exceptions`

- `id uuid primary key`
- `professional_profile_id uuid not null`
- `exception_type text not null` check in (`available_override`, `unavailable`, `leave`)
- `starts_at timestamptz not null`
- `ends_at timestamptz not null`
- `reason text`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Indexes:

- index on `professional_profile_id, starts_at`

### Messaging and notifications

#### `conversations`

- `id uuid primary key`
- `conversation_type text not null` check in (`direct`, `support`, `admin_case`)
- `subject text`
- `created_by_profile_id uuid not null`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

#### `conversation_members`

- `id uuid primary key`
- `conversation_id uuid not null`
- `profile_id uuid not null`
- `member_role text not null` check in (`participant`, `support_agent`, `observer`)
- `joined_at timestamptz not null default now()`
- `last_read_message_id uuid`
- `last_read_at timestamptz`

Constraints:

- unique on `conversation_id, profile_id`

#### `messages`

- `id uuid primary key`
- `conversation_id uuid not null`
- `sender_profile_id uuid not null`
- `body text not null`
- `message_type text not null` check in (`text`, `system`, `attachment`)
- `moderation_status text not null default 'clear'`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

Indexes:

- index on `conversation_id, created_at`

#### `message_attachments`

- `id uuid primary key`
- `message_id uuid not null`
- `storage_provider text not null`
- `bucket_name text not null`
- `storage_path text not null`
- `file_name text not null`
- `mime_type text not null`
- `file_size_bytes bigint not null`
- `upload_status text not null`
- `created_at timestamptz not null default now()`

#### `notifications`

- `id uuid primary key`
- `profile_id uuid not null`
- `notification_type text not null`
- `title text not null`
- `body text not null`
- `action_url text`
- `resource_type text`
- `resource_id uuid`
- `status text not null` check in (`queued`, `delivered`, `read`, `failed`)
- `delivered_in_app_at timestamptz`
- `delivered_email_at timestamptz`
- `delivered_sms_at timestamptz`
- `read_at timestamptz`
- `created_at timestamptz not null default now()`

Indexes:

- index on `profile_id, status, created_at`

#### `notification_preferences`

- `id uuid primary key`
- `profile_id uuid unique not null`
- `email_enabled boolean not null default true`
- `sms_enabled boolean not null default false`
- `in_app_enabled boolean not null default true`
- `preferences jsonb not null default '{}'::jsonb`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

### Billing, audit, retention, and support

#### `subscriptions`

- `id uuid primary key`
- `organization_id uuid unique not null`
- `stripe_customer_id text unique`
- `stripe_subscription_id text unique`
- `plan_code text not null`
- `billing_interval text not null`
- `status text not null`
- `trial_ends_at timestamptz`
- `current_period_start_at timestamptz`
- `current_period_end_at timestamptz`
- `cancel_at_period_end boolean not null default false`
- `last_synced_at timestamptz`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

#### `stripe_events`

- `id uuid primary key`
- `subscription_id uuid`
- `stripe_event_id text unique not null`
- `event_type text not null`
- `payload jsonb not null`
- `signature_verified boolean not null default false`
- `processed_at timestamptz`
- `processing_status text not null` check in (`received`, `processed`, `duplicate`, `failed`)
- `error_message text`
- `created_at timestamptz not null default now()`

Indexes:

- unique on `stripe_event_id`
- index on `processing_status`

#### `audit_logs`

- `id uuid primary key`
- `actor_profile_id uuid`
- `action text not null`
- `resource_type text not null`
- `resource_id uuid`
- `organization_id uuid`
- `metadata jsonb not null default '{}'::jsonb`
- `before_state jsonb`
- `after_state jsonb`
- `ip_address inet`
- `user_agent text`
- `created_at timestamptz not null default now()`

Indexes:

- index on `resource_type, resource_id`
- index on `actor_profile_id, created_at`
- index on `organization_id, created_at`

#### `deletion_requests`

- `id uuid primary key`
- `requested_by_profile_id uuid not null`
- `organization_id uuid`
- `request_type text not null` check in (`account_delete`, `organization_delete`, `anonymize`)
- `status text not null` check in (`submitted`, `under_review`, `approved`, `rejected`, `completed`)
- `reason text`
- `scheduled_for timestamptz`
- `completed_at timestamptz`
- `created_at timestamptz not null default now()`

#### `data_exports`

- `id uuid primary key`
- `requested_by_profile_id uuid not null`
- `organization_id uuid`
- `export_scope text not null`
- `status text not null` check in (`queued`, `running`, `completed`, `failed`, `expired`)
- `file_path text`
- `expires_at timestamptz`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

#### `reports`

- `id uuid primary key`
- `organization_id uuid`
- `report_type text not null`
- `report_period_start date`
- `report_period_end date`
- `status text not null`
- `materialized_view_name text`
- `generated_at timestamptz`
- `created_at timestamptz not null default now()`

#### `support_cases`

- `id uuid primary key`
- `opened_by_profile_id uuid not null`
- `organization_id uuid`
- `assigned_to_profile_id uuid`
- `subject text not null`
- `description text not null`
- `status text not null` check in (`open`, `in_progress`, `waiting_on_customer`, `resolved`, `closed`)
- `priority text not null`
- `created_at timestamptz not null default now()`
- `updated_at timestamptz not null default now()`

## 4. Search and reporting projections

To keep the transactional model normalized while supporting performance, plan
these derived structures in later migrations:

- `public_professional_profiles` safe search view
- `organization_member_effective_permissions` view
- `open_shift_search` view or materialized view
- `marketplace_match_candidates` materialized view
- `admin_kpi_daily` summary table or materialized view

## 5. Important constraint notes

1. Duplicate applications are prevented by a unique constraint on
   `applications(job_id, professional_profile_id)`.
2. Duplicate org membership is prevented by a unique constraint on
   `organization_members(organization_id, profile_id)`.
3. Duplicate booking requests are prevented with an `idempotency_key`.
4. Overlapping confirmed bookings are blocked with a GiST exclusion constraint
   on professional and timespan.
5. Status transitions should be further constrained by SQL functions rather than
   allowing arbitrary direct updates from clients.

## 6. Recommended PostgreSQL extensions

- `pgcrypto` for UUID and hashing helpers as needed
- `btree_gist` for exclusion constraints on booking overlaps
- `pg_trgm` for text search
- `postgis` if geospatial search requirements justify it
