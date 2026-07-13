# 6. Booking Conflict Strategy

**EarlyEd Technologies Workforce Platform**  
**Version:** 0.1 (Phase 0)  
**Date:** 2026-07-13

## Problem Statement

Multiple concurrent users may attempt to:

- Apply for the same shift
- Accept the same invitation
- Book the same professional for overlapping shifts
- Fill the last available slot on a shift

Conflict prevention **must not** rely on WeWeb UI logic alone.

## Requirements

| # | Requirement |
|---|-------------|
| 1 | No duplicate applications per (shift, professional) |
| 2 | No duplicate confirmed bookings per (shift, professional) |
| 3 | No overlapping **confirmed** bookings for the same professional |
| 4 | Cannot book if shift slots are full |
| 5 | Cannot book suspended or unverified professional (configurable) |
| 6 | Cannot book without required credentials |
| 7 | Race-safe under concurrent requests |
| 8 | Idempotent booking creation (retry-safe) |

## Architecture

```mermaid
sequenceDiagram
    participant WW as WeWeb
    participant EF as create-booking Edge Function
    participant DB as PostgreSQL

    WW->>EF: POST /create-booking {shift_id, professional_id, idempotency_key}
    EF->>EF: Validate JWT + org membership
    EF->>DB: BEGIN
    EF->>DB: SELECT shift FOR UPDATE
    EF->>DB: Check slots, status, credentials, availability
    EF->>DB: INSERT booking (EXCLUDE constraint)
    EF->>DB: UPDATE shift slots_filled
    EF->>DB: INSERT audit_log
    EF->>DB: COMMIT
    EF-->>WW: 201 {booking} or 409 {conflict}
```

## Database Constraints

### 1. Unique application

```sql
ALTER TABLE applications
  ADD CONSTRAINT uq_application_shift_professional
  UNIQUE (shift_id, professional_id);
```

### 2. Unique booking

```sql
ALTER TABLE bookings
  ADD CONSTRAINT uq_booking_shift_professional
  UNIQUE (shift_id, professional_id);
```

### 3. Idempotency key

```sql
ALTER TABLE bookings
  ADD CONSTRAINT uq_booking_idempotency
  UNIQUE (idempotency_key);
```

### 4. Overlapping shift exclusion (core)

```sql
-- bookings.shift_time is a generated tstzrange(starts_at, ends_at)
ALTER TABLE bookings
  ADD CONSTRAINT excl_booking_no_overlap
  EXCLUDE USING gist (
    professional_id WITH =,
    shift_time WITH &&
  )
  WHERE (status = 'confirmed');
```

Requires `btree_gist` extension.

### 5. Shift capacity check

```sql
ALTER TABLE shifts
  ADD CONSTRAINT chk_slots_valid
  CHECK (slots_filled >= 0 AND slots_filled <= slots_total);
```

## Stored Procedure: `create_booking_secure`

All booking confirmations go through this procedure (called from Edge Function):

```sql
CREATE OR REPLACE FUNCTION create_booking_secure(
  p_shift_id uuid,
  p_professional_id uuid,
  p_organization_member_id uuid,
  p_idempotency_key text,
  p_require_verified boolean DEFAULT true
) RETURNS bookings
```

### Logic (in order)

1. **Idempotency** — if `idempotency_key` exists, return existing booking
2. **Lock shift row** — `SELECT ... FROM shifts WHERE id = p_shift_id FOR UPDATE`
3. **Validate shift status** — must be `open` or `partially_filled`
4. **Validate capacity** — `slots_filled < slots_total`
5. **Validate professional account** — active, not suspended
6. **Validate verification** — if required, `verification_status = 'verified'`
7. **Validate credentials** — all `job_requirements` of type credential met and approved
8. **Validate availability** — professional available for shift window (rules + exceptions)
9. **Insert booking** — status `confirmed`; EXCLUDE constraint catches overlap races
10. **Increment** `shifts.slots_filled`; update shift status if full
11. **Update application** — if exists, set to `accepted`
12. **Audit log** — `booking.created`
13. **Return** booking row

### Error Codes

| Code | HTTP | Meaning |
|------|------|---------|
| `SHIFT_NOT_FOUND` | 404 | Invalid shift |
| `SHIFT_FULL` | 409 | No slots remaining |
| `SHIFT_CANCELLED` | 409 | Shift not bookable |
| `PROFESSIONAL_UNAVAILABLE` | 409 | Availability conflict |
| `PROFESSIONAL_SUSPENDED` | 403 | Account suspended |
| `PROFESSIONAL_UNVERIFIED` | 403 | Verification required |
| `CREDENTIALS_MISSING` | 403 | Missing required credentials |
| `BOOKING_OVERLAP` | 409 | EXCLUDE constraint violation |
| `DUPLICATE_BOOKING` | 409 | Unique constraint violation |

## Concurrency Model

| Technique | Use Case |
|-----------|----------|
| `SELECT ... FOR UPDATE` on shift | Serialize slot allocation |
| `EXCLUDE` constraint | Database-level overlap prevention |
| `UNIQUE` constraints | Duplicate prevention |
| Idempotency key | Safe retries from WeWeb/network failures |
| Transaction isolation `READ COMMITTED` | Default; sufficient with row locks |

### Race Scenario: Two orgs book same professional

```
T1: Org A locks shift SA, inserts booking (prof P, 9am-1pm) → OK
T2: Org B locks shift SB, inserts booking (prof P, 11am-3pm) → EXCLUDE violation → 409
```

### Race Scenario: Two managers fill last slot

```
T1: Manager A locks shift, slots_filled=2/3, inserts booking → slots_filled=3
T2: Manager B locks shift (waits), slots_filled=3/3 → SHIFT_FULL error
```

## Availability Check

```sql
CREATE OR REPLACE FUNCTION is_professional_available(
  p_professional_id uuid,
  p_starts_at timestamptz,
  p_ends_at timestamptz
) RETURNS boolean
```

Checks:
1. No `availability_exceptions` blocking the date/time
2. Recurring `availability_rules` cover the window
3. No existing `confirmed` booking overlaps (redundant with EXCLUDE but gives better error messages)

## Application vs Booking Flow

| Step | Actor | Action | Enforcement |
|------|-------|--------|-------------|
| 1 | Professional | Apply | UNIQUE on applications |
| 2 | Organization | Accept application | Updates application status only |
| 3 | Organization | Confirm booking | `create_booking_secure()` |
| Alt | Organization | Direct invite | Invitation flow → accept → booking |

Booking is only created at step 3 (or invite acceptance), not at application time.

## Proof of Concept

Implementation: `supabase/migrations/00006_functions_booking_conflict.sql`  
Tests: `tests/booking/conflict_tests.sql`

### Manual Test Steps

1. Create shift with `slots_total = 1`
2. Confirm booking for Professional A → success
3. Retry same idempotency key → returns same booking (idempotent)
4. Confirm booking for Professional B on same shift → `SHIFT_FULL`
5. Create overlapping shift for Professional A → `BOOKING_OVERLAP`
6. Run concurrent booking test (two psql sessions) → exactly one succeeds

## Future: Match Score Integration

When match scores are added, `create_booking_secure` can optionally log compatibility scores but does not depend on them for conflict prevention.

## Open Questions

1. Grace period for overlapping shifts (e.g. 15 min travel time between centres)?
2. Can a professional hold overlapping bookings at different organizations if times don't overlap?
3. Emergency override by platform admin?
