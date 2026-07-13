# WeWeb Page & Component Inventory

Frontend built in WeWeb against the Supabase backend. **No authorization logic is enforced
in WeWeb** — role-aware navigation and conditional rendering are UX only; all access is
enforced by RLS + Edge Functions. Screens map to the approved Stitch mockups.

## Pages (from mockups + module coverage)

| Page | Route | Primary role(s) | Source screen |
|------|-------|-----------------|---------------|
| Landing / marketing | `/` | anonymous | "Enterprise Childcare Professional Platform" |
| Sign up / role onboarding | `/auth/*` | anonymous → all | (auth flows) |
| Educator dashboard | `/pro` | professional | "Professional Educator Dashboard" |
| Professional profile editor | `/pro/profile` | professional | profile completeness card |
| Document & credential center | `/pro/documents` | professional, reviewer | "Document & Credential Management" |
| Job/shift search & apply | `/pro/opportunities` | professional | search + job cards |
| Availability & schedule | `/pro/schedule` | professional | "Advanced Scheduling & Booking" |
| Organization executive portal | `/org` | owner, manager, recruiter | "Executive Command Center" |
| Org jobs & shifts management | `/org/jobs` | owner, manager, recruiter | job/shift cards |
| Candidate search & bookings | `/org/candidates` | owner, manager, recruiter | search + booking modal |
| Org calendar & scheduling | `/org/schedule` | owner, manager, recruiter | scheduling screen |
| Org billing & subscription | `/org/billing` | owner | (Stripe portal) |
| Org team management | `/org/team` | owner, manager | members list |
| Messaging | `/messages` | all authenticated | "Secure Communications" |
| Admin platform overview | `/admin` | platform_admin | "Enterprise Platform Overview" |
| Verification queue | `/admin/verification` | platform_admin, compliance_reviewer | "Verification Queue" |
| User & org management | `/admin/users`, `/admin/orgs` | platform_admin | admin console |
| Subscriptions & payments | `/admin/billing` | platform_admin, finance_support_admin | subscription overview |
| Audit log viewer | `/admin/audit` | platform_admin (scoped) | activity timeline |
| Support cases | `/admin/support` | platform_admin, finance_support_admin | — |
| Reports | `/admin/reports` | platform_admin, finance_support_admin | metrics cards |

## Reusable components
Authentication forms · Role-aware navigation (top app bar + side nav) · Dashboard layout ·
Profile card · Search filters · Credential card · Document upload (dropzone) · Status badge
(icon + label) · Job card · Shift card · Calendar (day/week/month) · Booking modal ·
Messaging layout (inbox + thread) · Notification dropdown · Data table · Pagination ·
Confirmation dialog · Empty state · Loading skeleton · Error state · Verification indicator
· Renewal-reminder card · Metric/stat card.

## Reusable workflows (WeWeb)
Form submission (with server validation surfacing) · File upload (request signed URL →
upload → confirm) · Pagination · Search (debounced, calls `search_*` RPC) · Filters ·
Error handling (map Edge Function/PostgREST errors to UI) · Auth token refresh ·
Role-based redirect (reads roles from backend, not local state) · Confirmation action.

## Backend calls used by the frontend (see API inventory)
- Reads: PostgREST on RLS-protected tables/views; `search_jobs`, `search_professionals`
  RPCs.
- Privileged writes via Edge Functions: `booking-accept`, `create-checkout-session`,
  `create-billing-portal`, `document-signed-url`, `admin-user-action`,
  `notifications-dispatch`.
- Realtime subscriptions: `messages`, `notifications` (RLS-scoped).

See [`../docs/16-api-and-webhook-inventory.md`](../docs/16-api-and-webhook-inventory.md).
