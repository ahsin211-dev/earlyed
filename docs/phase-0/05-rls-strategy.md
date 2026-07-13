# RLS Strategy

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Principles

1. **RLS enabled on every user-sensitive table** — no exceptions.
2. **Default deny** — no policy means no access for authenticated/anon roles.
3. **Policies are composable** — separate SELECT/INSERT/UPDATE/DELETE policies per role pattern.
4. **Authorization derives from database state** — never from client-supplied role claims alone.
5. **Suspended and deleted accounts** fail all privileged checks via shared helpers.
6. **Service role bypasses RLS** — Edge Functions only, audited.

---

## Helper Functions

Centralize logic in `SECURITY DEFINER` helpers in schema `auth_ext`:

```sql
auth_ext.current_user_id()          -- auth.uid()
auth_ext.is_active_user()           -- profile.account_status = 'active'
auth_ext.has_platform_role(role)    -- user_roles check
auth_ext.has_platform_capability(cap)
auth_ext.is_org_member(org_id)      -- any active membership
auth_ext.org_member_role(org_id)    -- owner | manager | recruiter
auth_ext.can_manage_org(org_id)     -- owner or manager
auth_ext.can_schedule_org(org_id)   -- owner, manager, recruiter
auth_ext.is_conversation_member(conv_id)
auth_ext.is_booking_party(booking_id)
```

All helpers:
- Set `search_path = public, auth_ext`
- Check `is_active_user()` first
- Are unit-tested via RLS test suite

---

## Policy Patterns

### Pattern A: Self-Ownership

**Tables:** `profiles` (private fields), `professional_profiles`, `notification_preferences`, `availability_*`

```sql
USING (user_id = auth.uid() AND auth_ext.is_active_user())
```

### Pattern B: Organization Membership

**Tables:** `organizations`, `organization_locations`, `jobs`, `shifts` (org write)

```sql
USING (auth_ext.can_manage_org(organization_id))
-- or can_schedule_org for recruiter-limited writes
```

### Pattern C: Public Read / Restricted Write

**Tables:** Published jobs/shifts via view `organization_searchable_shifts`

```sql
-- SELECT: status = 'published' AND auth_ext.is_active_user()
-- INSERT/UPDATE: org members only
```

### Pattern D: Party-Based Access

**Tables:** `bookings`, `applications`, `invitations`

```sql
USING (
  professional_id IN (SELECT id FROM professional_profiles WHERE user_id = auth.uid())
  OR auth_ext.is_org_member(organization_id)
  OR auth_ext.has_platform_capability('marketplace_moderation')
)
```

### Pattern E: Credential Privacy

**Tables:** `credentials`, `credential_documents`

| Actor | Access |
|-------|--------|
| Owner professional | Full CRUD on own (draft/submitted); read when approved |
| Compliance reviewer | Read submitted+ ; update review status via RPC |
| Organization | **No direct document access** — status via join view only |
| Platform admin | Capability-gated |

### Pattern F: Messaging

**Tables:** `conversations`, `conversation_members`, `messages`

```sql
USING (auth_ext.is_conversation_member(conversation_id))
```

Insert messages: member + active + not suspended.

### Pattern G: Admin Read-Only

**Tables:** `audit_logs`

```sql
USING (auth_ext.has_platform_capability('audit_access'))
```

No INSERT/UPDATE/DELETE for authenticated users — triggers + service role only.

### Pattern H: Subscription Isolation

**Tables:** `subscriptions`, `stripe_events`

```sql
-- subscriptions: org owner OR finance capability
-- stripe_events: finance capability OR service role only (no client SELECT)
```

---

## RLS Policy Matrix (Summary)

| Table | Anon | Professional | Org Member | Org Owner | Reviewer | Admin |
|-------|------|--------------|------------|-----------|----------|-------|
| profiles | ✗ | Self | Self | Self | Self | Capability |
| professional_profiles | ✗ | Self | Public view | Public view | ✗ | Capability |
| organizations | ✗ | ✗ | Member orgs | Own orgs | ✗ | Capability |
| credentials | ✗ | Self | ✗ | ✗ | Queue | Capability |
| credential_documents | ✗ | Self | ✗ | ✗ | Review | Capability |
| jobs/shifts | ✗ | Published read | Org CRUD | Org CRUD | ✗ | Moderate |
| applications | ✗ | Own | Org shifts | Org shifts | ✗ | Capability |
| bookings | ✗ | Own | Org | Org | ✗ | Capability |
| messages | ✗ | Member convos | Member convos | Member convos | ✗ | Support cap |
| notifications | ✗ | Own | Own | Own | Own | ✗ |
| subscriptions | ✗ | ✗ | ✗ | Own org | ✗ | Finance |
| audit_logs | ✗ | ✗ | ✗ | ✗ | Read* | Audit cap |

---

## Anonymous Access

- **No anonymous access** to authenticated tables.
- Public marketing pages served by WeWeb static content — not Supabase queries.
- Optional: anon read of aggregate stats via Edge Function with rate limit (future).

---

## Suspended & Deleted Accounts

RLS helper `is_active_user()` checks:

```sql
SELECT account_status = 'active'
FROM profiles WHERE id = auth.uid()
```

Statuses blocking access:
- `suspended` — read-only own profile for appeal (configurable)
- `deactivated` — no access
- `pending_deletion` — no access except export request status

Supabase Auth ban/sync via Edge Function on suspension.

---

## SECURITY DEFINER RPCs

Privileged operations bypass direct table writes:

| RPC | Caller | Purpose |
|-----|--------|---------|
| `confirm_booking(...)` | Org scheduler+ | Atomic booking with locks |
| `submit_credential(...)` | Professional | State transition + audit |
| `review_credential(...)` | Reviewer | Approve/reject + audit |
| `search_professionals(...)` | Org member | Filtered search |
| `search_shifts(...)` | Professional | Filtered opportunities |
| `create_checkout_session(...)` | Edge Function | Stripe session |
| `request_data_export(...)` | Self | GDPR export job |

Each RPC:
1. Validates caller role internally
2. Uses explicit transactions
3. Writes audit log entry

---

## Storage RLS (Supabase Storage)

| Bucket | Access |
|--------|--------|
| `credential-documents` | Private; upload via signed policy; download via Edge Function |
| `message-attachments` | Private; conversation members |
| `org-logos` | Public read; org owner write |
| `profile-images` | Public read for approved; owner write |

Storage policies mirror PostgreSQL membership — path prefix includes `{user_id}` or `{org_id}`.

---

## Testing Strategy

Automated tests in `supabase/tests/rls/` simulate JWT contexts:

| Persona | Test File |
|---------|-----------|
| Anonymous | `001_anon_access.test.sql` |
| Professional | `002_professional.test.sql` |
| Org owner | `003_org_owner.test.sql` |
| Org manager | `004_org_manager.test.sql` |
| Unauthorized org user | `005_cross_org_denied.test.sql` |
| Compliance reviewer | `006_reviewer.test.sql` |
| Platform admin | `007_platform_admin.test.sql` |

Each test:
- Sets `request.jwt.claims` (via pgTAP or supabase test helpers)
- Asserts allowed SELECT/INSERT/UPDATE counts
- Asserts denied operations raise insufficient privilege or return zero rows

Run in CI on every migration PR.

---

## Rollout Plan

| Phase | RLS Coverage |
|-------|--------------|
| Phase 1 | profiles, roles, orgs, members, credentials structure |
| Phase 2 | jobs, shifts, applications, bookings, availability |
| Phase 3 | messaging, notifications, subscriptions |
| Phase 4 | audit_logs, admin tables, support_cases |

Policies added in same migration as tables — never deploy tables without RLS.

---

## Anti-Patterns (Prohibited)

- RLS disabled "temporarily" in production
- Broad `USING (true)` on sensitive tables
- Trusting `current_setting('request.jwt.claims')` role without DB lookup
- Client-side service role key
- WeWeb hiding buttons as sole access control
