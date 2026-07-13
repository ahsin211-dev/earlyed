# 03 — Role & Permission Matrix

Roles are split into **platform-scoped roles** (stored in `user_roles`) and
**organization-scoped roles** (stored in `organization_members.role`). A single person may
hold several roles (e.g. a professional who is also an org owner). Roles are **never**
read from the JWT or the client — they are read from these tables inside RLS policies and
Edge Functions.

## Role catalogue

| # | Role (spec) | Scope | Enum value | Where stored |
|---|-------------|-------|-----------|--------------|
| 1 | Childcare Professional / Educator | Platform | `professional` | `user_roles` |
| 2 | Organization Owner | Organization | `owner` | `organization_members` |
| 3 | Organization Manager | Organization | `manager` | `organization_members` |
| 4 | Recruiter / Scheduler | Organization | `recruiter` | `organization_members` |
| 5 | Platform Administrator | Platform | `platform_admin` | `user_roles` |
| 6 | Verification / Compliance Reviewer | Platform | `compliance_reviewer` | `user_roles` |
| 7 | Finance / Support Administrator | Platform | `finance_support_admin` | `user_roles` |

`anonymous` (no session) is also modelled: it may read only whitelisted public profile
fields and published job listings.

## Organization role capabilities (least privilege)

| Capability | owner | manager | recruiter |
|-----------|:-----:|:-------:|:---------:|
| View org profile & members | ✅ | ✅ | ✅ |
| Edit org profile | ✅ | ✅ | ❌ |
| Invite / remove members | ✅ | ✅ (not owners) | ❌ |
| Change member roles | ✅ | ❌ | ❌ |
| Manage billing / subscription | ✅ | ❌ | ❌ |
| Create / edit / publish jobs & shifts | ✅ | ✅ | ✅ |
| Cancel jobs & shifts | ✅ | ✅ | ✅ |
| Send invitations to professionals | ✅ | ✅ | ✅ |
| Accept applications / confirm bookings | ✅ | ✅ | ✅ |
| View org bookings & calendar | ✅ | ✅ | ✅ |
| Delete organization | ✅ | ❌ | ❌ |
| Search approved professionals | ✅ | ✅ | ✅ |

## Platform role capabilities

| Capability | professional | platform_admin | compliance_reviewer | finance_support_admin |
|-----------|:-----------:|:--------------:|:-------------------:|:---------------------:|
| Own professional profile CRUD | ✅ | ❌ | ❌ | ❌ |
| Upload own credentials | ✅ | ❌ | ❌ | ❌ |
| Apply to jobs / accept invitations | ✅ | ❌ | ❌ | ❌ |
| Manage own availability | ✅ | ❌ | ❌ | ❌ |
| Review credential submissions | ❌ | ✅ | ✅ | ❌ |
| Approve / reject credentials | ❌ | ✅ | ✅ | ❌ |
| Download credential documents | own only | ✅ (audited) | ✅ (audited) | ❌ |
| Verify organizations | ❌ | ✅ | ✅ | ❌ |
| Suspend / deactivate accounts | ❌ | ✅ | ❌ | limited (support) |
| Manage platform roles | ❌ | ✅ | ❌ | ❌ |
| Moderate jobs / messaging (where legal) | ❌ | ✅ | ❌ | ❌ |
| View all subscriptions / payments | ❌ | ✅ | ❌ | ✅ |
| Issue refunds / handle billing disputes | ❌ | limited | ❌ | ✅ |
| View audit logs | ❌ | ✅ | scoped to credential/verification | scoped to billing |
| Data export (platform-wide) | own only | ✅ | ❌ | ✅ (billing) |
| Handle support cases | ❌ | ✅ | ❌ | ✅ |
| Platform configuration | ❌ | ✅ | ❌ | ❌ |

Legend: ✅ allowed, ❌ denied, "limited"/"scoped" = allowed within a documented boundary
enforced by RLS + Edge Function checks.

## Enforcement mechanisms per capability class

| Capability class | Primary enforcement | Secondary |
|------------------|--------------------|-----------|
| Read own data | RLS `USING` predicate | — |
| Read tenant data | RLS via `app.is_org_member()` | — |
| Privileged write (booking, role change, verify, billing, suspend) | Edge Function (server-side re-check) | RLS still restricts direct writes; DB constraints |
| Public read | RLS on a whitelisted view exposing only public fields | — |
| Cross-tenant admin read | RLS via `app.is_platform_admin()` / role-scoped predicate | Audit log on access |

## Key rules

- **No privilege escalation via client.** `user_roles` and `organization_members.role`
  are writable only through Edge Functions / admin-only RLS policies, never by the subject.
- **Suspension.** A suspended/deactivated account (`profiles.status <> 'active'`) fails
  the `app.is_active_user()` check used across privileged policies, losing all privileged
  access while keeping read access to its own basic record for reactivation flows.
- **Separation of admin duties.** `platform_admin`, `compliance_reviewer`, and
  `finance_support_admin` are distinct; not every admin sees everything. Finance admins do
  not see credential documents; compliance reviewers do not see full billing data.
