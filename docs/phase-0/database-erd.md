# Initial Database ERD

This is the Phase 0 logical data model. It is not yet a migration. The next
step is to convert the approved model into versioned SQL migrations with enums,
foreign keys, constraints, indexes, RLS, and tests.

## Naming conventions

- Primary keys: `uuid` with `gen_random_uuid()` unless Supabase Auth supplies
  the ID.
- User foreign key: `user_id uuid references auth.users(id)`.
- Timestamps: `created_at timestamptz not null default now()`,
  `updated_at timestamptz not null default now()`.
- Soft deletes: only for records that require recovery, legal retention, or
  historical reporting; use `deleted_at timestamptz`.
- Versioning: use `version integer not null default 1` on resources with
  concurrent edits or approval history.
- Time handling: store all instants in UTC `timestamptz`; store location time
  zones on locations and schedules for display and recurrence interpretation.

## Mermaid ERD

```mermaid
erDiagram
  AUTH_USERS ||--|| PROFILES : owns
  PROFILES ||--o{ USER_ROLES : has
  PROFILES ||--|| PROFESSIONAL_PROFILES : may_have
  PROFILES ||--o{ ORGANIZATION_MEMBERS : belongs_to
  PROFILES ||--o{ APPLICATIONS : submits
  PROFILES ||--o{ INVITATIONS : receives
  PROFILES ||--o{ BOOKINGS : works
  PROFILES ||--o{ AVAILABILITY_RULES : defines
  PROFILES ||--o{ AVAILABILITY_EXCEPTIONS : defines
  PROFILES ||--o{ CONVERSATION_MEMBERS : participates
  PROFILES ||--o{ NOTIFICATIONS : receives
  PROFILES ||--o{ NOTIFICATION_PREFERENCES : configures
  PROFILES ||--o{ DELETION_REQUESTS : requests
  PROFILES ||--o{ DATA_EXPORTS : requests
  PROFILES ||--o{ SUPPORT_CASES : opens

  PROFESSIONAL_PROFILES ||--o{ CREDENTIALS : owns
  PROFESSIONAL_PROFILES ||--o{ REFERENCES : lists
  PROFESSIONAL_PROFILES ||--o{ PROFESSIONAL_SKILLS : has
  PROFESSIONAL_PROFILES ||--o{ PROFESSIONAL_LANGUAGES : speaks
  PROFESSIONAL_PROFILES ||--o{ PROFESSIONAL_AGE_GROUPS : prefers

  CREDENTIAL_TYPES ||--o{ CREDENTIALS : classifies
  CREDENTIALS ||--o{ CREDENTIAL_DOCUMENTS : stores_versions
  CREDENTIALS ||--o{ VERIFICATION_REVIEWS : reviewed_by
  CREDENTIAL_DOCUMENTS ||--o{ DOCUMENT_ACCESS_LOGS : accessed_as

  ORGANIZATIONS ||--o{ ORGANIZATION_MEMBERS : has
  ORGANIZATIONS ||--o{ ORGANIZATION_LOCATIONS : operates
  ORGANIZATIONS ||--o{ JOBS : posts
  ORGANIZATIONS ||--o{ SHIFTS : schedules
  ORGANIZATIONS ||--o{ INVITATIONS : sends
  ORGANIZATIONS ||--o{ BOOKINGS : books
  ORGANIZATIONS ||--o{ SUBSCRIPTIONS : billed_by
  ORGANIZATIONS ||--o{ SUPPORT_CASES : relates_to
  ORGANIZATION_LOCATIONS ||--o{ JOBS : hosts
  ORGANIZATION_LOCATIONS ||--o{ SHIFTS : occurs_at

  JOBS ||--o{ JOB_REQUIREMENTS : requires
  JOBS ||--o{ APPLICATIONS : receives
  JOBS ||--o{ INVITATIONS : source
  JOBS ||--o{ SHIFTS : may_group

  SHIFTS ||--o{ JOB_REQUIREMENTS : requires
  SHIFTS ||--o{ APPLICATIONS : receives
  SHIFTS ||--o{ INVITATIONS : source
  SHIFTS ||--o{ BOOKINGS : confirms

  APPLICATIONS ||--o| BOOKINGS : may_result_in
  INVITATIONS ||--o| BOOKINGS : may_result_in

  CONVERSATIONS ||--o{ CONVERSATION_MEMBERS : has
  CONVERSATIONS ||--o{ MESSAGES : contains
  MESSAGES ||--o{ MESSAGE_ATTACHMENTS : includes

  NOTIFICATION_EVENTS ||--o{ NOTIFICATIONS : fans_out
  NOTIFICATION_EVENTS ||--o{ NOTIFICATION_DELIVERY_LOGS : delivers

  STRIPE_EVENTS ||--o{ SUBSCRIPTIONS : syncs
  AUDIT_LOGS }o--|| PROFILES : actor
  REPORTS }o--o| ORGANIZATIONS : scoped_to
```

## Core tables

| Table | Purpose | Key constraints and indexes |
| --- | --- | --- |
| `profiles` | One row per Supabase Auth user with account status and consent state | PK `user_id`; checks for account status; indexes on status and email-normalized fields where stored |
| `user_roles` | Platform-level roles | Unique active role per user/role; role enum; only service/admin functions mutate |
| `professional_profiles` | Professional marketplace profile | One per user; profile visibility flags; verification status; search indexes on location, status, experience |
| `professional_skills`, `professional_languages`, `professional_age_groups` | Normalized professional attributes | Unique per profile/value; indexed for search |
| `references` | Professional references | Private by default; approval/visibility flags |
| `organizations` | Legal/trading organization account | Unique registration number where applicable; verification and account status checks |
| `organization_members` | Organization team and role assignments | Unique active membership per user/org/role; prevents deleting final owner through function |
| `organization_locations` | Physical/operational locations | FK org; time zone required; geospatial index when PostGIS is enabled |
| `credential_types` | Configured credential categories and renewal rules | Unique code; required/optional and expiry metadata |
| `credentials` | Credential record owned by a professional | FK professional and type; status enum; expiry date index; unique active credential by type where required |
| `credential_documents` | Private uploaded document versions | FK credential; storage bucket/path; version; malware scan status; file metadata checks |
| `verification_reviews` | Review decisions and reasons | FK credential; reviewer; status; immutable decision history |
| `jobs` | Permanent/temporary role postings | FK org/location; status enum; published_at; indexes on org/status/location/role |
| `shifts` | One-time and recurring shift instances | FK org/location/job; status enum; `starts_at`, `ends_at`; range index |
| `job_requirements` | Required credentials/skills for jobs or shifts | FK job or shift; check exactly one parent is set |
| `applications` | Professional applications to jobs/shifts | Unique professional per job/shift; status enum; one parent check |
| `invitations` | Organization invitations to professionals | Unique active invite by professional and job/shift; expiry timestamp |
| `bookings` | Confirmed/active/completed/cancelled assignments | FK professional/org/shift; status enum; exclusion constraint for overlapping confirmed bookings |
| `availability_rules` | Recurring professional availability | Day/time pattern, time zone, effective dates; one owner |
| `availability_exceptions` | Date-specific availability/unavailability/leave | Time range; exclusion/overlap checks per professional where useful |
| `conversations` | Message thread metadata | Type enum; optional org/support case context |
| `conversation_members` | Authorized participants | Unique active member per conversation/user; membership role |
| `messages` | Message body and status | FK conversation/sender; immutable sender; indexes for thread pagination |
| `message_attachments` | Private attachment metadata | FK message; storage path; file validation metadata |
| `notification_events` | Idempotent event source for notifications | Unique event key; payload; processing status |
| `notifications` | In-app notification rows | FK recipient/event; read_at; indexes recipient/read status |
| `notification_preferences` | Per-user channel preferences | Unique user/channel/event type |
| `notification_delivery_logs` | Email/SMS/webhook delivery attempts | FK event; provider; idempotency key; retry state |
| `subscriptions` | Local Stripe subscription snapshot | Unique active subscription per org; Stripe IDs unique; status enum |
| `stripe_events` | Verified Stripe webhook events | Unique Stripe event ID; processing state; raw payload metadata |
| `audit_logs` | Append-only sensitive action log | No update/delete by app roles; indexes actor/resource/action/time |
| `document_access_logs` | Audit trail for private document access | FK document; actor; signed URL purpose; request metadata |
| `deletion_requests` | Account/org deletion workflow | Requester, subject, status, legal hold flags |
| `data_exports` | Personal/org data export workflow | Requester, scope, status, signed export path, expiry |
| `reports` | Saved/generated reports or summary records | Scope, parameters, generated_by, storage path |
| `support_cases` | Support/admin cases | Requester, assigned admin, status, priority, org/user context |

## Required status enums

Initial enums or constrained lookup tables:

- `account_status`: pending_email_verification, active, suspended,
  deactivated, deletion_requested, deleted.
- `platform_role`: professional, platform_admin, compliance_reviewer,
  finance_admin, support_admin.
- `organization_member_role`: owner, manager, recruiter, scheduler,
  billing_admin, viewer.
- `verification_status`: unverified, pending, verified, rejected, suspended.
- `credential_status`: draft, submitted, under_review, approved, rejected,
  expired, renewal_required.
- `job_status`: draft, published, paused, filled, completed, cancelled,
  archived.
- `application_status`: draft, submitted, withdrawn, shortlisted, rejected,
  accepted, expired.
- `invitation_status`: pending, accepted, declined, expired, cancelled.
- `booking_status`: pending_confirmation, confirmed, cancelled, completed,
  no_show, disputed.
- `notification_channel`: in_app, email, sms.
- `subscription_status`: incomplete, trialing, active, past_due, unpaid,
  canceled, paused.
- `review_decision`: approved, rejected, needs_more_information.

## High-value constraints

- `shifts.ends_at > shifts.starts_at`.
- `bookings.ends_at > bookings.starts_at` if denormalized from shift for range
  constraints.
- One active application per professional per job or shift.
- One confirmed booking per worker per shift.
- No overlapping confirmed bookings for a professional.
- Workers required on a shift cannot be exceeded by confirmed bookings.
- Credential document file size and MIME type must match allowlisted metadata
  validated by Edge Function.
- Only one active subscription snapshot per organization.
- `stripe_events.stripe_event_id` unique.
- Append-only audit tables: application roles cannot update/delete.

## Search and reporting indexes

Initial index strategy:

- B-tree indexes on all foreign keys used in RLS predicates.
- Composite indexes for organization-scoped dashboards:
  `(organization_id, status, created_at desc)`.
- Composite indexes for professional dashboards:
  `(professional_profile_id, status, starts_at desc)`.
- `pg_trgm` indexes for text search on public names, titles, and descriptions.
- PostGIS `geography(Point, 4326)` indexes for location radius search if
  Supabase project enables PostGIS.
- GIN indexes for controlled arrays only when normalization is not practical.
- Materialized views or scheduled summary tables for admin and organization
  reporting once event volume is known.

## Tables intentionally deferred

The following should be designed during Phase 1 or 2 once business rules are
confirmed:

- Provider-specific background-check integration records.
- Tax and invoice line item mirrors beyond Stripe subscription snapshots.
- Complex recurring shift templates if simple generated shift instances are
  insufficient.
- Data warehouse export schemas.
- Automated credential extraction or AI verification result tables.

