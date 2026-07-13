# Initial Database ERD (Phase 0)

This ERD is the initial normalized model for the required modules. It will be refined during migration authoring.

## Entity relationship diagram (Mermaid)

```mermaid
erDiagram
  profiles ||--o{ user_roles : has
  profiles ||--|| professional_profiles : extends
  profiles ||--o{ organization_members : participates
  profiles ||--o{ credentials : owns
  profiles ||--o{ availability_rules : defines
  profiles ||--o{ availability_exceptions : defines
  profiles ||--o{ applications : submits
  profiles ||--o{ invitations : receives
  profiles ||--o{ bookings : fulfills
  profiles ||--o{ conversation_members : joins
  profiles ||--o{ messages : sends
  profiles ||--o{ notifications : receives
  profiles ||--o{ notification_preferences : configures
  profiles ||--o{ deletion_requests : requests
  profiles ||--o{ data_exports : requests
  profiles ||--o{ support_cases : opens
  profiles ||--o{ audit_logs : acts

  organizations ||--o{ organization_members : has
  organizations ||--o{ organization_locations : has
  organizations ||--o{ jobs : posts
  organizations ||--o{ shifts : creates
  organizations ||--o{ invitations : sends
  organizations ||--o{ bookings : books
  organizations ||--o{ subscriptions : subscribes
  organizations ||--o{ support_cases : owns
  organizations ||--o{ reports : scopes

  jobs ||--o{ job_requirements : requires
  jobs ||--o{ applications : receives
  jobs ||--o{ shifts : expands_to

  shifts ||--o{ applications : receives
  shifts ||--o{ invitations : targets
  shifts ||--o{ bookings : produces

  credential_types ||--o{ credentials : categorizes
  credentials ||--o{ credential_documents : has
  credentials ||--o{ verification_reviews : reviewed_by

  conversations ||--o{ conversation_members : contains
  conversations ||--o{ messages : contains
  messages ||--o{ message_attachments : has

  subscriptions ||--o{ stripe_events : syncs_from

  reports ||--o{ audit_logs : references
```

## Required table inventory

- profiles
- user_roles
- professional_profiles
- organizations
- organization_members
- organization_locations
- credentials
- credential_types
- credential_documents
- verification_reviews
- jobs
- shifts
- job_requirements
- applications
- invitations
- bookings
- availability_rules
- availability_exceptions
- conversations
- conversation_members
- messages
- message_attachments
- notifications
- notification_preferences
- subscriptions
- stripe_events
- audit_logs
- deletion_requests
- data_exports
- reports
- support_cases

## Key modeling rules

1. Every mutable business row includes:
   - `id` (UUID PK)
   - `created_at` (timestamptz, default now())
   - `updated_at` (timestamptz)
2. All tenant-scoped rows include `organization_id` where applicable.
3. Statuses use PostgreSQL enums/check constraints (no free-text states).
4. Soft-delete only where required for retention/legal reasons (`deleted_at`, `deleted_by`).
5. Optimistic locking on highly concurrent rows (`version` integer).

## Indexing baseline

- Foreign key indexes on all `_id` references.
- Composite indexes for search + listing filters:
  - `jobs (organization_id, status, published_at desc)`
  - `shifts (organization_id, start_at, status)`
  - `applications (professional_id, status, created_at desc)`
  - `bookings (professional_id, start_at, end_at, status)`
  - `credentials (professional_id, status, expiry_date)`
  - `messages (conversation_id, created_at desc)`
  - `notifications (profile_id, read_at, created_at desc)`

## Concurrency-safe booking structure

- `bookings` includes `start_at`, `end_at`, `status`, `idempotency_key`.
- Exclusion constraint on confirmed bookings by professional/time interval.
- Transactional acceptance function performs lock + invariant checks.
