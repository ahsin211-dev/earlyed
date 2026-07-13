# 3. Role and Permission Matrix

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Role Definitions

| ID | Role | Scope | Description |
|----|------|-------|-------------|
| R1 | `professional` | Platform | Childcare professional / educator seeking work |
| R2 | `org_owner` | Organization | Legal/billing owner of an organization |
| R3 | `org_manager` | Organization | Day-to-day operations manager |
| R4 | `org_scheduler` | Organization | Recruiter / scheduler; jobs and bookings |
| R5 | `platform_admin` | Platform | Full platform administration |
| R6 | `compliance_reviewer` | Platform | Credential and verification review |
| R7 | `finance_admin` | Platform | Billing, subscriptions, payment issues |

### Role Assignment Rules

- A user may hold **one platform role** (`professional` OR none) plus **zero or more organization roles** (scoped to `organization_id`)
- Platform admin roles (R5–R7) are mutually exclusive with organization roles on the same account (recommended; enforce via onboarding UX)
- Organization roles are scoped: `organization_members.role` + `organization_members.organization_id`
- All roles stored in `user_roles` (platform) and `organization_members` (org-scoped)
- **Never trust client-provided roles** — always resolve from database via `auth.uid()`

## Permission Legend

| Symbol | Meaning |
|--------|---------|
| ✅ | Full access (CRUD as applicable) |
| 👁 | Read only |
| ✏️ | Create/update (no delete) |
| 🔒 | No access |
| ⚡ | Via Edge Function / stored procedure only |
| 🛡 | Admin-restricted subset |

## Matrix: Authentication & Account

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| Register / login | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| View own profile | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Update own profile | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Request account deletion | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Suspend other users | 🔒 | 🔒 | 🔒 | 🔒 | ✅ | 🔒 | 🔒 |
| View audit logs | 🔒 | 🔒 | 🔒 | 🔒 | 🛡 | 👁 cred only | 👁 billing |
| Manage platform roles | 🔒 | 🔒 | 🔒 | 🔒 | ✅ | 🔒 | 🔒 |

## Matrix: Professional Profile

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| Edit own professional profile | ✅ | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| View public professional fields | 👁 | 👁 | 👁 | 👁 | 👁 | 👁 | 👁 |
| View private professional fields | Own only | 🔒 | 🔒 | 🔒 | 🛡 | 👁 verify | 🔒 |
| Set field visibility | ✅ | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| Search professionals | 🔒 | ✅ | ✅ | ✅ | ✅ | 👁 | 🔒 |

## Matrix: Organization

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| Create organization | 🔒 | ⚡ | 🔒 | 🔒 | ✅ | 🔒 | 🔒 |
| Edit org profile | 🔒 | ✅ | ✏️ | 👁 | 🛡 | 👁 | 👁 billing |
| Manage team members | 🔒 | ✅ | ✏️ | 🔒 | 🛡 | 🔒 | 🔒 |
| Manage org locations | 🔒 | ✅ | ✅ | 👁 | 🛡 | 🔒 | 🔒 |
| View org verification status | 🔒 | ✅ | ✅ | 👁 | ✅ | ✅ | 🔒 |

## Matrix: Credentials & Verification

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| Upload own credentials | ✅ | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| View own credential documents | ✅ | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| Download credential file | ⚡ signed URL | 🔒 | 🔒 | 🔒 | 🛡 | ⚡ signed URL | 🔒 |
| Submit for review | ✅ | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| Review / approve / reject | 🔒 | 🔒 | 🔒 | 🔒 | 🛡 | ✅ | 🔒 |
| View verification queue | 🔒 | 🔒 | 🔒 | 🔒 | ✅ | ✅ | 🔒 |
| View credential expiry (org context) | 🔒 | 👁 booked staff | 👁 | 👁 | ✅ | ✅ | 🔒 |

## Matrix: Jobs, Shifts & Search

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| Create/edit jobs & shifts | 🔒 | ✅ | ✅ | ✅ | 🛡 | 🔒 | 🔒 |
| Publish jobs & shifts | 🔒 | ✅ | ✅ | ✅ | 🛡 | 🔒 | 🔒 |
| Search opportunities | ✅ | 🔒 | 🔒 | 🔒 | ✅ | 🔒 | 🔒 |
| Search professionals | 🔒 | ✅ | ✅ | ✅ | ✅ | 👁 | 🔒 |
| Save searches | ✅ | ✅ | ✅ | ✅ | 🔒 | 🔒 | 🔒 |
| Moderate job posts | 🔒 | 🔒 | 🔒 | 🔒 | ✅ | 🔒 | 🔒 |

## Matrix: Applications & Bookings

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| Apply to shift/job | ✅ | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| Withdraw application | ✅ | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| Invite professional | 🔒 | ✅ | ✅ | ✅ | 🔒 | 🔒 | 🔒 |
| Accept/reject application | 🔒 | ✅ | ✅ | ✅ | 🔒 | 🔒 | 🔒 |
| Confirm booking | 🔒 | ⚡ | ⚡ | ⚡ | 🛡 | 🔒 | 🔒 |
| Cancel booking | Own + org | ✅ | ✅ | ✅ | 🛡 | 🔒 | 🔒 |
| View bookings | Own | Org | Org | Org | ✅ | 🔒 | 👁 |

## Matrix: Availability & Scheduling

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| Manage own availability | ✅ | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 | 🔒 |
| View prof availability (authorized) | 🔒 | 👁 applicants | 👁 | 👁 | 🛡 | 🔒 | 🔒 |
| View org calendar | 🔒 | ✅ | ✅ | ✅ | 👁 | 🔒 | 🔒 |
| Detect conflicts | System | System | System | System | System | 🔒 | 🔒 |

## Matrix: Messaging

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| Start conversation (authorized) | ✅ | ✅ | ✅ | ✅ | ✅ support | 🔒 | 🔒 |
| Read messages in conversation | Participants | Participants | Participants | Participants | 🛡 support | 🔒 | 🔒 |
| Send messages | Participants | Participants | Participants | Participants | Support | 🔒 | 🔒 |
| Attach files | ⚡ | ⚡ | ⚡ | ⚡ | ⚡ | 🔒 | 🔒 |
| Moderate messages | 🔒 | 🔒 | 🔒 | 🔒 | 🛡 legal | 🔒 | 🔒 |

## Matrix: Notifications

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| View own notifications | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Manage notification preferences | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| View delivery logs | 🔒 | 🔒 | 🔒 | 🔒 | ✅ | 🔒 | 👁 |

## Matrix: Subscriptions & Billing

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| View org subscription | 🔒 | ✅ | 👁 | 🔒 | ✅ | 🔒 | ✅ |
| Start Checkout / Portal | 🔒 | ⚡ | 🔒 | 🔒 | 🔒 | 🔒 | ⚡ |
| Upgrade/downgrade plan | 🔒 | ⚡ | 🔒 | 🔒 | 🔒 | 🔒 | ⚡ |
| View invoices | 🔒 | ✅ | 🔒 | 🔒 | 👁 | 🔒 | ✅ |
| Feature gating enforcement | System | System | System | System | Bypass | System | Bypass |

## Matrix: Administration & Reporting

| Permission | R1 Prof | R2 Owner | R3 Manager | R4 Scheduler | R5 Admin | R6 Reviewer | R7 Finance |
|------------|---------|----------|------------|--------------|----------|-------------|------------|
| Platform user management | 🔒 | 🔒 | 🔒 | 🔒 | ✅ | 🔒 | 🔒 |
| Org management (all orgs) | 🔒 | Own | Own | Own | ✅ | 🔒 | 👁 |
| Credential review queue | 🔒 | 🔒 | 🔒 | 🔒 | ✅ | ✅ | 🔒 |
| Platform reports | 🔒 | Org only | Org only | Org only | ✅ | 👁 compliance | 👁 revenue |
| Data export (users) | Own | Org | 🔒 | 🔒 | ✅ | 🔒 | 🔒 |
| Support cases | Own | Own | Own | Own | ✅ | 🔒 | 👁 billing |
| Platform configuration | 🔒 | 🔒 | 🔒 | 🔒 | 🛡 | 🔒 | 🔒 |

## Enforcement Layers

| Layer | Mechanism | Example |
|-------|-----------|---------|
| 1. Database RLS | `auth.uid()` policies | Professional reads only own credentials |
| 2. Constraints | CHECK, UNIQUE, EXCLUDE | No duplicate applications |
| 3. Stored procedures | Security definer with validation | `create_booking_secure()` |
| 4. Edge Functions | JWT validation + business rules | Stripe webhook, signed URLs |
| 5. Storage policies | `storage.objects` RLS | Credential bucket private |
| 6. WeWeb UI | Display only (not security) | Hide nav items for UX only |

## Helper Functions (PostgreSQL)

These functions centralize role checks for RLS policies:

```sql
-- Platform roles
has_platform_role(role app_role) → boolean
is_platform_admin() → boolean
is_compliance_reviewer() → boolean
is_finance_admin() → boolean

-- Organization roles (scoped)
has_org_role(org_id uuid, role org_role) → boolean
is_org_member(org_id uuid) → boolean
get_user_org_ids() → setof uuid

-- Account state
is_account_active() → boolean  -- not suspended, not deleted
is_professional_verified(user_id uuid) → boolean
org_has_active_subscription(org_id uuid) → boolean
```

## Suspended / Deactivated Account Behavior

| State | Login | Read own data | Marketplace actions | Messaging |
|-------|-------|---------------|---------------------|-----------|
| Active | ✅ | ✅ | ✅ | ✅ |
| Suspended | ✅ (limited) | 👁 own only | 🔒 | 🔒 |
| Deactivated (soft) | 🔒 | 🔒 | 🔒 | 🔒 |
| Deleted (pending) | 🔒 | Export only | 🔒 | 🔒 |

Enforced via `profiles.account_status` checked in all RLS policies and Edge Functions.

## Open Questions for Business Review

1. Can `org_manager` invite new team members, or only `org_owner`?
2. Should `compliance_reviewer` see full professional PII or only credential metadata?
3. Is `org_scheduler` allowed to view pay rates for all professionals or only applicants?
4. Should professionals message organizations before applying?
5. Feature gating: which features require which subscription tier? (see Stripe doc)
