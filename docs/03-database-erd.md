# Database ERD — EarlyEd Technologies

## Entity Relationship Overview

```
auth.users (Supabase managed)
    │
    ├──── profiles (1:1)
    │         ├──── user_roles (1:N)
    │         ├──── professional_profiles (1:1)
    │         │         ├──── professional_skills (1:N)
    │         │         ├──── professional_languages (1:N)
    │         │         ├──── professional_references (1:N)
    │         │         ├──── availability_rules (1:N)
    │         │         └──── availability_exceptions (1:N)
    │         └──── organisation_members (1:N)
    │
    ├──── credentials (1:N via professional)
    │         ├──── credential_documents (1:N)
    │         └──── verification_reviews (1:N)
    │
    ├──── organisations (created by owner)
    │         ├──── organisation_members (1:N)
    │         ├──── organisation_locations (1:N)
    │         ├──── jobs (1:N)
    │         │         ├──── shifts (1:N)
    │         │         ├──── job_requirements (1:N)
    │         │         ├──── applications (1:N)
    │         │         └──── invitations (1:N)
    │         └──── subscriptions (1:1)
    │
    ├──── bookings (professional ↔ shift)
    │
    ├──── conversations (N:N via conversation_members)
    │         └──── messages (1:N)
    │                   └──── message_attachments (1:N)
    │
    ├──── notifications (1:N)
    │         └──── notification_preferences (1:1 per type)
    │
    ├──── stripe_events (idempotency)
    ├──── audit_logs (append-only)
    ├──── deletion_requests (1:1 per user)
    └──── data_exports (1:N per user)
```

---

## Table Definitions Summary

### Core Identity

| Table | Purpose | Key Columns |
|---|---|---|
| `profiles` | Extended user profile linked to auth.users | id, email, full_name, avatar_url, account_status, suspended_at, deleted_at, terms_accepted_at |
| `user_roles` | Many roles per user with optional expiry | user_id, role, granted_by, expires_at |

### Professional

| Table | Purpose | Key Columns |
|---|---|---|
| `professional_profiles` | Professional-specific data | user_id, bio, location, latitude, longitude, travel_radius_km, employment_type, experience_years, hourly_rate_min/max, verification_status, profile_completeness |
| `professional_skills` | Tagged skills | professional_id, skill_name, skill_level |
| `professional_languages` | Languages spoken | professional_id, language, proficiency |
| `professional_references` | Work references | professional_id, referee_name, organisation, relationship, contact_email, verified |

### Organisation

| Table | Purpose | Key Columns |
|---|---|---|
| `organisations` | Organisation entities | id, legal_name, trading_name, abn, org_type, status, subscription_plan, verified_at |
| `organisation_members` | Team membership | organisation_id, user_id, role (owner/manager/recruiter), status |
| `organisation_locations` | Multiple sites | organisation_id, name, address, latitude, longitude, is_primary |

### Credentials

| Table | Purpose | Key Columns |
|---|---|---|
| `credential_types` | Lookup: credential categories | id, name, category, is_required, description |
| `credentials` | A professional's instance of a credential type | professional_id, credential_type_id, status, expiry_date, issued_by, issued_at |
| `credential_documents` | Files attached to credentials | credential_id, storage_path, file_name, file_size, file_type, version, uploaded_at, deleted_at |
| `verification_reviews` | Reviewer decisions on credentials | credential_id, reviewer_id, decision, reason, reviewed_at |

### Jobs and Shifts

| Table | Purpose | Key Columns |
|---|---|---|
| `jobs` | Job / role posting | organisation_id, title, role_type, description, job_type, location_id, status, application_deadline |
| `shifts` | Individual shift within a job | job_id, start_at, end_at, workers_required, filled_count, pay_rate, status |
| `job_requirements` | Required credentials or skills for a job | job_id, requirement_type, credential_type_id, skill_name, is_mandatory |
| `applications` | Professional applying to a job/shift | job_id, shift_id (nullable), professional_id, status, applied_at, cover_note |
| `invitations` | Organisation inviting a professional | job_id, shift_id (nullable), professional_id, sent_by, status, expires_at |

### Bookings

| Table | Purpose | Key Columns |
|---|---|---|
| `bookings` | Confirmed engagement | shift_id, professional_id, organisation_id, status, confirmed_at, completed_at, cancelled_at, idempotency_key |

### Availability

| Table | Purpose | Key Columns |
|---|---|---|
| `availability_rules` | Recurring weekly availability | professional_id, day_of_week, start_time, end_time, effective_from, effective_until |
| `availability_exceptions` | Specific date overrides / leave | professional_id, date, is_available, start_time, end_time, reason |

### Messaging

| Table | Purpose | Key Columns |
|---|---|---|
| `conversations` | Thread container | id, type (direct/support/admin), subject, created_by, status |
| `conversation_members` | Participants | conversation_id, user_id, joined_at, last_read_at, role |
| `messages` | Individual messages | conversation_id, sender_id, body, sent_at, edited_at, is_deleted |
| `message_attachments` | File attachments | message_id, storage_path, file_name, file_size, file_type |

### Notifications

| Table | Purpose | Key Columns |
|---|---|---|
| `notifications` | In-app notifications | recipient_id, type, title, body, reference_type, reference_id, read_at, created_at |
| `notification_preferences` | Channel prefs per event type | user_id, event_type, in_app_enabled, email_enabled, sms_enabled |
| `notification_delivery_log` | Delivery attempt tracking | notification_id, channel, status, attempted_at, error_message |

### Billing

| Table | Purpose | Key Columns |
|---|---|---|
| `subscriptions` | Organisation subscription state | organisation_id, stripe_customer_id, stripe_subscription_id, plan, status, trial_ends_at, current_period_end, cancel_at |
| `stripe_events` | Idempotency log for webhook events | stripe_event_id, event_type, processed_at, processing_status, error_message |

### Administration

| Table | Purpose | Key Columns |
|---|---|---|
| `audit_logs` | Immutable action log | id, actor_id, action, resource_type, resource_id, metadata, ip_address, created_at |
| `deletion_requests` | Account deletion workflow | user_id, requested_at, approved_at, completed_at, status, legal_hold |
| `data_exports` | GDPR/privacy export requests | user_id, requested_at, completed_at, storage_path, expires_at |
| `support_cases` | Support tickets | reporter_id, subject, body, status, assigned_to, organisation_id |

### Search and Reporting

| Table | Purpose | Key Columns |
|---|---|---|
| `saved_searches` | User-saved search filters | user_id, name, search_type, filters_json, created_at |

---

## Key Constraints and Indexes

### Exclusion Constraint — Booking Conflict Prevention

```sql
-- In the bookings table, prevent overlapping confirmed bookings for the same professional
-- This requires btree_gist extension
ALTER TABLE bookings ADD CONSTRAINT no_overlapping_confirmed_bookings
  EXCLUDE USING gist (
    professional_id WITH =,
    tstzrange(
      (SELECT start_at FROM shifts WHERE id = shift_id),
      (SELECT end_at FROM shifts WHERE id = shift_id),
      '[)'
    ) WITH &&
  )
  WHERE (status IN ('confirmed', 'pending_completion'));
```

### Unique Constraints

```sql
-- One profile per auth user
ALTER TABLE profiles ADD CONSTRAINT profiles_id_unique UNIQUE (id);

-- One professional profile per user
ALTER TABLE professional_profiles ADD CONSTRAINT one_profile_per_user UNIQUE (user_id);

-- No duplicate active applications
ALTER TABLE applications ADD CONSTRAINT no_duplicate_active_applications
  UNIQUE (job_id, shift_id, professional_id)
  WHERE status NOT IN ('withdrawn', 'rejected');

-- No duplicate org membership
ALTER TABLE organisation_members ADD CONSTRAINT unique_org_member
  UNIQUE (organisation_id, user_id);

-- Stripe idempotency
ALTER TABLE stripe_events ADD CONSTRAINT stripe_events_event_id_unique
  UNIQUE (stripe_event_id);
```

### Critical Indexes

```sql
-- Location-based search (requires PostGIS or ltree)
CREATE INDEX idx_professional_profiles_location ON professional_profiles
  USING gist (ll_to_earth(latitude, longitude));

-- Full-text search on professionals
CREATE INDEX idx_professional_profiles_fts ON professional_profiles
  USING gin (
    to_tsvector('english', coalesce(bio, '') || ' ' || coalesce(employment_type, ''))
  );

-- Job search
CREATE INDEX idx_jobs_status_type ON jobs (status, job_type, created_at DESC);

-- Application lookup
CREATE INDEX idx_applications_professional ON applications (professional_id, status);
CREATE INDEX idx_applications_job ON applications (job_id, status);

-- Booking conflict detection
CREATE INDEX idx_bookings_professional_status ON bookings (professional_id, status);

-- Notification delivery
CREATE INDEX idx_notifications_recipient_unread ON notifications (recipient_id, read_at)
  WHERE read_at IS NULL;

-- Audit log
CREATE INDEX idx_audit_logs_actor ON audit_logs (actor_id, created_at DESC);
CREATE INDEX idx_audit_logs_resource ON audit_logs (resource_type, resource_id, created_at DESC);
```

---

## Status Enums

```sql
CREATE TYPE account_status AS ENUM ('active', 'suspended', 'deactivated', 'deleted');
CREATE TYPE verification_status AS ENUM ('unverified', 'pending', 'verified', 'rejected');
CREATE TYPE credential_status AS ENUM ('draft', 'submitted', 'under_review', 'approved', 'rejected', 'expired', 'renewal_required');
CREATE TYPE job_status AS ENUM ('draft', 'published', 'paused', 'filled', 'completed', 'cancelled', 'archived');
CREATE TYPE shift_status AS ENUM ('open', 'filling', 'filled', 'completed', 'cancelled');
CREATE TYPE application_status AS ENUM ('pending', 'shortlisted', 'rejected', 'withdrawn', 'accepted');
CREATE TYPE booking_status AS ENUM ('confirmed', 'pending_completion', 'completed', 'cancelled', 'no_show', 'disputed');
CREATE TYPE subscription_status AS ENUM ('trialing', 'active', 'past_due', 'cancelled', 'unpaid', 'paused');
CREATE TYPE org_member_role AS ENUM ('owner', 'manager', 'recruiter', 'viewer');
CREATE TYPE conversation_type AS ENUM ('direct', 'support', 'admin_broadcast');
CREATE TYPE notification_channel AS ENUM ('in_app', 'email', 'sms');
CREATE TYPE deletion_status AS ENUM ('requested', 'approved', 'processing', 'completed', 'rejected', 'legal_hold');
```
