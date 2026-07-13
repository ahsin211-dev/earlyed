# WeWeb Page and Component Inventory

Derived from Google Stitch export. Maps Stitch screens to WeWeb pages and shared components.

## Shared Components (Build First)

| Component | Stitch Reference | Used By |
|-----------|------------------|---------|
| `TopAppBar` | Top App Bar (Shared Component) | All authenticated pages |
| `NavigationDrawer` | Navigation Drawer (Shared Component) | Desktop/tablet |
| `BottomNavBar` | Bottom Nav Bar (Mobile Shared Component) | Mobile only |
| `StatusBadge` | Verification Status Tracker | Profiles, credentials, jobs |
| `ProfileCard` | Profile Status Card | Search results, dashboards |
| `CredentialCard` | Recent Documents Table row | Credential center |
| `JobCard` | Shift cards in bento | Search, dashboards |
| `ShiftCard` | Shift 1/2/3 components | Scheduling, search |
| `EmptyState` | Various empty cells | Lists, search |
| `LoadingSkeleton` | Chart/table placeholders | All data views |
| `ErrorState` | — (define per design system) | API failures |
| `Pagination` | Table navigation | Lists, search |
| `ConfirmationDialog` | — | Destructive actions |
| `NotificationDropdown` | Dashboard header | All authenticated |
| `SearchFilters` | User Management Insights Filter | Search pages |
| `DocumentUploadZone` | Drop Files Here Verification Zone | Credentials |
| `CalendarWidget` | Main Calendar Bento | Scheduling |
| `BookingModal` | Detailed Shift View | Booking flow |
| `MessagingLayout` | Messaging Split Pane Layout | Messages |
| `DataTable` | Verification Queue Table | Admin, org lists |

## Reusable Workflows

| Workflow | Description | Trigger |
|----------|-------------|---------|
| `auth-login` | Email/password login → role redirect | Login form |
| `auth-register` | Register → email verify → onboarding | Register form |
| `auth-reset` | Password reset request + confirm | Forgot password |
| `form-submit` | Validate → API call → success/error toast | All forms |
| `file-upload` | Edge Function upload → progress → confirm | Credentials, attachments |
| `paginated-search` | Debounced search → RPC → render | Search pages |
| `filter-apply` | Update filters → re-query | Search, admin tables |
| `auth-refresh` | Refresh JWT on expiry | Global app init |
| `role-redirect` | Route user to correct dashboard | Post-login |
| `confirm-action` | Modal confirm → execute | Cancel booking, delete |
| `signed-url-download` | Edge Function → open URL | Document download |
| `stripe-checkout` | Edge Function → redirect Checkout | Upgrade |
| `stripe-portal` | Edge Function → redirect Portal | Manage billing |

## Public Pages

| Page | Route (proposed) | Stitch Screen | Phase |
|------|------------------|---------------|-------|
| Landing | `/` | EarlyEd Landing Page (Desktop) | 1 |
| Pricing | `/pricing` | Landing Pricing section | 3 |
| About | `/about` | Footer links | 1 |
| Trust Center | `/trust` | Features Showcase | 4 |
| Privacy Policy | `/privacy` | Footer | 1 |
| Terms of Service | `/terms` | Footer | 1 |
| Login | `/login` | — (build from design system) | 1 |
| Register | `/register` | — | 1 |
| Forgot Password | `/forgot-password` | — | 1 |
| Email Verified | `/auth/verified` | — | 1 |

## Professional Pages

| Page | Route | Stitch Screen | Phase |
|------|-------|---------------|-------|
| Dashboard | `/professional` | Professional Dashboard (Desktop) | 1 |
| Profile Edit | `/professional/profile` | Profile Section | 1 |
| Credentials | `/professional/credentials` | Credential & Document Center | 1 |
| Credential Detail | `/professional/credentials/:id` | Verification Status Tracker | 1 |
| Find Work | `/professional/opportunities` | Professional Dashboard search | 2 |
| Opportunity Detail | `/professional/opportunities/:id` | Detailed Shift View | 2 |
| My Applications | `/professional/applications` | Activity Timeline | 2 |
| My Bookings | `/professional/bookings` | Upcoming Shifts | 2 |
| Availability | `/professional/availability` | Availability Overview Panel | 2 |
| Calendar | `/professional/calendar` | Calendar Section | 2 |
| Messages | `/professional/messages` | Verified Messaging (Desktop) | 3 |
| Message Thread | `/professional/messages/:id` | Active Chat Window | 3 |
| Notifications | `/professional/notifications` | Notification dropdown expanded | 3 |
| Settings | `/professional/settings` | — | 1 |
| Onboarding | `/professional/onboarding` | Profile Section (wizard) | 1 |

## Organization Pages

| Page | Route | Stitch Screen | Phase |
|------|-------|---------------|-------|
| Dashboard | `/organization` | Organization Dashboard (Desktop) | 1 |
| Profile | `/organization/profile` | Org Portal | 1 |
| Team | `/organization/team` | — | 1 |
| Locations | `/organization/locations` | — | 1 |
| Find Professionals | `/organization/search` | Organization Dashboard | 2 |
| Professional Detail | `/organization/professionals/:id` | Profile Header | 2 |
| Jobs | `/organization/jobs` | Main Data Grid Section | 2 |
| Job Create/Edit | `/organization/jobs/new` | — | 2 |
| Shifts | `/organization/shifts` | Shift cards | 2 |
| Shift Detail | `/organization/shifts/:id` | Detailed Shift View | 2 |
| Applications | `/organization/applications` | Recent Activity Feed | 2 |
| Bookings | `/organization/bookings` | Booking & Scheduling | 2 |
| Calendar | `/organization/calendar` | Main Calendar Bento | 2 |
| Messages | `/organization/messages` | Verified Messaging | 3 |
| Billing | `/organization/billing` | — | 3 |
| Reports | `/organization/reports` | Dashboard Analytics | 4 |
| Settings | `/organization/settings` | — | 1 |
| Onboarding | `/organization/onboarding` | — | 1 |

## Admin Pages

| Page | Route | Stitch Screen | Phase |
|------|-------|---------------|-------|
| Dashboard | `/admin` | Admin Enterprise Dashboard | 1 |
| Users | `/admin/users` | User Management Insights | 4 |
| Organizations | `/admin/organizations` | Regional Organization Table | 4 |
| Verification Queue | `/admin/verification` | Verification Queue Table | 4 |
| Credentials Review | `/admin/verification/:id` | Credential center (reviewer mode) | 4 |
| Jobs Moderation | `/admin/jobs` | — | 4 |
| Bookings | `/admin/bookings` | Main Booking Analytics | 4 |
| Subscriptions | `/admin/subscriptions` | KPI: Revenue | 4 |
| Audit Logs | `/admin/audit` | Activity Timeline | 4 |
| Reports | `/admin/reports` | Executive Bento Grid | 4 |
| Support Cases | `/admin/support` | — | 4 |
| Platform Config | `/admin/config` | Platform Health Glass Card | 4 |

## Role-Based Redirect Logic

```
After login:
  IF platform_admin → /admin
  ELSE IF compliance_reviewer → /admin/verification
  ELSE IF finance_admin → /admin/subscriptions
  ELSE IF organization_member → /organization
  ELSE IF professional → /professional
  ELSE → /onboarding (role selection)
```

*Redirect is UX convenience only. RLS enforces actual access.*

## Navigation Items by Role

### Professional (Mobile Bottom Nav)

1. Home (`/professional`)
2. Find Work (`/professional/opportunities`)
3. Schedule (`/professional/calendar`)
4. Messages (`/professional/messages`)
5. Profile (`/professional/profile`)

### Organization (Desktop Sidebar)

1. Dashboard
2. Find Professionals
3. Jobs & Shifts
4. Bookings
5. Calendar
6. Messages
7. Team
8. Billing (owner only)
9. Settings

### Admin (Desktop Sidebar)

1. Dashboard
2. Verification Queue (reviewer + admin)
3. Users (admin)
4. Organizations (admin)
5. Subscriptions (finance + admin)
6. Reports
7. Audit Logs
8. Support
9. Config (admin)

## Page Count Summary

| Category | Pages |
|----------|-------|
| Public | 10 |
| Professional | 15 |
| Organization | 18 |
| Admin | 12 |
| Shared components | 20 |
| **Total** | **~55 pages + 20 components** |

Build shared components and workflows before page assembly to avoid duplication.
