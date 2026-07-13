# Role and Permission Matrix

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Role Definitions

| ID | Role | Scope | Primary Users |
|----|------|-------|---------------|
| R1 | **Professional / Educator** | Own profile, credentials, availability, applications | Childcare workers |
| R2 | **Organization Owner** | Full org control including billing and team | Centre owners, directors |
| R3 | **Organization Manager** | Operations minus billing ownership transfer | Centre managers |
| R4 | **Recruiter / Scheduler** | Jobs, shifts, search, bookings, messaging | HR, schedulers |
| R5 | **Platform Administrator** | Cross-tenant platform ops (scoped sub-roles) | EarlyEd internal |
| R6 | **Verification / Compliance Reviewer** | Credential review queue, verification actions | Compliance team |
| R7 | **Finance / Support Administrator** | Subscriptions, payment issues, support cases | Finance, support |

A user may hold **multiple roles** (e.g., Professional + Org Manager at another org). Authorization is evaluated per **context** (platform vs organization membership).

---

## Permission Legend

| Symbol | Meaning |
|--------|---------|
| ✓ | Allowed (enforced via RLS + backend) |
| ✓* | Allowed with conditions |
| ✗ | Denied |
| — | Not applicable |

---

## Matrix: Authentication & Account

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Register / login | ✓ | ✓ | ✓ | ✓ | ✓* | ✓* | ✓* |
| Verify own email | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Reset own password | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Enable MFA (future) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Accept terms / privacy | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Request account deletion | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Suspend any user | ✗ | ✗ | ✗ | ✗ | ✓* | ✗ | ✗ |
| View audit logs (own) | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |
| View audit logs (platform) | ✗ | ✗ | ✗ | ✗ | ✓* | ✓* | ✓* |

*Admin sub-roles restrict scope (see Admin Scoping below).

---

## Matrix: Professional Profile

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Create/edit own professional profile | ✓ | ✗ | ✗ | ✗ | ✓* | ✗ | ✗ |
| View own private profile fields | ✓ | ✗ | ✗ | ✗ | ✓* | ✗ | ✗ |
| View approved public profile (others) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Search professionals (filtered) | ✗ | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ |
| Export professional PII | ✗ | ✗ | ✗ | ✗ | ✓* | ✗ | ✗ |
| Set profile visibility preferences | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |

---

## Matrix: Organization

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Create organization | ✗ | ✓ | ✗ | ✗ | ✓* | ✗ | ✗ |
| Edit org profile | ✗ | ✓ | ✓* | ✗ | ✓* | ✗ | ✗ |
| Manage org locations | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| Invite / remove team members | ✗ | ✓ | ✓* | ✗ | ✓* | ✗ | ✗ |
| Assign org member roles | ✗ | ✓ | ✓* | ✗ | ✓* | ✗ | ✗ |
| View org billing / subscription | ✗ | ✓ | ✗ | ✗ | ✓* | ✗ | ✓ |
| Manage Stripe subscription | ✗ | ✓ | ✗ | ✗ | ✗ | ✗ | ✓ |
| View org private data (other orgs) | ✗ | ✗ | ✗ | ✗ | ✓* | ✗ | ✓* |

*Manager: no billing owner transfer, no delete org.

---

## Matrix: Credentials & Verification

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Upload own credentials | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |
| View own credential documents | ✓ | ✗ | ✗ | ✗ | ✓* | ✓ | ✗ |
| Download own documents | ✓ | ✗ | ✗ | ✗ | ✗ | ✓ | ✗ |
| View credential **status** (not files) for candidates | ✗ | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ |
| Approve / reject credentials | ✗ | ✗ | ✗ | ✗ | ✓* | ✓ | ✗ |
| Access verification queue | ✗ | ✗ | ✗ | ✗ | ✓* | ✓ | ✗ |
| View document audit trail | ✗ | ✗ | ✗ | ✗ | ✓* | ✓ | ✗ |

Organizations see **verification status summaries** only — not raw identity documents unless explicit consent workflow added later.

---

## Matrix: Jobs, Shifts & Applications

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Create / publish jobs & shifts | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| Pause / cancel postings | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| Search job opportunities | ✓ | ✗ | ✗ | ✗ | ✓ | ✗ | ✗ |
| Apply to job / shift | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |
| Invite professional to shift | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| Review applications | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| Moderate job postings | ✗ | ✗ | ✗ | ✗ | ✓ | ✗ | ✗ |

---

## Matrix: Bookings & Scheduling

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Manage own availability | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |
| View professional availability (authorized) | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| Confirm booking | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| Accept / decline invitation | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |
| Cancel booking (org side) | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| Cancel booking (professional) | ✓* | ✗ | ✗ | ✗ | ✓* | ✗ | ✗ |
| Mark completion / no-show | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| View org calendar | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✗ |
| Override booking conflicts | ✗ | ✗ | ✗ | ✗ | ✓* | ✗ | ✗ |

---

## Matrix: Messaging

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Message org ↔ professional (participant) | ✓* | ✓* | ✓* | ✓* | ✗ | ✗ | ✓* |
| Message platform support | ✓ | ✓ | ✓ | ✓ | ✗ | ✗ | ✓ |
| Read messages in conversation | ✓* | ✓* | ✓* | ✓* | ✓* | ✗ | ✓* |
| Attach files to messages | ✓* | ✓* | ✓* | ✓* | ✗ | ✗ | ✓* |
| Moderate / view all messages | ✗ | ✗ | ✗ | ✗ | ✓* | ✗ | ✓* |

*Only within conversations where user is a member.

---

## Matrix: Notifications

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Receive in-app notifications | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Configure notification preferences | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| View delivery logs (own) | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ |
| View delivery logs (platform) | ✗ | ✗ | ✗ | ✗ | ✓* | ✗ | ✓ |

---

## Matrix: Subscriptions & Billing

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Start Stripe Checkout | ✗ | ✓ | ✗ | ✗ | ✗ | ✗ | ✓ |
| Access Customer Portal | ✗ | ✓ | ✗ | ✗ | ✗ | ✗ | ✓ |
| View invoice history | ✗ | ✓ | ✗ | ✗ | ✓* | ✗ | ✓ |
| Feature gating bypass | ✗ | ✗ | ✗ | ✗ | ✓* | ✗ | ✓ |

Subscription state read from PostgreSQL synced by verified webhooks only.

---

## Matrix: Administration & Reporting

| Permission | R1 | R2 | R3 | R4 | R5 | R6 | R7 |
|------------|----|----|----|----|----|----|-----|
| Platform user management | ✗ | ✗ | ✗ | ✗ | ✓* | ✗ | ✗ |
| Org-level reports | ✗ | ✓ | ✓ | ✓ | ✓* | ✗ | ✓ |
| Platform-wide reports | ✗ | ✗ | ✗ | ✗ | ✓* | ✓* | ✓ |
| Data export (GDPR-style) | ✓ | ✓ | ✓ | ✓ | ✓* | ✗ | ✓ |
| Support case management | ✗ | ✓* | ✓* | ✗ | ✓* | ✗ | ✓ |
| Platform configuration | ✗ | ✗ | ✗ | ✗ | ✓* | ✗ | ✗ |

---

## Admin Sub-Role Scoping (R5)

Platform Administrator is not monolithic. Assign **admin capabilities** via `platform_admin_capabilities`:

| Capability | Description |
|------------|-------------|
| `user_management` | Suspend, role assignment |
| `org_management` | Verify orgs, moderate |
| `credential_oversight` | Re-open reviews, override |
| `marketplace_moderation` | Job/shift moderation |
| `billing_oversight` | Read subscription data |
| `audit_access` | Read audit logs |
| `support_messaging` | Join support threads |
| `system_config` | Feature flags, platform settings |
| `data_export` | Bulk export |

Compliance Reviewer (R6) maps to capability: `credential_review` only (+ queue read).

Finance Admin (R7) maps to: `billing_oversight`, `support_cases`, `subscription_support`.

---

## Enforcement Mapping

| Layer | Responsibility |
|-------|----------------|
| `user_roles` + `organization_members.role` | Role assignment data |
| PostgreSQL RLS | Row access by role + context |
| CHECK / UNIQUE / EXCLUSION constraints | Business invariants |
| SECURITY DEFINER functions | Atomic multi-step operations |
| Edge Functions | External integrations, rate limits |
| WeWeb | UX visibility only — mirrors allowed actions |

---

## Implementation Notes

1. **Never trust `role` from client payload** — derive from JWT + membership tables.
2. **Org context**: pass `organization_id` explicitly; verify membership in RLS.
3. **Suspended users**: RLS helper returns false for all privileged policies.
4. **Service role**: Edge Functions only; never exposed to WeWeb.

---

## Open Questions for Stakeholder Review

1. Can Organization Managers approve bookings without Owner approval?
2. Should Recruiters view pay rates set by Owners only?
3. Legal basis for admin message moderation — full read or metadata only?
4. Can professionals belong to multiple organizations simultaneously as employees?
