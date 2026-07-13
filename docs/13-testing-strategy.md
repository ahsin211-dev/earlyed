# Testing Strategy — EarlyEd Technologies

## Overview

Testing is structured in three tiers:

1. **Automated database and backend tests** — run in CI on every migration or Edge Function change
2. **Manual acceptance tests** — run at each phase milestone by the development team
3. **Security tests** — run before each production deployment

---

## 1. Automated Tests

### Database Tests (SQL)

Run against the development/staging Supabase project.

#### RLS Policy Tests

| Test | Expected Result |
|---|---|
| Anonymous user reads `profiles` | 0 rows returned |
| Professional reads own `profile` | 1 row returned |
| Professional reads another user's `profile` | 0 rows returned |
| Professional reads `credentials` (own) | Own credentials returned |
| Professional reads `credentials` (other professional) | 0 rows |
| Org owner reads own `organisation` | 1 row |
| Org owner reads another organisation | 0 rows (unless public) |
| Org owner reads `subscriptions` (own) | 1 row |
| Org manager reads `subscriptions` | 0 rows |
| Compliance reviewer reads `credentials` | All credentials |
| Compliance reviewer reads `messages` | 0 rows |
| Platform admin reads `audit_logs` | All rows |
| Non-admin reads `audit_logs` | Only own limited events |
| Any user inserts into `audit_logs` | Rejected (RLS) |
| Any user updates `audit_logs` | Rejected (RLS) |
| Any user deletes `audit_logs` | Rejected (RLS) |
| Any user inserts into `subscriptions` | Rejected (RLS) |
| Suspended user reads `jobs` | 0 rows (not active) |
| Suspended user inserts `applications` | Rejected (RLS) |

#### Constraint Tests

| Test | Expected Result |
|---|---|
| `bookings`: overlapping confirmed booking for same professional | exclusion_violation |
| `bookings`: non-overlapping booking after cancellation | Succeeds |
| `bookings`: duplicate idempotency_key | Returns existing booking |
| `credentials`: expiry_date before issued_at | check_violation |
| `shifts`: filled_count > workers_required | check_violation |
| `applications`: duplicate application (same job/shift/professional) | unique_violation |
| `organisations`: ABN not 11 digits | check_violation |
| `professional_profiles`: travel_radius_km > 200 | check_violation |
| `availability_exceptions`: is_available=true without times | check_violation |

#### Stored Procedure Tests (`book_shift_atomic`)

| Test | Expected Result |
|---|---|
| Non-existent shift_id | `SHIFT_NOT_FOUND` |
| Filled shift | `SHIFT_FULL` |
| Paused/cancelled shift | `SHIFT_NOT_AVAILABLE` |
| Suspended professional | `PROFESSIONAL_NOT_ACTIVE` |
| Unverified professional on shift requiring verification | `PROFESSIONAL_NOT_VERIFIED` |
| Missing mandatory credential | `MISSING_REQUIRED_CREDENTIALS` |
| Overlapping confirmed booking | `BOOKING_CONFLICT` |
| Concurrent booking (row lock conflict) | `CONCURRENT_BOOKING_ATTEMPT` |
| Successful booking | Returns `booking_id`, `success: true` |
| Repeated call with same idempotency_key | Returns same `booking_id`, `idempotent: true` |

### Edge Function Tests (TypeScript)

Use Deno's built-in test runner for Edge Functions:

#### `book-shift`

| Test | Expected HTTP Status |
|---|---|
| Missing Authorization header | 401 |
| Invalid JWT | 401 |
| Missing shift_id | 400 |
| Missing idempotency_key | 400 |
| User without professional role | 403 |
| Valid request → SHIFT_NOT_FOUND | 404 |
| Valid request → SHIFT_FULL | 409 |
| Valid request → BOOKING_CONFLICT | 409 |
| Valid request → success | 201 |
| Valid request → idempotent repeat | 200 |

#### `stripe-webhook`

| Test | Expected Result |
|---|---|
| Missing `stripe-signature` header | 400 |
| Invalid signature | 400 |
| Valid `customer.subscription.created` | Subscription upserted; audit logged |
| Valid `customer.subscription.deleted` | Status set to cancelled; org feature_flags cleared |
| Valid `invoice.payment_failed` | Status set to past_due; notification created |
| Duplicate event_id | 200 idempotent; no reprocessing |
| `stripe_events` table has correct status | `processed` after success; `failed` after error |

#### `generate-signed-url`

| Test | Expected Result |
|---|---|
| Missing Authorization | 401 |
| Valid owner requests own document | 200 + signed URL |
| Non-owner non-reviewer requests document | 403 + audit log entry |
| Compliance reviewer requests document | 200 + signed URL |
| Deleted document | 404 |
| Invalid document_id (not UUID) | 400 |

#### `verify-credential`

| Test | Expected Result |
|---|---|
| Non-reviewer calls endpoint | 403 |
| Missing reason on rejection | 400 |
| Valid approval by reviewer | 200; credential status = approved |
| Valid rejection with reason | 200; credential status = rejected |
| Invalid credential_id | 404 |

---

## 2. Manual Acceptance Tests

### Phase 1: Authentication and Profiles

| Test Case | Steps | Pass Criteria |
|---|---|---|
| Professional registration | Register → verify email → complete onboarding | Account active; profile created; role = professional |
| Organisation registration | Register → org onboarding → billing | Org created; member row with role=owner |
| Login with wrong password | Enter incorrect password | Error shown; account not locked after 3 attempts |
| Password reset | Request reset → click email link → set new password | Can log in with new password |
| Suspended account access | Suspend user → attempt login | Cannot access protected pages |
| Profile completeness | Fill in profile fields progressively | Completeness % increases correctly |
| Role-based navigation | Log in as each role | Correct navigation items shown; admin areas hidden |
| Terms consent tracking | Accept terms during registration | `terms_accepted_at` set in profiles |

### Phase 2: Marketplace

| Test Case | Steps | Pass Criteria |
|---|---|---|
| Create and publish job | Create job → save as draft → publish | Job visible in search; status = published |
| Job search filters | Search by location, role type, date | Results filtered correctly; no full-dataset load |
| Pagination | Search with many results | Results paginated; page navigation works |
| Apply to job | Find job → apply with cover note | Application created; org notified |
| Reject application | Org reviews application → reject | Application status = rejected; professional notified |
| Accept application → book | Accept application → confirm booking | Booking created; shift filled_count updated |
| Booking conflict test | Book overlapping shifts | Second booking rejected; clear error shown |
| Cancel booking | Cancel confirmed booking | Status = cancelled; slot re-opened; both parties notified |
| Availability calendar | Set weekly availability → add exception | Calendar shows correct availability |
| Location search | Search professionals by distance | Results sorted by distance; correct radius |

### Phase 3: Communication and Billing

| Test Case | Steps | Pass Criteria |
|---|---|---|
| Send message | Start conversation → send message | Message appears; recipient notified |
| Real-time messaging | Open two browsers → send messages | Messages appear in real time in both |
| Email notification | Trigger notification event | Email received within 60 seconds |
| Subscribe to plan | Choose plan → complete Stripe Checkout | Subscription active; feature flags set |
| Manage billing | Click "Manage Billing" → Stripe Portal | Redirected to Stripe Portal; can update card |
| Cancel subscription | Cancel via Stripe Portal | Subscription status = cancelled in DB; feature access revoked |
| Payment failure | Use Stripe test card 4000 0000 0000 0341 | Subscription = past_due; payment failure notification sent |
| Feature gating | Downgrade plan → attempt to create excess jobs | Blocked with clear message |

### Phase 4: Admin and Security

| Test Case | Steps | Pass Criteria |
|---|---|---|
| Credential review | Submit credential → reviewer approves | Status = approved; professional notified |
| Document access audit | Download credential document | Audit log entry created; URL expires |
| Admin user suspension | Admin suspends user | User cannot access platform; session invalidated |
| Data export request | User requests data export | Export file created; secure download link emailed |
| Deletion request | User requests deletion | Account deactivated; 30-day period starts |
| Admin reporting | View platform stats dashboard | Correct aggregates displayed |

### Security Tests

| Test | Steps | Pass Criteria |
|---|---|---|
| Direct API access | Call `POST /bookings` with anon key | RLS rejects; 0 rows affected |
| Cross-org job access | Org A member tries to edit Org B's job | RLS denies; 403 from API |
| Credential document without auth | Request signed URL without JWT | 401 Unauthorized |
| Expired signed URL | Wait 15 minutes → try signed URL | 403 from Supabase Storage |
| Modified JWT role claim | Manually add admin role to JWT | Server rejects; validates against DB |
| Stripe webhook replay | Resend processed webhook event | Idempotency key prevents reprocessing |
| Webhook without signature | POST to webhook endpoint without Stripe-Signature | 400 rejected |
| SQL injection | Attempt SQL injection via search field | Parameterized queries prevent injection |
| Duplicate booking | Submit booking form twice rapidly | One booking created; idempotency prevents duplicate |

---

## 3. Accessibility Tests

| Test | Tool | Pass Criteria |
|---|---|---|
| Colour contrast | Colour Contrast Analyser | All text ≥ 4.5:1 (normal), 3:1 (large) |
| Keyboard navigation | Manual keyboard-only navigation | All interactive elements reachable; no keyboard traps |
| Screen reader | NVDA (Windows) / VoiceOver (Mac) | All form inputs announced; status changes announced |
| Focus indicators | Visual inspection | Visible focus outline on all focused elements |
| Form errors | Submit form with errors | Errors announced; linked to inputs |

---

## 4. Cross-Browser and Device Tests

| Browser / Device | Platform | Priority |
|---|---|---|
| Chrome (latest) | macOS, Windows | Critical |
| Safari (latest) | macOS, iOS | Critical (Australian market uses iOS heavily) |
| Firefox (latest) | macOS, Windows | High |
| Edge (latest) | Windows | Medium |
| Chrome Mobile | Android | High |
| Safari Mobile | iOS 15+ | Critical |
| iPad (Safari) | iPadOS | High |

---

## CI/CD Pipeline Integration

```yaml
# .github/workflows/test.yml (example)

on:
  push:
    branches: [main, staging, develop]
  pull_request:

jobs:
  database-tests:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Setup Supabase CLI
        uses: supabase/setup-cli@v1
      - name: Run migrations (local)
        run: supabase db reset --local
      - name: Run RLS tests
        run: psql $LOCAL_DB_URL -f supabase/tests/rls_tests.sql
      - name: Run constraint tests
        run: psql $LOCAL_DB_URL -f supabase/tests/constraint_tests.sql

  edge-function-tests:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Install Deno
        uses: denoland/setup-deno@v1
      - name: Test book-shift
        run: deno test supabase/functions/book-shift/index.test.ts
      - name: Test stripe-webhook
        run: deno test supabase/functions/stripe-webhook/index.test.ts
```
