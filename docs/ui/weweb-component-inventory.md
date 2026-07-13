# WeWeb Component Inventory

**Date:** 2026-07-13  
**Design reference:** Google Stitch export + design system doc

---

## Layout Components

| Component | Description | Used On |
|-----------|-------------|---------|
| `AppShell` | Page wrapper with responsive layout | All authenticated |
| `SidebarNav` | Desktop navigation drawer with profile header | Pro, Org, Admin |
| `TopAppBar` | Fixed header, search, actions | All |
| `BottomNav` | Mobile 4-tab navigation | Pro, Org |
| `DashboardLayout` | Bento grid container | Dashboards |
| `PageHeader` | Title + breadcrumbs + primary action | List/detail pages |
| `ComplianceBanner` | Dismissible alert strip | Org dashboard |

---

## Authentication

| Component | Description |
|-----------|-------------|
| `LoginForm` | Email/password + magic link toggle |
| `RegisterForm` | Role selection, terms checkbox |
| `PasswordResetForm` | Email request + new password |
| `EmailVerifyBanner` | Resend verification CTA |
| `RoleOnboardingWizard` | Multi-step professional/org setup |

---

## Data Display

| Component | Description |
|-----------|-------------|
| `ProfileCard` | Avatar, name, verification badge |
| `MetricCard` | KPI value, label, trend |
| `JobCard` | Title, org, pay, status |
| `ShiftCard` | Date/time, location, slots |
| `CredentialCard` | Type, status, expiry |
| `StatusBadge` | Icon + color + label (accessible) |
| `VerificationTracker` | Step progress for credentials |
| `ActivityFeed` | Timeline items |
| `DataTable` | Sortable, dense admin table |
| `EmptyState` | Illustration + CTA |
| `LoadingSkeleton` | Placeholder shimmer |
| `ErrorState` | Retry action |

---

## Forms & Input

| Component | Description |
|-----------|-------------|
| `SearchFilters` | Debounced search + filter chips |
| `LocationPicker` | Address + radius |
| `SkillsSelector` | Multi-select tags |
| `AvailabilityEditor` | Weekly grid + exceptions |
| `DocumentUploadZone` | Drag-drop + progress |
| `ConfirmationDialog` | Destructive action confirm |
| `Pagination` | Cursor/page navigation |

---

## Scheduling

| Component | Description |
|-----------|-------------|
| `CalendarMonth` | Month grid with event pills |
| `CalendarWeek` | Week time slots |
| `ShiftDetailPanel` | Selected shift sidebar |
| `ConflictAlert` | Overlap/capacity warnings |
| `BookingModal` | Confirm/cancel booking |

---

## Messaging

| Component | Description |
|-----------|-------------|
| `ConversationList` | Left pane thread list |
| `ChatWindow` | Messages + input |
| `MessageBubble` | In/out styling |
| `AttachmentPreview` | Secure file chip |
| `UnreadBadge` | Count indicator |

---

## Notifications

| Component | Description |
|-----------|-------------|
| `NotificationDropdown` | Header bell menu |
| `NotificationItem` | Event type + timestamp |
| `NotificationPreferences` | Channel toggles per event |

---

## Navigation

| Component | Description |
|-----------|-------------|
| `RoleAwareNav` | Menu items by role |
| `OrgContextSwitcher` | Multi-org users |
| `UserMenu` | Profile, settings, logout |

---

## Reusable Workflows (WeWeb)

| Workflow | Steps |
|----------|-------|
| `AuthRefresh` | Detect expired JWT → refresh session → retry |
| `FormSubmit` | Validate → Supabase insert/RPC → toast → redirect |
| `FileUpload` | upload-intent → PUT signed URL → upload-complete |
| `ServerSearch` | Debounce 300ms → RPC with pagination cursor |
| `PaginatedList` | Load next page on scroll/click |
| `RoleRedirect` | Post-login route by role |
| `ErrorHandler` | Map Supabase/Edge errors to user messages |
| `ConfirmAction` | Modal → RPC → refresh data |

---

## Do Not Duplicate

Centralize these as shared WeWeb components or workflows:
- Status badges
- Pagination
- Empty/loading/error states
- Form submission error handling
- Document upload sequence

---

## Phase Mapping

| Phase | Components |
|-------|------------|
| 1 | Auth, layout, profile, status badges, empty/loading |
| 2 | Search, job/shift cards, calendar, booking modal |
| 3 | Messaging, notifications, billing CTAs |
| 4 | Admin tables, verification tracker, activity feed |
