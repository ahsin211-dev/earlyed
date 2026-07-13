# 17 — Administrator User Guide

Audience: EarlyEd platform, compliance, and finance/support administrators. Admin access
is role-scoped ([role matrix](03-role-permission-matrix.md)); not every admin sees
everything.

## Admin roles at a glance
- **Platform Administrator** — user/org management, moderation, configuration, full audit.
- **Compliance Reviewer** — credential & organization verification queue; can view/
  download credential documents (audited); cannot see full billing.
- **Finance/Support Administrator** — subscriptions, payments, refunds/disputes, support
  cases; cannot view credential documents.

## Common tasks

### Verify a credential
1. Open **Verification Queue** (`/admin/verification`).
2. Select a submitted credential; open each document (a fresh signed URL is minted and the
   access is audit-logged).
3. Approve or reject with a reason. The professional is notified; status updates propagate
   to booking eligibility.

### Verify an organization
Open the org in **Organizations** → review registration details → set verification status.
Only verified orgs appear in public/discovery surfaces.

### Suspend or deactivate a user
Use **User Management** → *Suspend*. This calls the `admin-user-action` Edge Function which
sets `profiles.status`, revokes sessions, writes an audit entry, and immediately removes
privileged access (RLS `is_active_user` fails). Reactivation restores access.

### Manage platform roles
Grant/revoke roles via **Role Management** (platform admin only). Role changes are written
by the Edge Function and audit-logged; roles are never set from the client.

### Review billing issues (finance)
**Subscriptions & Payments** shows subscription status synced from Stripe webhooks and
flags `past_due`/failed payments. Use the Stripe dashboard for refunds; the platform state
follows verified webhooks only.

### Handle a data deletion request
**Deletion Requests** shows requests with their grace window and any legal hold. Confirm or
place on hold; the purge job runs at `scheduled_purge_at` per the
[deletion matrix](12-data-retention-deletion-matrix.md).

### Read audit logs
**Audit Log** is filterable by actor, action, and resource. Entries are immutable — no one,
including admins, can edit or delete them.

## Guardrails
- Every sensitive admin action is audit-logged with actor, resource, and timestamp.
- Admins cannot escalate their own role or tamper with audit logs.
- Credential document access by reviewers/admins is always audited.
