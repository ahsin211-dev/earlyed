# Row-Level Security (RLS) Strategy

## Principles

1. Enable RLS on every user-sensitive table.
2. Default deny; grant by explicit policy.
3. Never trust client-provided role/org IDs.
4. Resolve effective access from trusted server-side helpers:
   - `auth.uid()`
   - role membership tables
   - suspension/deletion status

## Foundation helper patterns

- `is_authenticated()` -> user has valid session.
- `is_active_profile(uid)` -> profile exists, not suspended/deactivated/deleted.
- `has_platform_role(uid, role)` -> platform-level roles (admin/reviewer/finance).
- `has_org_role(uid, organization_id, role)` -> org member roles.
- `is_conversation_member(uid, conversation_id)` -> secure messaging access.

## Table policy matrix (initial)

| Table | Select | Insert | Update | Delete |
|---|---|---|---|---|
| profiles | own row + admins | self-onboarding flow | own editable fields + admins | admin-controlled soft delete only |
| user_roles | self read minimal + admins | admin only | admin only | admin only |
| professional_profiles | own full, org/public restricted projection, admins | self or admin support | own + admins | admin only |
| organizations | members + admins | owner creation flow + admins | owner/manager/admin (scoped) | admin only (or retention-safe archive) |
| organization_members | same org members + admins | org owner/admin | org owner/admin | org owner/admin |
| organization_locations | org members + admins | owner/manager/admin | owner/manager/admin | owner/manager/admin |
| credentials | owner + reviewers + authorized org context + admins | owner | owner (limited status changes) + reviewer/admin transitions | retention workflow only |
| credential_documents | owner + reviewers + authorized org context + admins | owner/reviewer process | restricted metadata updates | retention workflow only |
| verification_reviews | reviewer/admin + credential owner (read) | reviewer/admin | reviewer/admin | admin only |
| jobs/shifts/job_requirements | org members, eligible pros (published), admins | org owner/manager/recruiter/admin | same scoped roles | scoped roles/admin |
| applications/invitations | involved professional, involved org members, admins | professional apply / org invite | involved org + pro status transitions via function | no hard delete (status transition) |
| bookings | involved pro + involved org + admins | server-side function only | state transitions via function | no hard delete |
| availability_rules/exceptions | owner + admins | owner | owner | owner/admin |
| conversations/conversation_members/messages | participants + admins (policy-bound) | participant creation via function | participants own outbound edits within timebox | participants/admin policy |
| message_attachments | conversation participants | participant upload flow | participant/admin scoped | participant/admin scoped |
| notifications/preferences | owner + admins | system + owner prefs | owner prefs/system notification state | owner/admin limited |
| subscriptions | owning org finance-authorized + admins | webhook/function only | webhook/function only | no delete |
| stripe_events | finance admin/platform admin only | webhook/function only | function only | no delete |
| audit_logs | authorized admins only | system function only | no update | no delete |
| deletion_requests/data_exports | requester + admins | requester/system | system/admin transitions | no hard delete |
| reports | org members for org-scoped; admins for platform-scoped | system | system/admin | admin only |
| support_cases | requester, assigned support, admins | authenticated users | requester/assigned/admin scoped | retention policy only |

## Suspended/deactivated/deleted safeguards

- Add global policy predicate requiring `is_active_profile(auth.uid())` for privileged writes.
- Suspended users:
  - blocked from creating/modifying jobs, shifts, bookings, messages, credential updates.
  - can optionally retain read-only access to own historical records (policy configurable).
- Deleted accounts:
  - session invalidation + deny all non-admin access.

## Public data exposure pattern

- Never expose raw private profile table for discovery.
- Provide `public_professional_cards` view containing approved fields only.
- Use security-invoker or security-definer carefully with strict filters.

## Validation and testing requirements

- SQL tests for allowed and denied paths:
  - anonymous
  - professional user
  - organization owner
  - organization manager
  - unauthorized organization user
  - compliance reviewer
  - platform administrator
- Add regression tests for cross-organization data access attempts.
