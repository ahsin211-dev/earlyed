# 4. Initial Database ERD

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Entity Relationship Diagram

```mermaid
erDiagram
    auth_users ||--|| profiles : "1:1"
    profiles ||--o{ user_roles : has
    profiles ||--o| professional_profiles : "optional 1:1"
    profiles ||--o{ organization_members : belongs
    organizations ||--o{ organization_members : has
    organizations ||--o{ organization_locations : has
    organizations ||--o| subscriptions : has
    professional_profiles ||--o{ credentials : owns
    credential_types ||--o{ credentials : defines
    credentials ||--o{ credential_documents : contains
    credentials ||--o{ verification_reviews : reviewed_by
    organizations ||--o{ jobs : posts
    jobs ||--o{ shifts : contains
    jobs ||--o{ job_requirements : requires
    shifts ||--o{ applications : receives
    professional_profiles ||--o{ applications : submits
    shifts ||--o{ invitations : sends
    shifts ||--o{ bookings : confirms
    professional_profiles ||--o{ bookings : assigned
    professional_profiles ||--o{ availability_rules : defines
    professional_profiles ||--o{ availability_exceptions : defines
    conversations ||--o{ conversation_members : has
    conversations ||--o{ messages : contains
    messages ||--o{ message_attachments : has
    profiles ||--o{ notifications : receives
    profiles ||--o{ notification_preferences : configures
    organizations ||--o{ stripe_events : "via customer"
    profiles ||--o{ audit_logs : actor
    profiles ||--o{ deletion_requests : requests
    profiles ||--o{ data_exports : requests
    profiles ||--o{ support_cases : opens
    profiles ||--o{ saved_searches : saves
```

## Core Tables Summary

### Identity & Access

| Table | Purpose | Key Fields |
|-------|---------|------------|
| `profiles` | Extends `auth.users` | `id`, `email`, `account_status`, `terms_accepted_at` |
| `user_roles` | Platform-level roles | `user_id`, `role` (enum), unique per role |
| `consent_records` | Terms/privacy tracking | `user_id`, `consent_type`, `version`, `accepted_at` |

### Professional & Organization

| Table | Purpose | Key Fields |
|-------|---------|------------|
| `professional_profiles` | Educator profile | `user_id`, `bio`, `location` (geography), `travel_radius_km`, `verification_status`, `profile_completeness` |
| `professional_skills` | Skills junction | `professional_id`, `skill_id` |
| `professional_languages` | Languages junction | `professional_id`, `language_code` |
| `professional_references` | References | `professional_id`, `status`, contact (private) |
| `organizations` | Org account | `legal_name`, `trading_name`, `abn`, `verification_status`, `subscription_id` |
| `organization_members` | Team membership | `organization_id`, `user_id`, `role`, `invited_at`, `accepted_at` |
| `organization_locations` | Physical locations | `organization_id`, `name`, `location` (geography), `timezone` |

### Credentials

| Table | Purpose | Key Fields |
|-------|---------|------------|
| `credential_types` | Lookup: WWCC, First Aid, etc. | `code`, `name`, `requires_expiry` |
| `credentials` | Credential record | `professional_id`, `type_id`, `status`, `expiry_date`, `version` |
| `credential_documents` | File metadata | `credential_id`, `storage_path`, `file_hash`, `mime_type` |
| `verification_reviews` | Reviewer decisions | `credential_id`, `reviewer_id`, `decision`, `reason` |

### Marketplace

| Table | Purpose | Key Fields |
|-------|---------|------------|
| `jobs` | Job postings | `organization_id`, `title`, `job_type`, `status`, `visibility` |
| `shifts` | Shift instances | `job_id`, `starts_at`, `ends_at`, `slots_total`, `slots_filled`, `pay_rate` |
| `job_requirements` | Required creds/skills | `job_id`, `requirement_type`, `requirement_id` |
| `applications` | Professional applications | `shift_id`, `professional_id`, `status`, unique(shift, professional) |
| `invitations` | Org-initiated invites | `shift_id`, `professional_id`, `status`, `expires_at` |
| `bookings` | Confirmed assignments | `shift_id`, `professional_id`, `status`, `idempotency_key`, tstzrange |

### Availability

| Table | Purpose | Key Fields |
|-------|---------|------------|
| `availability_rules` | Recurring weekly | `professional_id`, `day_of_week`, `start_time`, `end_time` |
| `availability_exceptions` | Date-specific overrides | `professional_id`, `date`, `is_available`, `start_time`, `end_time` |

### Communication

| Table | Purpose | Key Fields |
|-------|---------|------------|
| `conversations` | Thread container | `type`, `context_type`, `context_id` |
| `conversation_members` | Participants | `conversation_id`, `user_id`, `last_read_at` |
| `messages` | Message content | `conversation_id`, `sender_id`, `body`, `created_at` |
| `message_attachments` | File refs | `message_id`, `storage_path` |

### Notifications & Billing

| Table | Purpose | Key Fields |
|-------|---------|------------|
| `notifications` | In-app notifications | `user_id`, `event_type`, `payload`, `read_at` |
| `notification_preferences` | Channel prefs | `user_id`, `event_type`, `email`, `sms`, `in_app` |
| `notification_deliveries` | Delivery log | `notification_id`, `channel`, `status`, `attempts` |
| `subscription_plans` | Plan definitions | `stripe_price_id`, `name`, `features` (jsonb) |
| `subscriptions` | Org subscription state | `organization_id`, `stripe_subscription_id`, `status`, `current_period_end` |
| `stripe_events` | Webhook idempotency | `stripe_event_id`, `type`, `processed_at`, `payload` |

### Administration

| Table | Purpose | Key Fields |
|-------|---------|------------|
| `audit_logs` | Immutable audit trail | `actor_id`, `action`, `resource_type`, `resource_id`, `metadata`, `ip_address` |
| `deletion_requests` | GDPR deletion workflow | `user_id`, `status`, `requested_at`, `scheduled_deletion_at` |
| `data_exports` | Export jobs | `user_id`, `status`, `storage_path`, `expires_at` |
| `support_cases` | Support tickets | `user_id`, `subject`, `status`, `assigned_to` |
| `saved_searches` | Saved filter sets | `user_id`, `search_type`, `filters` (jsonb) |
| `platform_config` | Admin settings | `key`, `value` (jsonb) |

## Enum Types

```sql
account_status: active, suspended, deactivated, pending_deletion
app_role: professional, platform_admin, compliance_reviewer, finance_admin
org_role: owner, manager, scheduler, member
verification_status: unverified, pending, verified, rejected, expired
credential_status: draft, submitted, under_review, approved, rejected, expired, renewal_required
job_status: draft, published, paused, filled, completed, cancelled, archived
job_type: permanent, temporary, shift, recurring, emergency
application_status: pending, accepted, rejected, withdrawn, expired
invitation_status: pending, accepted, declined, expired, cancelled
booking_status: confirmed, cancelled, completed, no_show, disputed
shift_status: open, partially_filled, filled, cancelled, completed
conversation_type: direct, support, admin
notification_channel: in_app, email, sms
subscription_status: trialing, active, past_due, cancelled, unpaid, incomplete
```

## Key Constraints

| Constraint | Table | Purpose |
|------------|-------|---------|
| `UNIQUE(shift_id, professional_id)` | `applications` | No duplicate applications |
| `UNIQUE(shift_id, professional_id)` | `bookings` | No duplicate bookings |
| `UNIQUE(idempotency_key)` | `bookings` | Idempotent booking creation |
| `EXCLUDE USING gist (professional_id WITH =, shift_time WITH &&)` | `bookings` | No overlapping confirmed shifts |
| `CHECK (slots_filled <= slots_total)` | `shifts` | Capacity integrity |
| `CHECK (ends_at > starts_at)` | `shifts`, `bookings` | Valid time ranges |
| `UNIQUE(stripe_event_id)` | `stripe_events` | Webhook idempotency |
| `UNIQUE(organization_id, user_id)` | `organization_members` | One membership row per user per org |

## Indexes (Critical)

| Index | Table | Columns | Purpose |
|-------|-------|---------|---------|
| GIST | `professional_profiles` | `location` | Geo search |
| GIST | `organization_locations` | `location` | Geo search |
| GIN | `professional_profiles` | `search_vector` | Full-text search |
| B-tree | `shifts` | `(starts_at, status)` | Opportunity search |
| B-tree | `credentials` | `(professional_id, status, expiry_date)` | Expiry alerts |
| B-tree | `bookings` | `(professional_id, status)` | Conflict checks |
| B-tree | `audit_logs` | `(resource_type, resource_id, created_at)` | Audit queries |
| B-tree | `notifications` | `(user_id, read_at)` | Unread counts |

## Soft Delete Policy

| Table | Soft Delete | Field | Reason |
|-------|-------------|-------|--------|
| `profiles` | Yes | `deleted_at` | Grace period before anonymization |
| `organizations` | Yes | `deleted_at` | Retain booking history |
| `credentials` | No | — | Use status `expired`/`rejected`; retain for compliance |
| `bookings` | No | — | Financial/audit record |
| `audit_logs` | No | — | Immutable |
| `messages` | Yes | `deleted_at` | Moderation; retain metadata |

## Migration Files

Initial schema is split across versioned migrations in `supabase/migrations/`:

| File | Contents |
|------|----------|
| `00001_extensions_and_types.sql` | PostGIS, btree_gist, enums |
| `00002_core_tables.sql` | Profiles, orgs, credentials |
| `00003_booking_and_marketplace.sql` | Jobs, shifts, bookings, availability |
| `00004_communication_and_billing.sql` | Messaging, notifications, Stripe |
| `00005_rls_policies.sql` | All RLS policies |
| `00006_functions_booking_conflict.sql` | Booking stored procedures |
| `00007_search_functions.sql` | Search RPCs |

## Matching Engine (Future-Ready)

Phase 2 implements basic filtered search. Architecture reserves:

```sql
-- Future table (Phase 2+)
match_scores (
  shift_id, professional_id,
  location_score, availability_score, credential_score,
  total_score, computed_at
)
```

Computed by scheduled Edge Function or materialized view refresh; not required for MVP.
