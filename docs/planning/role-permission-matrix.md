# Role and permission matrix

## 1. Role model

The platform uses two overlapping access scopes:

1. **Platform roles** stored in `user_roles`
2. **Organization-scoped roles** stored in `organization_members`

An authenticated user may hold:

- one primary marketplace persona as a professional and/or organization member
- zero or more platform-administration roles
- memberships in one or more organizations where business rules allow it

Permissions are derived server-side from database membership and account status.
The frontend may adapt navigation, but it does not grant access.

## 2. Core roles

| Role | Scope | Purpose |
| --- | --- | --- |
| Childcare Professional / Educator | Own account | Maintains profile, credentials, availability, applications, bookings, messages |
| Organization Owner | One organization | Controls organization identity, billing, team, jobs, bookings, and settings |
| Organization Manager | One organization | Operates approved organization resources except reserved owner and finance controls |
| Recruiter / Scheduler | One organization | Searches candidates, manages applications, invitations, shifts, and schedules |
| Platform Administrator | Platform-wide but scoped by admin policy | Runs operations, moderation, reporting, and platform configuration |
| Verification / Compliance Reviewer | Platform-wide reviewer scope | Reviews credentials and verification queues without unrestricted billing/system powers |
| Finance / Support Administrator | Platform-wide support or finance scope | Handles billing support, exports, support cases, limited account actions |

## 3. Permission levels used in the matrix

- **own**: only the user or records directly attached to that user
- **org**: records inside the active organization membership scope
- **limited**: restricted subset of actions or fields
- **review**: can read and adjudicate review workflows
- **admin**: elevated platform administration, still subject to policy
- **none**: no direct access

## 4. Capability matrix

| Capability | Professional | Org Owner | Org Manager | Recruiter / Scheduler | Platform Admin | Reviewer | Finance / Support |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Register and authenticate | own | own | own | own | own | own | own |
| View/update own account profile | own | own | own | own | admin | limited | limited |
| Accept terms/privacy and manage session security | own | own | own | own | admin | none | limited |
| Create/update professional profile | own | none | none | none | admin | review | limited |
| Control professional public field visibility | own | none | none | none | admin | review | none |
| Upload own credential documents | own | none | none | none | admin | review | none |
| Submit credential for review | own | none | none | none | admin | review | none |
| Review or approve credentials | none | none | none | none | admin | review | none |
| Create organization profile | none | org | none | none | admin | none | limited |
| Update organization settings | none | org | org | limited | admin | none | limited |
| Manage organization members and org roles | none | org | limited | none | admin | none | none |
| View billing and subscription | none | org | limited | none | admin | none | limited |
| Start checkout / manage billing portal | none | org | none | none | admin | none | limited |
| Search professionals | none | org | org | org | admin | review | limited |
| Search jobs and shifts | own | org | org | org | admin | none | none |
| Create draft jobs or shifts | none | org | org | org | admin | none | none |
| Publish, pause, cancel jobs or shifts | none | org | org | org | admin | none | none |
| Apply to jobs or shifts | own | none | none | none | admin | none | none |
| Invite professionals to jobs or shifts | none | org | org | org | admin | none | none |
| Approve or reject applications | none | org | org | org | admin | none | none |
| Confirm bookings | own accept or decline | org | org | org | admin | none | none |
| View bookings | own | org | org | org | admin | limited | limited |
| Manage recurring availability | own | none | none | none | admin | none | none |
| View availability for matching and scheduling | own | org if visible by rules | org if visible by rules | org if visible by rules | admin | none | none |
| Participate in direct conversations | own | org | org | org | admin if support thread member | none unless participant | support conversations only |
| View all message content | none | none | none | none | limited by legal policy | none | limited by support policy |
| Receive in-app notifications | own | own | own | own | own | own | own |
| Configure notification preferences | own | own | own | own | own | own | own |
| View audit logs | none | none | none | none | admin | limited review-related | limited finance/support-related |
| Suspend, deactivate, or delete accounts | none | none | none | none | admin | none | limited case-based |
| Export user or organization data | own exports | org exports | limited | none | admin | none | limited |
| Access platform reporting | none | limited org reports | limited org reports | limited schedule reports | admin | limited queue metrics | limited billing/support metrics |
| Configure platform settings | none | none | none | none | admin | none | none |

## 5. Enforcement rules by domain

| Domain | Enforcement source | Notes |
| --- | --- | --- |
| Authentication and session state | Supabase Auth + profile status checks | Suspended and deleted accounts lose privileged access in RLS and Edge Functions |
| Professional profile privacy | RLS + safe public view | Public search uses a view exposing approved fields only |
| Organization-scoped access | `organization_members` + RLS | Every org write must validate active membership and permission bundle |
| Credential review | RLS + reviewer queues + Edge Function download checks | Reviewers may inspect documents only when assigned review scopes permit it |
| Jobs, shifts, applications, bookings | RLS + transactional SQL functions | Status transitions and conflict prevention happen server-side |
| Billing | Edge Functions + webhook-verified subscription state | No frontend-provided billing status is trusted |
| Messaging | RLS on conversations and messages | Only participants can read or send messages; attachments remain private |
| Admin actions | platform role checks + audit logging | Admin actions should be granular, not a single unrestricted super-admin path |

## 6. Recommended organization permission bundles

Instead of hard-coding UI roles only, define organization permission bundles in
the database so policy checks can use clear capabilities.

### Organization owner bundle

- manage organization profile and settings
- manage members and role assignments
- manage jobs, shifts, applications, invitations, bookings
- view billing and subscription
- manage billing portal access
- initiate organization data export

### Organization manager bundle

- manage organization profile content
- manage jobs, shifts, applications, invitations, bookings
- view organization reporting
- limited member management if approved by owner

### Recruiter / scheduler bundle

- search professionals
- manage job, shift, application, invitation, and scheduling workflows
- no billing access
- no team role escalation

## 7. Sensitive actions that must always be server-authoritative

- role assignment and permission changes
- organization membership acceptance
- credential approval or rejection
- signed credential document access
- job or shift publication
- booking confirmation and cancellation
- subscription status changes
- data export issuance
- account suspension, deletion, and restoration

## 8. Open policy decisions to confirm

1. Can one person belong to multiple organizations as a scheduler or manager?
2. Can a professional also be an organization team member on the same account?
3. Should organization managers be allowed to view limited billing information?
4. Which admin roles may view message content, if any, and under what legal basis?
5. Are reviewers globally scoped or restricted by geography, credential type, or queue assignment?
