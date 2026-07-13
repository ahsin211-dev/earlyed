# WeWeb Page Inventory

**Source:** Google Stitch export  
**Date:** 2026-07-13

---

## Public

| Page | Route (proposed) | Phase | Roles |
|------|------------------|-------|-------|
| Landing | `/` | 1 | Public |
| Pricing | `/pricing` | 1 | Public |
| Login | `/auth/login` | 1 | Public |
| Register | `/auth/register` | 1 | Public |
| Verify Email | `/auth/verify` | 1 | Public |
| Reset Password | `/auth/reset` | 1 | Public |
| Terms | `/legal/terms` | 1 | Public |
| Privacy | `/legal/privacy` | 1 | Public |

---

## Professional (R1)

| Page | Route | Phase | Stitch Reference |
|------|-------|-------|------------------|
| Dashboard | `/pro/dashboard` | 1–2 | Professional Educator Dashboard |
| Profile | `/pro/profile` | 1 | Profile Status Card |
| Credentials | `/pro/credentials` | 1–4 | Document & Credential Center |
| Opportunities | `/pro/jobs` | 2 | Search filters |
| Applications | `/pro/applications` | 2 | — |
| Schedule | `/pro/schedule` | 2 | Booking & Scheduling |
| Availability | `/pro/availability` | 2 | Availability panel |
| Messages | `/pro/messages` | 3 | Secure Messaging |
| Notifications | `/pro/notifications` | 3 | — |
| Settings | `/pro/settings` | 1 | — |

---

## Organization (R2–R4)

| Page | Route | Phase | Stitch Reference |
|------|-------|-------|------------------|
| Executive Dashboard | `/org/dashboard` | 2 | Executive Portal |
| Organization Profile | `/org/profile` | 1 | — |
| Team | `/org/team` | 1 | — |
| Locations | `/org/locations` | 1 | — |
| Jobs | `/org/jobs` | 2 | — |
| Shifts | `/org/shifts` | 2 | — |
| Post Job/Shift | `/org/jobs/new` | 2 | — |
| Search Professionals | `/org/search` | 2 | — |
| Applications | `/org/applications` | 2 | — |
| Schedule | `/org/schedule` | 2 | Booking & Scheduling |
| Messages | `/org/messages` | 3 | Secure Messaging |
| Billing | `/org/billing` | 3 | — |
| Reports | `/org/reports` | 4 | Metric cards |
| Settings | `/org/settings` | 1 | — |

---

## Platform Admin (R5–R7)

| Page | Route | Phase | Stitch Reference |
|------|-------|-------|------------------|
| Platform Overview | `/admin/dashboard` | 1 shell, 4 | Enterprise Platform Overview |
| Users | `/admin/users` | 4 | User Management |
| Organizations | `/admin/organizations` | 4 | Regional table |
| Verification Queue | `/admin/verification` | 4 | Verification Queue Table |
| Jobs Moderation | `/admin/jobs` | 4 | — |
| Bookings | `/admin/bookings` | 4 | — |
| Subscriptions | `/admin/subscriptions` | 4 | Revenue KPI |
| Audit Logs | `/admin/audit` | 4 | Activity timeline |
| Support Cases | `/admin/support` | 4 | — |
| Platform Config | `/admin/config` | 4 | — |

---

## Compliance Reviewer (R6)

| Page | Route | Phase |
|------|-------|-------|
| Review Queue | `/review/queue` | 4 |
| Credential Detail | `/review/credentials/:id` | 4 |

May reuse admin verification views with capability scoping.

---

## Role-Based Redirects

After login:
- Professional → `/pro/dashboard`
- Org member → `/org/dashboard`
- Platform admin → `/admin/dashboard`
- Reviewer → `/review/queue`
- Multi-role → role picker or last-used context

Implemented via WeWeb workflow reading `user_roles` and `organization_members` — redirect only; access still enforced by RLS.
