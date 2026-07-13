# Database ERD — Initial Schema

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Entity Relationship Diagram

```mermaid
erDiagram
    auth_users ||--|| profiles : "1:1"
    profiles ||--o{ user_roles : has
    profiles ||--o| professional_profiles : "optional 1:1"
    profiles ||--o{ organization_members : belongs
    organizations ||--o{ organization_members : has
    organizations ||--o{ organization_locations : has
    organizations ||--o| subscriptions : "1:1"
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
    professional_profiles ||--o{ availability_rules : sets
    professional_profiles ||--o{ availability_exceptions : sets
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

    profiles {
        uuid id PK
        text email
        text first_name
        text last_name
        account_status_enum account_status
        timestamptz terms_accepted_at
        timestamptz created_at
    }

    user_roles {
        uuid id PK
        uuid user_id FK
        platform_role_enum role
        jsonb capabilities
    }

    professional_profiles {
        uuid id PK
        uuid user_id FK
        text biography
        geography location
        int travel_radius_km
        verification_status_enum verification_status
        int profile_completeness
        jsonb visibility_settings
    }

    organizations {
        uuid id PK
        text legal_name
        text trading_name
        text abn
        org_type_enum org_type
        verification_status_enum verification_status
        uuid owner_user_id FK
    }

    organization_members {
        uuid id PK
        uuid organization_id FK
        uuid user_id FK
        org_member_role_enum role
        member_status_enum status
    }

    credentials {
        uuid id PK
        uuid professional_id FK
        uuid credential_type_id FK
        credential_status_enum status
        date expiry_date
        int version
    }

    credential_documents {
        uuid id PK
        uuid credential_id FK
        text storage_path
        text file_hash
        int version
    }

    jobs {
        uuid id PK
        uuid organization_id FK
        job_type_enum job_type
        job_status_enum status
        text title
        uuid location_id FK
    }

    shifts {
        uuid id PK
        uuid job_id FK
        timestamptz starts_at
        timestamptz ends_at
        int workers_required
        shift_status_enum status
    }

    applications {
        uuid id PK
        uuid shift_id FK
        uuid professional_id FK
        application_status_enum status
    }

    bookings {
        uuid id PK
        uuid shift_id FK
        uuid professional_id FK
        uuid organization_id FK
        booking_status_enum status
        text idempotency_key UK
    }

    availability_rules {
        uuid id PK
        uuid professional_id FK
        int day_of_week
        time start_time
        time end_time
    }

    conversations {
        uuid id PK
        conversation_type_enum type
    }

    messages {
        uuid id PK
        uuid conversation_id FK
        uuid sender_id FK
        text body
        timestamptz read_at
    }

    subscriptions {
        uuid id PK
        uuid organization_id FK
        text stripe_customer_id
        text stripe_subscription_id
        subscription_status_enum status
        text plan_code
    }

    stripe_events {
        uuid id PK
        text stripe_event_id UK
        text event_type
        jsonb payload
        processing_status_enum status
    }

    audit_logs {
        uuid id PK
        uuid actor_id FK
        text action
        text resource_type
        uuid resource_id
        jsonb metadata
        timestamptz created_at
    }
```

---

## Core Tables Summary

### Identity & Access

| Table | Purpose |
|-------|---------|
| `profiles` | Extends `auth.users`; account status, names, avatar |
| `user_roles` | Platform-level roles (admin, reviewer, finance) |
| `organization_members` | Org-scoped roles with unique (org, user) |

### Profiles

| Table | Purpose |
|-------|---------|
| `professional_profiles` | Marketplace professional data + geo |
| `organizations` | Legal entity, verification, owner |
| `organization_locations` | Physical sites with geo coordinates |

### Credentials

| Table | Purpose |
|-------|---------|
| `credential_types` | WWCC, first aid, qualifications (configurable) |
| `credentials` | Instance per professional with status lifecycle |
| `credential_documents` | Storage paths, versions, checksums |
| `verification_reviews` | Reviewer decisions with reasons |

### Marketplace

| Table | Purpose |
|-------|---------|
| `jobs` | Permanent/temp job postings |
| `shifts` | Time-bound work units |
| `job_requirements` | Required credentials/skills |
| `applications` | Professional applications |
| `invitations` | Org-initiated invites |
| `bookings` | Confirmed assignments |

### Scheduling

| Table | Purpose |
|-------|---------|
| `availability_rules` | Recurring weekly patterns |
| `availability_exceptions` | Date-specific overrides, leave |

### Communication

| Table | Purpose |
|-------|---------|
| `conversations` | Thread container |
| `conversation_members` | Participants |
| `messages` | Message body, read status |
| `message_attachments` | Private file references |

### Notifications & Billing

| Table | Purpose |
|-------|---------|
| `notifications` | In-app notification records |
| `notification_preferences` | Channel toggles per event type |
| `notification_delivery_logs` | Email/SMS delivery tracking |
| `subscriptions` | Stripe-synced org subscription |
| `stripe_events` | Webhook idempotency log |

### Compliance & Admin

| Table | Purpose |
|-------|---------|
| `audit_logs` | Immutable sensitive action log |
| `deletion_requests` | Account deletion workflow |
| `data_exports` | Export job tracking |
| `support_cases` | Support ticket metadata |
| `saved_searches` | User saved filter sets |
| `platform_config` | Feature flags, retention settings |

---

## Key Constraints

| Constraint | Table | Purpose |
|------------|-------|---------|
| `UNIQUE (shift_id, professional_id)` | applications | No duplicate applications |
| `UNIQUE (shift_id, professional_id)` | bookings | No duplicate bookings |
| `UNIQUE (idempotency_key)` | bookings | Safe retries |
| `EXCLUDE USING gist (professional_id WITH =, tstzrange WITH &&)` | bookings | No overlapping confirmed shifts |
| `CHECK (ends_at > starts_at)` | shifts, bookings | Valid time ranges |
| `UNIQUE (stripe_event_id)` | stripe_events | Webhook idempotency |
| `UNIQUE (organization_id, user_id)` | organization_members | Single membership row |

---

## Index Strategy (Initial)

| Index | Columns | Use |
|-------|---------|-----|
| GIST | `professional_profiles.location` | Geo search |
| GIN | `professional_profiles.skills` | Skill filter |
| BTREE | `shifts (starts_at, status)` | Calendar queries |
| BTREE | `jobs (organization_id, status)` | Org dashboard |
| BTREE | `credentials (professional_id, status)` | Verification |
| BTREE | `messages (conversation_id, created_at)` | Thread pagination |
| BTREE | `audit_logs (resource_type, resource_id)` | Investigations |

---

## Enum Types (Representative)

```sql
-- account_status_enum: active, suspended, deactivated, pending_deletion
-- platform_role_enum: platform_admin, compliance_reviewer, finance_admin
-- org_member_role_enum: owner, manager, recruiter
-- credential_status_enum: draft, submitted, under_review, approved, rejected, expired, renewal_required
-- booking_status_enum: pending, confirmed, cancelled, completed, no_show, disputed
-- subscription_status_enum: trialing, active, past_due, canceled, unpaid
```

Full definitions in `supabase/migrations/20260713000001_initial_schema.sql`.

---

## Soft Delete Policy

Soft delete (`deleted_at`) applied only where justified:

| Table | Soft Delete | Reason |
|-------|-------------|--------|
| profiles | Yes | Deletion workflow grace period |
| organizations | Yes | Preserve booking history |
| messages | No | Use archive flag instead |
| audit_logs | Never | Compliance |
| bookings | No | Status transitions only |
| stripe_events | Never | Idempotency |

See [Data Retention Matrix](../data-retention-deletion-matrix.md).

---

## Views (Planned)

| View | Purpose |
|------|---------|
| `professional_public_profiles` | Approved public fields only |
| `organization_searchable_shifts` | Published shifts with geo |
| `admin_verification_queue` | Pending credentials with SLA |
| `org_dashboard_metrics` | Aggregate counts per org |

---

## Migration Files

| File | Contents |
|------|----------|
| `20260713000001_initial_schema.sql` | Extensions, enums, core tables |
| `20260713000002_booking_conflict_poc.sql` | Exclusion constraints + confirm function |
| `20260713000003_rls_policies_foundation.sql` | Helper functions + base policies |
| `20260713000004_document_access_poc.sql` | Storage metadata + document RLS |
