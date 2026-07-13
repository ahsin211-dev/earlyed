# WeWeb Component Inventory and UI/UX Specification — EarlyEd Technologies

## Design Language

### Colour Palette

| Token | Value | Usage |
|---|---|---|
| `brand-primary` | `#0f7ea6` | Buttons, links, active states |
| `brand-primary-dark` | `#0a5c7a` | Hover states, headings |
| `brand-secondary` | `#2db89a` | Success states, verified badges, accents |
| `brand-accent` | `#f0a500` | Warnings, pending states |
| `surface-base` | `#f8f9fb` | Page background |
| `surface-card` | `#ffffff` | Cards, modals |
| `surface-subtle` | `#f1f4f7` | Table rows, sidebars |
| `text-primary` | `#1a1e2e` | Main body text |
| `text-secondary` | `#4a5568` | Secondary text, labels |
| `text-muted` | `#718096` | Placeholder, disabled |
| `border` | `#e2e8f0` | Dividers, card borders |
| `error` | `#e53e3e` | Error states, rejected status |
| `success` | `#38a169` | Success, approved status |
| `warning` | `#d69e2e` | Warning, expiring |
| `info` | `#3182ce` | Info, pending |

### Typography

| Element | Font | Size | Weight |
|---|---|---|---|
| Page heading (H1) | Inter | 28px / 1.75rem | 700 |
| Section heading (H2) | Inter | 22px / 1.375rem | 600 |
| Card heading (H3) | Inter | 18px / 1.125rem | 600 |
| Body | Inter | 16px / 1rem | 400 |
| Small / Label | Inter | 14px / 0.875rem | 500 |
| Caption / Footnote | Inter | 12px / 0.75rem | 400 |

### Layout Grid

- Desktop: 12-column, max-width 1280px, 24px gutter
- Tablet: 8-column, max-width 768px, 16px gutter
- Mobile: 4-column, max-width 375px, 16px gutter

### Border Radius

- Cards: `12px`
- Buttons: `8px`
- Inputs: `8px`
- Badges: `100px` (pill)
- Modals: `16px`

### Elevation (shadows)

- Card: `0 1px 3px rgba(0,0,0,0.08), 0 1px 2px rgba(0,0,0,0.06)`
- Modal: `0 20px 60px rgba(0,0,0,0.15)`
- Dropdown: `0 4px 12px rgba(0,0,0,0.10)`

---

## Accessibility Requirements (WCAG 2.1 AA)

- All text must meet minimum contrast ratio of 4.5:1 (normal text) or 3:1 (large text)
- Interactive elements must have visible focus outlines (`outline: 2px solid #0f7ea6; outline-offset: 2px`)
- All form inputs must have associated `<label>` elements
- Error messages must reference the input by `aria-describedby`
- Status must not be conveyed by colour alone (include icon + text)
- Keyboard-navigable navigation, modals, and dropdowns
- Screen-reader landmark roles (`main`, `nav`, `aside`, `header`)

---

## Pages

### Public / Unauthenticated

| Page | Path | Description |
|---|---|---|
| Landing | `/` | Marketing landing page |
| Login | `/login` | Email/password + magic link |
| Register | `/register` | Role selection → onboarding |
| Email Verification | `/verify-email` | Email verification prompt and success |
| Password Reset Request | `/forgot-password` | Request reset link |
| Password Reset | `/reset-password` | Enter new password |
| Terms and Privacy | `/terms`, `/privacy` | Legal pages |

### Professional Onboarding

| Page | Path | Description |
|---|---|---|
| Onboarding Welcome | `/onboarding/professional/welcome` | Role confirmation, steps overview |
| Onboarding Profile | `/onboarding/professional/profile` | Name, location, bio |
| Onboarding Preferences | `/onboarding/professional/preferences` | Employment type, rate, age groups |
| Onboarding Credentials | `/onboarding/professional/credentials` | Guided credential upload |
| Onboarding Availability | `/onboarding/professional/availability` | Weekly schedule setup |
| Onboarding Complete | `/onboarding/professional/complete` | Profile completeness, next steps |

### Organisation Onboarding

| Page | Path | Description |
|---|---|---|
| Onboarding Welcome | `/onboarding/organisation/welcome` | Role confirmation |
| Onboarding Details | `/onboarding/organisation/details` | Legal name, ABN, type |
| Onboarding Locations | `/onboarding/organisation/locations` | Primary location setup |
| Onboarding Team | `/onboarding/organisation/team` | Invite team members |
| Onboarding Billing | `/onboarding/organisation/billing` | Choose plan, Stripe Checkout |
| Onboarding Complete | `/onboarding/organisation/complete` | Dashboard link, next steps |

### Professional Dashboard

| Page | Path | Description |
|---|---|---|
| Dashboard Home | `/dashboard` | Summary cards, upcoming bookings, notifications |
| My Profile | `/profile` | Edit professional profile |
| My Credentials | `/credentials` | List and upload credentials |
| Credential Detail | `/credentials/[id]` | View, update, upload documents |
| Job Search | `/jobs` | Search and filter job listings |
| Job Detail | `/jobs/[id]` | Full job description, apply |
| My Applications | `/applications` | Application list and status |
| My Bookings | `/bookings` | Upcoming and past bookings |
| Booking Detail | `/bookings/[id]` | Booking details, cancel |
| Availability | `/availability` | Calendar, weekly rules, exceptions |
| Messaging | `/messages` | Conversation list |
| Message Thread | `/messages/[id]` | Thread view |
| Notifications | `/notifications` | Notification centre |
| Settings | `/settings` | Account settings, notification preferences |

### Organisation Dashboard

| Page | Path | Description |
|---|---|---|
| Dashboard Home | `/org/dashboard` | Summary, active jobs, pending actions |
| Organisation Profile | `/org/profile` | Edit org details |
| Team Members | `/org/team` | Manage team members |
| Post a Job | `/org/jobs/new` | Job creation wizard |
| Jobs List | `/org/jobs` | All jobs with status |
| Job Detail / Edit | `/org/jobs/[id]` | Edit, publish, manage applications |
| Add Shift | `/org/jobs/[id]/shifts/new` | Shift creation form |
| Candidate Search | `/org/search` | Search professionals |
| Professional Profile | `/org/professionals/[id]` | View public professional profile |
| Applications Inbox | `/org/applications` | Incoming applications |
| Bookings | `/org/bookings` | Booking management |
| Schedule / Calendar | `/org/calendar` | Organisation calendar view |
| Messaging | `/org/messages` | Conversation list |
| Message Thread | `/org/messages/[id]` | Thread view |
| Billing | `/org/billing` | Subscription management |
| Reports | `/org/reports` | Organisation reporting |
| Settings | `/org/settings` | Organisation settings |

### Admin Dashboard

| Page | Path | Description |
|---|---|---|
| Admin Home | `/admin` | Platform-level summary |
| Users | `/admin/users` | User list, suspend, manage roles |
| User Detail | `/admin/users/[id]` | User account detail |
| Organisations | `/admin/organisations` | Organisation list |
| Organisation Detail | `/admin/organisations/[id]` | Org detail, subscription, members |
| Credential Queue | `/admin/credentials` | Pending verification queue |
| Credential Review | `/admin/credentials/[id]` | Review and approve/reject |
| Jobs | `/admin/jobs` | All jobs moderation |
| Bookings | `/admin/bookings` | All bookings oversight |
| Subscriptions | `/admin/subscriptions` | Subscription overview |
| Audit Logs | `/admin/audit-logs` | Searchable audit log |
| Support Cases | `/admin/support` | Support case management |
| Platform Reports | `/admin/reports` | Platform-wide analytics |
| Platform Configuration | `/admin/config` | Feature flags, settings |

---

## Reusable Components

### Navigation

| Component | Description | Props |
|---|---|---|
| `AppHeader` | Top navigation bar with logo, user menu, notification bell | `user`, `unreadCount` |
| `SideNav` | Role-specific sidebar navigation | `role`, `activePath` |
| `MobileNav` | Hamburger menu with role-specific links | `role` |
| `Breadcrumb` | Page breadcrumb trail | `items[]` |
| `RoleGuard` | Renders children only if user has required role | `requiredRole`, `fallback` |

### Forms

| Component | Description | Props |
|---|---|---|
| `TextField` | Labelled input with error state | `label`, `error`, `hint` |
| `TextArea` | Multi-line input | `label`, `rows`, `error` |
| `SelectField` | Dropdown select | `label`, `options`, `error` |
| `MultiSelect` | Multi-select with chips | `label`, `options` |
| `DatePicker` | Date input with calendar | `label`, `minDate`, `maxDate` |
| `TimePicker` | Time input | `label` |
| `DateRangePicker` | From/to date range | `label` |
| `FileUpload` | Drag-and-drop with progress | `accept`, `maxSize`, `onUpload` |
| `PhoneInput` | Internationalised phone field | `label`, `error` |
| `AddressInput` | Address with geocoding | `label`, `onChange` |
| `CheckboxGroup` | Multiple checkboxes | `label`, `options` |
| `RadioGroup` | Radio button group | `label`, `options` |
| `ToggleSwitch` | Boolean toggle | `label` |
| `FormError` | Error summary for form | `errors[]` |
| `SubmitButton` | Button with loading state | `label`, `loading` |

### Status Indicators

| Component | Description | Props |
|---|---|---|
| `StatusBadge` | Pill badge with colour by status | `status`, `variant` |
| `VerificationBadge` | Verification tick or pending icon | `status` |
| `CredentialStatusCard` | Credential with status and expiry | `credential` |
| `ProfileCompleteness` | Progress bar with percentage | `percentage` |
| `SubscriptionStatus` | Plan badge with trial/expiry | `plan`, `status` |

### Professional / Organisation Cards

| Component | Description | Props |
|---|---|---|
| `ProfessionalCard` | Public professional summary card | `professional` |
| `JobCard` | Job listing card | `job` |
| `ShiftCard` | Shift listing card | `shift` |
| `BookingCard` | Booking summary card | `booking` |
| `OrgCard` | Organisation summary card | `org` |

### Data Display

| Component | Description | Props |
|---|---|---|
| `DataTable` | Sortable, filterable table | `columns`, `data`, `loading` |
| `Pagination` | Page navigation with count | `total`, `pageSize`, `current` |
| `SearchFilter` | Filter panel with server-side search | `filters`, `onSearch` |
| `SortControl` | Sort direction toggle | `options`, `value`, `onChange` |
| `EmptyState` | Illustration + message for empty results | `title`, `description`, `action` |
| `LoadingSkeleton` | Animated placeholder card | `rows`, `variant` |
| `ErrorState` | Error message with retry | `message`, `onRetry` |
| `StatCard` | Summary metric card | `label`, `value`, `trend` |

### Calendar and Availability

| Component | Description | Props |
|---|---|---|
| `AvailabilityCalendar` | Weekly availability grid | `rules`, `exceptions` |
| `ShiftCalendar` | Month/week/day calendar | `bookings`, `shifts` |
| `DayView` | Daily timeline view | `date`, `items` |
| `WeekView` | Weekly calendar grid | `weekStart`, `items` |
| `MonthView` | Monthly calendar | `month`, `items` |

### Messaging

| Component | Description | Props |
|---|---|---|
| `ConversationList` | List of conversations | `conversations` |
| `ConversationItem` | Single conversation preview | `conversation`, `unreadCount` |
| `MessageThread` | Full message thread | `messages`, `onSend` |
| `MessageBubble` | Individual message | `message`, `isOwn` |
| `MessageInput` | Text input with attachment | `onSend`, `onAttach` |
| `TypingIndicator` | "... is typing" indicator | — |

### Modals and Overlays

| Component | Description | Props |
|---|---|---|
| `ConfirmModal` | Confirmation dialog | `title`, `message`, `onConfirm` |
| `BookingModal` | Booking confirmation with details | `shift`, `onConfirm` |
| `DocumentViewer` | PDF/image viewer for credential docs | `documentUrl`, `fileName` |
| `NotificationDropdown` | Notification bell panel | `notifications`, `onMarkRead` |
| `AlertBanner` | Full-width alert | `type`, `message`, `dismissable` |

### Credential Management

| Component | Description | Props |
|---|---|---|
| `CredentialUploadCard` | Upload wizard step | `credentialType`, `onUpload` |
| `CredentialList` | Grid of credential status cards | `credentials` |
| `ReviewDecisionForm` | Reviewer approve/reject form | `credentialId`, `onDecide` |
| `ExpiryAlert` | Alert for expiring credentials | `credential` |

---

## Reusable Workflows

| Workflow | Trigger | Steps |
|---|---|---|
| `AuthenticatedSubmit` | Form submit | Validate → Get JWT → Call Edge Fn → Handle error/success |
| `FileUpload` | User selects file | Validate type/size → Call authorize-upload → PUT to signed URL → Confirm |
| `PaginatedFetch` | Page load / filter change | Debounce → Call RPC → Update results → Reset pagination |
| `SearchAndFilter` | Search input / filter change | Debounce 300ms → Build query → Server-side fetch → Render results |
| `RealtimeSubscribe` | Component mount | Connect Supabase channel → Set up listener → Unsubscribe on unmount |
| `RoleRedirect` | Login / page load | Check JWT claims → Redirect to role-specific dashboard |
| `SessionRefresh` | Token near expiry | Detect expiry → Refresh JWT → Retry original request |
| `ConfirmAction` | Destructive action | Show confirm modal → On confirm → Call action → Show result |
| `ErrorBoundary` | Any unhandled error | Catch error → Log to Sentry → Show ErrorState component |
| `BookShift` | "Confirm Booking" click | Generate idempotency key → Call book-shift Edge Fn → Handle result |
| `CancelBooking` | "Cancel" click → confirm | Show confirm modal → Call cancel-booking Edge Fn → Notify → Refresh |

---

## UI/UX Patterns

### Verification Status Display

Use layered indicators — never colour alone:

```
✅ Verified   — Green badge + tick icon + "Verified" text
⏳ Pending    — Blue badge + clock icon + "Under Review" text
⚠️  Expiring  — Yellow badge + warning icon + "Expires in X days" text
❌ Rejected   — Red badge + X icon + "Rejected" text + reason link
⬜ Unverified — Grey badge + dash icon + "Not Submitted" text
```

### Loading States

Every data-fetching component uses `LoadingSkeleton` during fetch. Avoid blank white screens or content jumps.

### Empty States

Every list or search result has an `EmptyState` component with:
- Relevant illustration (SVG, not third-party CDN)
- Clear explanation
- Call-to-action button where applicable

### Mobile-First Forms

Professional onboarding is the primary mobile flow:
- Single column layout
- Large touch targets (minimum 44x44px)
- Auto-advance to next step on valid completion
- Persistent progress indicator
- "Save and continue later" option

### Organisation Dashboard (Desktop-First)

Administration features prioritise desktop:
- Two-column layout with sidebar
- Dense data tables with keyboard navigation
- Quick-action buttons in table rows
- Keyboard shortcut support for power users

---

## WeWeb Configuration Notes

1. **Supabase plugin**: Configure with anon key only. Never use service-role key in plugin settings.
2. **Authentication**: Use WeWeb's built-in Supabase auth integration. JWT is managed by WeWeb.
3. **Role-aware navigation**: Read `auth.jwt().app_metadata.roles` in WeWeb to show/hide nav items. This is UI convenience only — backend enforces actual access.
4. **Edge Function calls**: Use WeWeb's "Custom Action" with the fetch API. Pass the user's JWT (`supabase.auth.session().access_token`) as `Authorization: Bearer {token}`.
5. **Realtime**: Use WeWeb's Supabase Realtime integration for messaging. Scope channels to `conversations:{id}`.
6. **Error handling**: Wrap all Edge Function calls in try/catch. Use `ErrorBoundary` workflow for unhandled errors.
7. **File uploads**: Use the signed upload URL pattern — never upload through WeWeb's API proxy.
