# Security and workflow strategies

## 1. Row-Level Security strategy

RLS is mandatory on every user-sensitive table. Policies should be designed
around helper functions so the logic stays consistent and testable.

### Recommended helper functions

- `current_profile_id()`
- `is_active_account()`
- `has_platform_role(role_code text)`
- `is_org_member(org_id uuid, allowed_roles text[])`
- `is_booking_participant(booking_id uuid)`
- `can_review_credential(credential_id uuid)`
- `can_access_private_document(storage_path text, resource_type text, resource_id uuid)`

These helpers must be `stable`, read only from security-reviewed tables, and
never rely on frontend-provided role values.

### RLS policy matrix

| Table | Read | Insert | Update | Delete | Notes |
| --- | --- | --- | --- | --- | --- |
| `profiles` | own row, limited admins | authenticated self | self limited fields, admins scoped | none direct | account status controls every downstream policy |
| `user_roles` | admins, role owner limited | admins only | admins only | admins only | changes always audited |
| `professional_profiles` | own full row, safe public view for search, admins scoped | self | self, admins scoped | none direct | public search should use a separate safe view |
| `organizations` | org members, admins | owner/admin path only | org owners/managers, admins | none direct | billing fields can be column-restricted by API path |
| `organization_members` | same-org members limited, admins | owner/admin | owner/admin limited | owner/admin limited | no self-escalation |
| `organization_locations` | same-org members, admins | org members with correct bundle | org members with correct bundle | org owners/admins | schedule queries depend on this access |
| `credentials` | owner, reviewers, admins scoped | owner | owner limited before review, reviewers/admin via workflow | none direct | updates should mostly flow through RPCs |
| `credential_documents` | owner, authorized reviewer via function | owner upload flow | system/reviewer workflow | delete by retention workflow only | document access is mediated, not public |
| `verification_reviews` | owner limited, reviewers, admins | reviewer/system | reviewer/system | none direct | owners do not edit review records |
| `jobs` | published jobs to allowed searchers, org members, admins | org members with permission | org members with permission | owner/admin archival only | direct update path should still validate transition rules |
| `shifts` | org members, invited/assigned professionals, admins | org members with permission | org members with permission | none direct | shift state linked to booking counts |
| `job_requirements` | tied to job access | org members with permission | org members with permission | org members with permission | requirements used by booking eligibility checks |
| `applications` | applicant own, org members for owning org, admins | professional self | applicant withdraw, org decide | none direct | duplicate prevention via unique constraint |
| `invitations` | invited professional, owning org, admins | org members with permission | invited professional respond, org cancel | none direct | acceptance should convert through booking function |
| `bookings` | assigned professional, owning org, admins scoped | SQL function only | SQL function only | none direct | strongest concurrency and audit controls |
| `availability_rules` | owner, org schedulers when evaluating availability, admins | owner | owner | owner | public browsing should not expose raw availability tables |
| `availability_exceptions` | owner, org schedulers when evaluating availability, admins | owner | owner | owner | use function or view for filtered org access |
| `conversations` | members only, admins if support conversation participant | participants/system | system metadata only | none direct | no global message browsing by default |
| `conversation_members` | members of same conversation | system/authorized workflow | system/authorized workflow | system/authorized workflow | support/admin observers should be explicit |
| `messages` | conversation participants only | conversation participants only | sender limited edit window if allowed, else none | none direct | moderation workflow can flag content |
| `message_attachments` | conversation participants only via secured access | sender upload flow | system | none direct | private storage only |
| `notifications` | recipient, admins limited | system | recipient read state, system delivery state | none direct | event producers should be idempotent |
| `notification_preferences` | owner | owner | owner | none direct | default row on account creation |
| `subscriptions` | owning org owner, finance admins, platform admins | system | system | none direct | driven by Stripe events |
| `stripe_events` | finance admins, platform admins | Edge Function only | system | none direct | raw events retained for audit |
| `audit_logs` | admins with scope only | system/triggers only | none | none | immutable after insert |
| `deletion_requests` | requester own, admins | requester or admin | admins / system workflow | none direct | legal hold logic applies |
| `data_exports` | requester own, admins | requester or admin workflow | system | none direct | file access via signed URL with expiry |
| `reports` | scoped org users or admins | system/admin | system/admin | none direct | materialized summaries preferred |
| `support_cases` | requester, assigned staff, admins | requester or staff | requester limited, staff/admin | none direct | combine with support conversations where useful |

### Required RLS test personas

Automated SQL tests should simulate:

- anonymous user
- professional user
- organization owner
- organization manager
- unauthorized organization user
- compliance reviewer
- platform administrator

Each persona should cover allowed and denied scenarios for read, write, update,
and privileged workflow paths.

## 2. Booking conflict prevention strategy

Booking logic must live in PostgreSQL transactions or RPC functions, not in
WeWeb-only checks.

### Conflict classes to prevent

1. Duplicate application for the same job
2. Duplicate invitation acceptance
3. Overlapping confirmed bookings for one professional
4. Overfilling a shift beyond required headcount
5. Booking a professional who is unavailable, suspended, or insufficiently
   credentialed
6. Two users attempting to accept the last available slot concurrently

### Database strategy

#### A. Transactional booking function

Create a SQL function such as `create_booking_from_application(...)` or
`accept_shift_invitation(...)` that:

1. verifies active account state
2. locks the relevant shift row using `select ... for update`
3. verifies remaining capacity
4. checks credential requirements against approved, non-expired credentials
5. checks availability rules and exceptions
6. inserts the booking with an idempotency key
7. updates `filled_count`
8. writes audit log entries
9. returns the booking record

#### B. Exclusion constraint

Use `btree_gist` and a GiST exclusion constraint to prevent overlapping active
bookings for the same professional:

```sql
exclude using gist (
  professional_profile_id with =,
  time_span with &&
)
where (status in ('pending_confirmation', 'confirmed', 'completed'));
```

The exact status list can be tuned, but conflict-blocking statuses must be
enforced in the database.

#### C. Capacity enforcement

- for single-worker shifts, a partial unique index on active bookings for
  `shift_id` can be used
- for multi-worker shifts, lock the shift row and compare `filled_count` against
  `worker_count_required`

#### D. Idempotency

Accept a caller-generated `idempotency_key` and store it on `bookings` to safely
retry API calls after network failures.

### Booking test scenarios

- same professional accepts same invitation twice
- two professionals race for the final slot
- one professional attempts overlapping accepted shifts
- booking attempt with expired required credential
- booking attempt while professional is suspended
- booking attempt during marked leave

## 3. Secure document architecture

Credential and sensitive identity documents must never be public.

### Storage model

- store files in a private bucket such as `credentials-private`
- use deterministic paths, for example:
  `credential-documents/{professional_profile_id}/{credential_id}/{version_no}/{uuid}.{ext}`
- store metadata in `credential_documents`
- keep the currently approved or active file reference on `credentials.current_document_id`

### Upload flow

1. authenticated user requests an upload session through an Edge Function or
   secured RPC
2. backend validates:
   - account status
   - ownership of credential
   - file type allowlist
   - file size limit
3. backend creates a pending metadata row
4. backend returns a short-lived signed upload URL or delegated upload token
5. client uploads file directly to private storage
6. backend confirms upload and marks document `scan_pending`
7. malware scanning or future asynchronous scanner marks file `clean` or
   `flagged`
8. only `clean` files may enter review or download flows

### Download flow

1. user or reviewer requests document access
2. backend checks RLS and reviewer scope
3. backend logs the access in `audit_logs`
4. backend returns a short-lived signed download URL
5. signed URLs expire quickly and are not cached publicly

### Additional controls

- MIME validation plus magic-byte inspection where possible
- file size checks both client-side and server-side
- retention rules for deleted and superseded documents
- checksum storage for integrity and duplicate detection
- reviewer decisions tied to document version history

## 4. Stripe architecture

Stripe must be treated as an external source of billing truth, synchronized into
PostgreSQL only through verified server-side workflows.

### Core design

- one Stripe customer per organization
- one current subscription record per organization in `subscriptions`
- plan codes mapped in application configuration and DB reference data
- feature gating based on verified subscription state in PostgreSQL

### Checkout flow

1. org owner requests checkout from WeWeb
2. Edge Function validates organization membership and billing permission
3. Edge Function creates or reuses Stripe customer
4. Edge Function creates Checkout Session with approved price IDs
5. frontend redirects to Stripe-hosted checkout

### Billing portal flow

1. org owner requests billing portal session
2. Edge Function validates permission
3. Edge Function creates Stripe billing portal session
4. frontend redirects to Stripe-hosted portal

### Webhook flow

1. Stripe posts webhook to Edge Function endpoint
2. Edge Function verifies webhook signature
3. raw event is inserted into `stripe_events` with unique `stripe_event_id`
4. duplicate event IDs are rejected or marked duplicate
5. event handler runs inside a transaction
6. `subscriptions` is upserted from verified Stripe payloads
7. audit logs and operational logs are written
8. downstream notifications are queued idempotently

### Required Stripe events

- `checkout.session.completed`
- `customer.subscription.created`
- `customer.subscription.updated`
- `customer.subscription.deleted`
- `invoice.paid`
- `invoice.payment_failed`
- `customer.subscription.trial_will_end`

### Billing security rules

- never trust frontend-submitted plan or subscription status
- never trust price amounts from the browser
- verify Stripe signatures on every webhook
- store raw event IDs for replay safety
- use DB-entitlement checks for gated features

## 5. Audit logging strategy

Sensitive events must be immutable and attributable.

### Minimum logged actions

- role grants and revocations
- credential upload, review, approval, rejection, and download
- organization membership changes
- job publication, pause, fill, and cancellation
- booking creation, acceptance, cancellation, completion, and no-show
- message moderation actions
- subscription changes and payment failure handling
- admin account actions
- data export generation and download
- deletion request state transitions

### Logging pattern

- table-level triggers for important data transitions
- function-level inserts for workflow actions involving external context
- include actor, organization, resource, metadata, and before/after state where
  appropriate
- prohibit update and delete on `audit_logs` for non-system actors

## 6. Data retention and deletion strategy

Deletion must be selective, policy-driven, and reversible where appropriate.

### Initial retention position

- profile records: soft-delete first, then anonymize after review window
- credential documents: delete or tombstone according to legal retention and
  dispute requirements
- bookings: retain for operational, legal, and financial history even if user is
  deleted; anonymize personal references where allowed
- subscriptions and invoices: retain for financial compliance
- audit logs: retain for security and compliance
- support cases: retain per support/legal needs, then archive or anonymize

### Deletion workflow

1. create `deletion_requests` record
2. review for legal holds, open disputes, unpaid invoices, or required retention
3. execute workflow to:
   - delete non-essential personal data
   - anonymize retained operational records
   - preserve audit and financial records
4. store execution summary in audit logs

## 7. Security testing strategy

Automated and manual tests should explicitly cover:

- direct API access to private profile fields
- cross-organization data access attempts
- access to private credential files without authorization
- booking races and replayed requests
- replayed Stripe webhook deliveries
- expired signed URLs
- suspended-account access after status change
- illegal status transitions performed outside workflow functions
