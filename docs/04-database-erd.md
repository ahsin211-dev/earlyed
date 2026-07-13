# 04 — Database ERD

All tables live in schema `public` unless noted. Helper functions and internal config live
in schema `app`. Timestamps are `timestamptz` stored in UTC. Primary keys are `uuid`
(default `gen_random_uuid()`), except `profiles.id` which equals `auth.users.id`.

See migrations under [`../supabase/migrations`](../supabase/migrations) for authoritative
definitions.

## Entity groups

1. **Identity & roles:** `profiles`, `user_roles`, `consent_records`
2. **Professionals:** `professional_profiles`, `professional_references`
3. **Organizations:** `organizations`, `organization_members`, `organization_locations`
4. **Credentials:** `credential_types`, `credentials`, `credential_documents`,
   `verification_reviews`
5. **Marketplace:** `jobs`, `shifts`, `job_requirements`, `applications`, `invitations`,
   `bookings`
6. **Availability:** `availability_rules`, `availability_exceptions`
7. **Messaging:** `conversations`, `conversation_members`, `messages`, `message_attachments`
8. **Notifications:** `notifications`, `notification_preferences`, `notification_deliveries`
9. **Billing:** `subscriptions`, `stripe_events`
10. **Governance:** `audit_logs`, `deletion_requests`, `data_exports`, `reports`,
    `support_cases`

## Mermaid ER diagram (core relationships)

```mermaid
erDiagram
    profiles ||--o{ user_roles : has
    profiles ||--o| professional_profiles : "1:1 (professionals)"
    profiles ||--o{ consent_records : records
    profiles ||--o{ organization_members : "member of"
    organizations ||--o{ organization_members : has
    organizations ||--o{ organization_locations : has
    organizations ||--o{ jobs : posts
    organizations ||--o{ subscriptions : owns

    professional_profiles ||--o{ professional_references : has
    professional_profiles ||--o{ availability_rules : defines
    professional_profiles ||--o{ availability_exceptions : defines

    profiles ||--o{ credentials : owns
    credential_types ||--o{ credentials : classifies
    credentials ||--o{ credential_documents : contains
    credentials ||--o{ verification_reviews : reviewed_by

    jobs ||--o{ shifts : contains
    jobs ||--o{ job_requirements : requires
    jobs ||--o{ applications : receives
    jobs ||--o{ invitations : sends
    shifts ||--o{ bookings : "booked as"
    profiles ||--o{ applications : submits
    profiles ||--o{ invitations : receives
    profiles ||--o{ bookings : "booked in"
    applications ||--o| bookings : "results in"

    conversations ||--o{ conversation_members : has
    conversations ||--o{ messages : contains
    profiles ||--o{ conversation_members : participates
    messages ||--o{ message_attachments : has

    profiles ||--o{ notifications : receives
    profiles ||--o| notification_preferences : configures
    notifications ||--o{ notification_deliveries : "delivered via"

    subscriptions ||--o{ stripe_events : "reconciled from"

    profiles ||--o{ audit_logs : "actor of"
    profiles ||--o{ deletion_requests : requests
    profiles ||--o{ data_exports : requests
    profiles ||--o{ support_cases : opens
```

## Table summary

| Table | Purpose | Key columns | RLS |
|-------|---------|-------------|-----|
| `profiles` | One row per auth user | `id=auth.uid`, `status`, `full_name` | ✅ |
| `user_roles` | Platform roles per user | `user_id`, `role` (enum) | ✅ admin-write |
| `consent_records` | Terms/privacy consent history | `user_id`, `document`, `version`, `accepted_at` | ✅ |
| `professional_profiles` | Professional details | `user_id`, `location`, `travel_radius_km`, `visibility` | ✅ |
| `professional_references` | Referees | `professional_id`, `contact`, `status` | ✅ |
| `organizations` | Org accounts | `id`, `legal_name`, `abn`, `verification_status` | ✅ |
| `organization_members` | Team membership | `org_id`, `user_id`, `role` (enum) | ✅ |
| `organization_locations` | Org sites | `org_id`, `geog` | ✅ |
| `credential_types` | Lookup of credential kinds | `code`, `requires_expiry` | read-all |
| `credentials` | A professional's credential | `owner_id`, `type_id`, `status`, `expires_on`, `version` | ✅ |
| `credential_documents` | Files backing a credential | `credential_id`, `storage_path`, `checksum` | ✅ |
| `verification_reviews` | Reviewer decisions | `credential_id`, `reviewer_id`, `decision`, `reason` | ✅ |
| `jobs` | Job/shift postings | `org_id`, `type`, `status`, `visibility` | ✅ |
| `shifts` | Time-bounded shift instances | `job_id`, `starts_at`, `ends_at`, `slots` | ✅ |
| `job_requirements` | Required credentials/skills | `job_id`, `credential_type_id`/`skill` | ✅ |
| `applications` | Professional → job | `job_id`, `professional_id`, `status` | ✅ |
| `invitations` | Org → professional | `job_id`, `professional_id`, `status` | ✅ |
| `bookings` | Confirmed engagement | `shift_id`, `professional_id`, `org_id`, `status`, `time_range` | ✅ |
| `availability_rules` | Recurring weekly availability | `professional_id`, `weekday`, `start_time`, `end_time` | ✅ |
| `availability_exceptions` | Date-specific/unavailable | `professional_id`, `date_range`, `available` | ✅ |
| `conversations` | Message threads | `id`, `subject`, `kind` | ✅ |
| `conversation_members` | Participants | `conversation_id`, `user_id`, `last_read_at` | ✅ |
| `messages` | Messages | `conversation_id`, `sender_id`, `body` | ✅ |
| `message_attachments` | Private files on messages | `message_id`, `storage_path` | ✅ |
| `notifications` | In-app notifications | `user_id`, `event`, `read_at` | ✅ |
| `notification_preferences` | Channel prefs | `user_id`, per-event/channel flags | ✅ |
| `notification_deliveries` | Email/SMS delivery log | `notification_id`, `channel`, `status`, `attempts` | ✅ |
| `subscriptions` | Org subscription state | `org_id`, `stripe_customer_id`, `status`, `plan` | ✅ |
| `stripe_events` | Idempotent webhook ledger | `stripe_event_id` (unique), `processed_at` | admin-only |
| `audit_logs` | Append-only audit trail | `actor_id`, `action`, `resource_type`, `resource_id`, `before`,`after` | ✅ read-only |
| `deletion_requests` | Account deletion workflow | `user_id`, `status`, `scheduled_purge_at` | ✅ |
| `data_exports` | Personal/org data export jobs | `requester_id`, `scope`, `status`, `storage_path` | ✅ |
| `reports` | Cached/materialized report rows | `kind`, `period`, `payload` | admin-only |
| `support_cases` | Support tickets | `opener_id`, `assignee_id`, `status` | ✅ |

## Design conventions

- `created_at timestamptz not null default now()`, `updated_at` maintained by trigger.
- `version integer not null default 1` on rows that support optimistic locking
  (`credentials`, `jobs`, `bookings`, `subscriptions`).
- Soft delete (`deleted_at timestamptz`) only where legally/operationally justified
  (`messages`, `jobs`, `professional_profiles`); financial/audit/booking history is never
  hard-deleted casually. See [deletion matrix](12-data-retention-deletion-matrix.md).
- Geography via PostGIS `geography(Point,4326)` for distance search; falls back to
  lat/long numeric if PostGIS is unavailable.
- Enumerations use native PostgreSQL `enum` types for closed sets and lookup tables
  (`credential_types`) for extensible sets.
