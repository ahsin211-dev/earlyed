# Role and Permission Matrix (Initial)

## Roles

- **PRO**: Childcare Professional / Educator
- **ORG_OWNER**: Organization Owner
- **ORG_MANAGER**: Organization Manager
- **RECRUITER**: Recruiter / Scheduler
- **PLATFORM_ADMIN**: Platform Administrator
- **COMPLIANCE_REVIEWER**: Verification / Compliance Reviewer
- **FINANCE_SUPPORT_ADMIN**: Finance / Support Administrator

## Permission model notes

- Permissions are enforced in PostgreSQL RLS + function checks.
- UI visibility in WeWeb is convenience-only and never sole enforcement.
- Suspended accounts lose privileged write access immediately.

## Domain permissions (v1)

| Domain action | PRO | ORG_OWNER | ORG_MANAGER | RECRUITER | PLATFORM_ADMIN | COMPLIANCE_REVIEWER | FINANCE_SUPPORT_ADMIN |
|---|---:|---:|---:|---:|---:|---:|---:|
| Read own profile private fields | Y | Y (own user profile) | Y (own user profile) | Y (own user profile) | Y | Y | Y |
| Update own profile | Y | Y | Y | Y | Y | Y | Y |
| Read professional public profile cards | Y | Y | Y | Y | Y | Y | Y |
| Read professional private credentials | Own only | Limited (org-linked context) | Limited (org-linked context) | Limited (org-linked context) | Y | Y | N |
| Upload credential documents | Y | N | N | N | Y (admin support context) | N | N |
| Submit credential for review | Y | N | N | N | Y | N | N |
| Approve/reject credential | N | N | N | N | Y | Y | N |
| Create organization | N | Y | N | N | Y | N | N |
| Manage organization members | N | Y | Y (bounded) | N | Y | N | N |
| Configure organization billing profile | N | Y | N | N | Y | N | Y |
| Create/edit/publish jobs and shifts | N | Y | Y | Y | Y | N | N |
| Invite candidate directly | N | Y | Y | Y | Y | N | N |
| Apply to jobs/shifts | Y | N | N | N | N | N | N |
| Approve/decline applications | N | Y | Y | Y | Y | N | N |
| Confirm/cancel booking | Own acceptance/cancel | Y | Y | Y | Y | N | Limited (support-assisted) |
| View booking details | Own | Own org only | Own org only | Own org only | Y | Limited (verification context) | Limited (support/finance context) |
| Send/read messages in joined conversations | Y | Y | Y | Y | Y (policy-bound) | N by default | Support-only conversations |
| View audit logs | N | N | N | N | Scoped Y | Scoped Y | Scoped Y |
| Suspend/deactivate account | N | N | N | N | Y | N | Limited (support process) |
| Export personal data | Own export | Own user export | Own user export | Own user export | Y | N | Support-assisted |
| Export organization data | N | Y | Y (if delegated) | N | Y | N | Y (finance subsets) |

## High-risk permission controls

1. **Role assignment**: only platform admins (and limited org-owner delegation for tenant roles).
2. **Credential access**: only owner + authorized reviewers + organization members with justified booking/application context.
3. **Billing state**: always sourced from Stripe webhooks and restricted finance/admin views.
4. **Audit logs**: immutable append-only, no user self-delete.

## Pending policy decisions

1. Should ORG_MANAGER be allowed to modify subscription plans?
2. Should FINANCE_SUPPORT_ADMIN view message metadata only or full content in support investigations?
3. Should COMPLIANCE_REVIEWER access be global or region-scoped?
