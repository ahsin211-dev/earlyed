# RLS, Security, Booking Conflict, and Document Strategy

## Security posture

EarlyEd handles sensitive identity, credential, childcare compliance, workforce,
payment, and messaging data. The platform should be designed as if direct API
access attempts are routine.

Security controls must be layered:

1. Supabase Auth identifies the user.
2. `profiles.account_status` determines whether the account may perform
   privileged actions.
3. PostgreSQL RLS decides row visibility and row mutation rights.
4. Database constraints enforce invariants that clients cannot bypass.
5. Stored procedures perform transactional workflows.
6. Edge Functions handle privileged provider integrations, validation, rate
   limits, signed URLs, and service-role operations.
7. Audit logs record sensitive reads/writes and administrative actions.

## Helper functions for policies

Approved migrations should define stable security-definer helper functions with
minimal scope and tests:

- `app.current_user_id() returns uuid`
- `app.is_active_user(user_id uuid) returns boolean`
- `app.has_platform_role(user_id uuid, role platform_role) returns boolean`
- `app.has_any_platform_role(user_id uuid, roles platform_role[]) returns boolean`
- `app.org_role(user_id uuid, org_id uuid) returns organization_member_role`
- `app.is_org_member(user_id uuid, org_id uuid) returns boolean`
- `app.can_manage_org(user_id uuid, org_id uuid) returns boolean`
- `app.can_manage_org_jobs(user_id uuid, org_id uuid) returns boolean`
- `app.can_manage_org_billing(user_id uuid, org_id uuid) returns boolean`
- `app.is_conversation_member(user_id uuid, conversation_id uuid) returns boolean`
- `app.is_assigned_credential_reviewer(user_id uuid, credential_id uuid) returns boolean`
- `app.can_access_booking(user_id uuid, booking_id uuid) returns boolean`

All helpers must account for suspended/deactivated/deleted users and inactive
memberships.

## RLS policy matrix

| Table family | Select | Insert | Update | Delete |
| --- | --- | --- | --- | --- |
| `profiles` | User can read own basic profile; admins/support scoped | User row is created through signup trigger or server function | Own safe fields; status/roles only via privileged function | No direct delete; deletion workflow only |
| `user_roles` | Own roles read; admin scoped | Admin function only | Admin function only | Admin function only; audit required |
| `professional_profiles` | Own full profile; organizations see approved public fields via view; reviewers/admin scoped | Professional creates own | Own editable fields; verification fields reviewer/admin only | Soft delete/deactivation workflow |
| Professional attributes | Same as profile | Own | Own | Own unless locked by verification workflow |
| `organizations` | Active members see org; approved public org profile via view; admin scoped | Owner/admin function | Owner/manager scoped fields; verification/admin fields protected | Soft delete/deletion workflow |
| `organization_members` | Members see team; admins scoped | Owner/admin function | Owner/admin function with final-owner guard | Owner/admin function with final-owner guard |
| `organization_locations` | Org members; public limited fields for published jobs | Org manager+ | Org manager+ | Soft delete if historical jobs/bookings exist |
| `credentials` | Owner; assigned reviewer; admin scoped | Owner | Owner for draft/submitted metadata; reviewer/admin for status | Retention workflow only |
| `credential_documents` | Owner metadata; assigned reviewer/admin metadata; signed URL function for access | Owner upload function | New version/status metadata through Edge Function | Retention workflow only |
| `verification_reviews` | Owner sees decisions/reasons; reviewers/admin scoped | Reviewer/admin function | No update after final decision except correction function | No direct delete |
| `jobs` | Published jobs visible to eligible professionals; org members see org jobs; admin scoped | Org recruiter+ | Org recruiter+ with status constraints | Archive/soft delete only |
| `shifts` | Published shifts visible to eligible professionals; org members see org shifts; admin scoped | Org scheduler+ | Org scheduler+; booking-sensitive fields restricted after confirmed bookings | Archive/cancel only |
| `job_requirements` | Mirrors parent job/shift visibility | Org job manager+ | Org job manager+ while draft/paused | Org job manager+ while safe |
| `applications` | Applicant; owning org members; admin scoped | Professional through function | Applicant can withdraw; org can progress status; transitions constrained | No direct delete |
| `invitations` | Invitee; owning org members; admin scoped | Org recruiter+ | Invitee accept/decline; org cancel | No direct delete |
| `bookings` | Involved professional; owning org; support/admin scoped | Transaction function only | Status transition function only | No direct delete |
| `availability_*` | Owner; orgs only through availability-safe views/functions | Owner | Owner | Owner |
| `conversations` | Members only; support/admin scoped by policy | Function creates with members | Metadata through function | No direct delete |
| `messages` | Conversation members only | Conversation members through rate-limited function | Read receipts via member-specific table or constrained update | No direct delete |
| `message_attachments` | Conversation members through signed URL function | Message sender upload function | Malware/status metadata function | Retention workflow only |
| `notifications` | Recipient only; admin/support scoped | Server/event function only | Recipient can mark read; server can update delivery state | Retention workflow only |
| `notification_preferences` | Own | Own | Own | Own |
| `subscriptions` | Owning org billing roles; finance/admin scoped | Stripe webhook only | Stripe webhook only | No direct delete |
| `stripe_events` | Finance/admin scoped | Stripe webhook only | Processing function only | No delete |
| `audit_logs` | Admin scoped; future own-security-log view can expose safe subset | Server function only | No update | No delete |
| `deletion_requests` | Requester; support/admin scoped | Requester/server | Workflow function | No direct delete |
| `data_exports` | Requester; support/admin scoped | Requester/server | Workflow function | Expire/delete generated file only |
| `reports` | Scoped to org/admin role | Server/report function | Server/report function | Retention workflow |
| `support_cases` | Requester; assigned support/admin; related org owner where applicable | User/support | Requester limited comments/status; support/admin lifecycle | No direct delete |

## Public data exposure strategy

Do not expose base private tables directly to public/organization search
interfaces. Create RLS-safe views or RPCs:

- `public_professional_search_results`: approved, professional-controlled fields
  only; excludes DOB, identity numbers, private documents, private references,
  private notes, contact details unless explicitly shared.
- `public_organization_profiles`: approved public organization fields only.
- `professional_availability_search`: availability compatibility result without
  exposing full private calendar details.
- `eligible_shift_search`: published shifts with server-side filtering and
  pagination.

## Automated SQL test scenarios

Use pgTAP or Supabase-compatible SQL tests in CI. Required personas:

- Anonymous user.
- Professional user.
- Organization owner.
- Organization manager.
- Recruiter/scheduler.
- Unauthorized organization user.
- Compliance reviewer.
- Finance/support admin.
- Platform administrator.
- Suspended user.

Required assertions:

- Anonymous users cannot read private profiles, credentials, bookings, messages,
  subscriptions, or audit logs.
- Professionals can read/update their own profile and credentials but cannot
  read another professional's private documents.
- Organizations can see approved public professional fields only.
- Organization users cannot cross organization boundaries.
- Recruiters can manage jobs/shifts only for organizations where they hold an
  active role.
- Compliance reviewers can access assigned review records and credential
  documents through signed access only.
- Finance admins can read subscription/payment issue records but not private
  credential files.
- Conversation participants can read/send only in conversations where they are
  active members.
- Suspended/deactivated users lose privileged access even if auth sessions
  remain valid.
- Audit logs cannot be updated or deleted by application users.

## Booking conflict strategy

Bookings are high-risk because they combine scheduling, compliance, payment,
marketplace trust, and race conditions. They must be confirmed through a
database function, not by direct table insert from WeWeb.

### Data model requirements

- `shifts.workers_required integer not null check (workers_required > 0)`.
- `shifts.starts_at timestamptz not null`.
- `shifts.ends_at timestamptz not null check (ends_at > starts_at)`.
- `bookings.shift_id uuid not null references shifts(id)`.
- `bookings.professional_profile_id uuid not null references professional_profiles(id)`.
- `bookings.status booking_status not null`.
- `bookings.time_range tstzrange generated always as (tstzrange(starts_at, ends_at, '[)')) stored`
  if shift times are denormalized onto bookings.
- Exclusion constraint:
  `exclude using gist (professional_profile_id with =, time_range with &&) where (status = 'confirmed')`.
- Unique constraint for active booking per professional/shift where status is
  pending or confirmed.
- Optional unique idempotency key per actor/workflow:
  `(created_by, idempotency_key)`.

### Confirmation function

Create a security-definer function such as
`app.confirm_shift_booking(p_shift_id uuid, p_professional_id uuid, p_application_id uuid, p_invitation_id uuid, p_idempotency_key text)`.

The function must:

1. Validate caller authorization and active account status.
2. Validate organization status and subscription/feature gate where applicable.
3. Lock the target shift row with `FOR UPDATE`.
4. Validate shift is published/open and deadline has not passed.
5. Validate confirmed bookings count is below `workers_required`.
6. Validate professional is active, not suspended, and sufficiently verified.
7. Validate required credentials are approved and not expired.
8. Validate professional availability and unavailable exceptions.
9. Attempt insert/update booking in the same transaction.
10. Let unique/exclusion constraints reject overlap or duplicate races.
11. Emit audit log and notification event.
12. Return a typed success or conflict result for WeWeb to display.

### Race-condition handling

- The shift row lock serializes capacity checks.
- Unique and exclusion constraints remain the final line of defense.
- Idempotency keys make retries safe.
- Status transitions use guarded functions, not ad hoc updates.
- Tests must run concurrent booking attempts against the same shift and
  overlapping shifts.

## Secure document architecture

### Storage buckets

Use private buckets only:

- `credential-documents`
- `message-attachments`
- `data-exports`
- `report-exports`

Never expose public credential or attachment URLs.

### Upload flow

1. WeWeb asks an authenticated Edge Function for an upload intent.
2. Edge Function validates user status, target record ownership, file name,
   file size, MIME type, extension, and rate limits.
3. Edge Function returns a short-lived signed upload URL or performs the upload
   with a server-side token depending on Supabase capability and selected
   storage architecture.
4. Client uploads the file.
5. Edge Function records `credential_documents` or `message_attachments`
   metadata with status `uploaded_pending_scan`.
6. Malware scanning workflow is invoked when available. Until scan passes,
   reviewers see metadata only or a quarantined preview policy.
7. Reviewer/admin access is granted only through signed download/read URLs.

### Download/access flow

1. WeWeb requests document access through Edge Function with purpose and
   document ID.
2. Edge Function validates RLS-equivalent authorization:
   owner, assigned reviewer, or admin/support role with allowed purpose.
3. Edge Function writes `document_access_logs`.
4. Edge Function returns a short-lived signed URL.
5. Signed URLs must expire quickly and should not be cached in application state
   longer than necessary.

### Document controls

- Allowlist MIME types: PDF, JPEG, PNG initially.
- Max file size: align with UX copy at 25 MB per document unless legal/provider
  requirements differ.
- Store SHA-256 checksum where practical.
- Store scan status: pending, clean, infected, failed, skipped.
- Store version history; never overwrite prior approved documents.
- Renewal reminders use credential expiry dates and notification preferences.
- Deletion follows the approved retention matrix, not direct user hard delete.

## Edge Function security standards

- Verify JWT and active account status.
- Use service-role key only server-side.
- Validate payloads with schema validation.
- Enforce rate limits on auth-adjacent, messaging, upload, and invitation
  workflows.
- Use idempotency keys for webhooks and booking/payment workflows.
- Return structured errors without leaking existence of unauthorized resources.
- Write audit logs for privileged reads/writes.
- Keep provider secrets in Supabase secrets or approved secret store.

## Monitoring and alerting

Minimum alerts before production:

- Edge Function errors and webhook failures.
- Stripe webhook processing failures/retries.
- Booking conflict spikes.
- Failed login or suspicious rate-limit events.
- Credential document access anomalies.
- Storage scan failures.
- Database CPU/storage/egress thresholds.
- RLS test failure in CI blocks deployment.

