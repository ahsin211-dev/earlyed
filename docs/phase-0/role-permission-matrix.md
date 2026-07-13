# Role and Permission Matrix

## Role model

EarlyEd should use a layered role model:

1. **Account status** on `profiles`: active, pending_email_verification,
   suspended, deactivated, deletion_requested, deleted.
2. **Platform roles** in `user_roles`: professional, platform_admin,
   compliance_reviewer, finance_admin, support_admin.
3. **Organization memberships** in `organization_members`: owner, manager,
   recruiter, scheduler, billing_admin, viewer.
4. **Resource-specific assignments** where needed: credential review assignment,
   support case assignment, conversation membership.

Authorization must combine role, organization membership, account status, and
resource relationship. Client-provided roles are never trusted.

## Core role definitions

| Role | Description | Primary workspace |
| --- | --- | --- |
| Childcare Professional / Educator | Individual seeking jobs, shifts, credential verification, and bookings | Professional portal |
| Organization Owner | Legal/commercial owner for an organization account | Organization dashboard and billing |
| Organization Manager | Operational manager for locations, teams, compliance, and reports | Organization dashboard |
| Recruiter or Scheduler | User who posts roles/shifts and manages applications/bookings | Organization jobs and scheduling |
| Platform Administrator | Internal super-admin with controlled access to platform operations | Admin console |
| Verification or Compliance Reviewer | Internal reviewer who approves/rejects credentials and organization verification | Compliance queue |
| Finance or Support Administrator | Internal finance/support user with limited billing, support, and account access | Admin support console |

## Permission matrix

Legend:

- **Own**: records owned by the authenticated user.
- **Org**: records belonging to an organization where the user has the required
  membership.
- **Assigned**: records explicitly assigned to the reviewer/admin.
- **Admin-scoped**: allowed only to platform/admin roles with active accounts and
  audit logging.

| Capability | Professional | Org Owner | Org Manager | Recruiter/Scheduler | Compliance Reviewer | Finance/Support Admin | Platform Admin |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Register/login/logout/reset password | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Update own basic profile | Own | Own | Own | Own | Own | Own | Own |
| Manage professional private profile | Own | No | No | No | Assigned read only if needed | Support-scoped read only | Admin-scoped |
| Publish professional public profile fields | Own approved fields | No | No | No | Can approve verification metadata | No | Admin-scoped |
| Upload credential documents | Own | No | No | No | No | No | Admin-scoped for support only |
| View credential documents | Own | Only approved public verification result, not private files | Same | Same | Assigned/reviewer queue | Support-scoped metadata only | Admin-scoped with audit |
| Approve/reject credentials | No | No | No | No | Assigned | No | Yes |
| Create organization | Request/claim flow only | Yes | No | No | No | Support-assisted | Yes |
| Update organization profile | No | Org | Org limited | No | Verification metadata only | Support-scoped | Admin-scoped |
| Manage organization team | No | Org | Org limited, cannot remove owner or grant owner | No | No | Support-assisted | Admin-scoped |
| Manage billing/subscription | No | Org | No unless billing_admin | No unless billing_admin | No | Finance-scoped | Admin-scoped |
| Create/update jobs and shifts | No | Org | Org | Org | No | Support-assisted | Admin-scoped |
| Publish/cancel jobs and shifts | No | Org | Org | Org if permitted | Moderation only | Support-assisted | Admin-scoped |
| Search professionals | No | Org, approved public fields only | Org | Org | No | Support-scoped | Admin-scoped |
| Search opportunities | Yes | No | No | No | No | No | Admin-scoped |
| Apply to jobs/shifts | Own | No | No | No | No | No | No |
| Invite candidates | No | Org | Org | Org | No | No | Admin-scoped |
| Confirm bookings | Own acceptance | Org | Org | Org | No | Support-assisted | Admin-scoped |
| Cancel bookings | Own within policy | Org within policy | Org within policy | Org within policy | No | Support-assisted | Admin-scoped |
| Override booking disputes/status | No | No | No | No | No | Support-scoped | Admin-scoped |
| Manage availability | Own | No | No | No | No | No | Admin-scoped support only |
| View organization calendar | Bookings involving self | Org | Org | Org | No | Support-scoped | Admin-scoped |
| Send messages | Conversations where member | Conversations where member | Conversations where member | Conversations where member | Assigned/reviewer conversations | Support conversations | Admin conversations |
| View message attachments | Conversation member, authorized attachment | Conversation member | Conversation member | Conversation member | Assigned | Support-scoped | Admin-scoped where legally permitted |
| Manage notification preferences | Own | Own | Own | Own | Own | Own | Own |
| View audit logs | Own security events if exposed later | Org activity summary only | Org activity summary only | No | Credential review actions | Support/finance scope | Admin-scoped |
| Export personal data | Own | Own | Own | Own | Own | Own | Admin-assisted |
| Export organization data | No | Org | Org if permitted | No | No | Support-assisted | Admin-scoped |
| Request account deletion | Own | Own | Own | Own | Own | Own | Admin-assisted |
| Suspend/deactivate accounts | No | No | No | No | No | Support-scoped if policy allows | Admin-scoped |
| Configure platform settings | No | No | No | No | No | No | Admin-scoped |

## Separation of duties

- A compliance reviewer can approve credentials but cannot grant themselves
  platform admin rights.
- A finance admin can inspect subscription/payment issue records but cannot view
  private credential files unless separately authorized.
- A support admin can help users and organizations but cannot silently bypass
  booking constraints or subscription gates.
- A platform admin can perform privileged actions, but those actions must run
  through audited Edge Functions or database functions.
- Organization managers cannot remove the last organization owner or grant owner
  status without owner/admin approval.

## Account status enforcement

RLS and privileged functions must reject privileged access when:

- `profiles.account_status` is `suspended`, `deactivated`, `deleted`, or
  `deletion_requested` where policy requires lockout.
- Email verification is required and not completed.
- The role or organization membership is inactive, expired, or soft-deleted.
- The organization is suspended, unverified where verification is required, or
  lacks an active subscription for the feature.

## WeWeb navigation mapping

WeWeb may use this matrix to determine navigation and empty states:

- **Professional portal:** dashboard, profile, credentials, job search,
  applications, bookings/calendar, messages, notifications, settings.
- **Organization portal:** dashboard, organization profile, locations, team,
  search, jobs/shifts, applications, bookings/calendar, messages, reports,
  billing, settings.
- **Compliance console:** verification queue, credential review detail, renewal
  alerts, audit trail.
- **Admin console:** users, organizations, roles, moderation, booking oversight,
  support cases, reporting, subscriptions, audit logs, data exports, platform
  configuration.

These navigation rules are for UX only. RLS and server-side functions remain the
source of truth.

