# Booking Conflict Strategy

**Project:** EarlyEd Technologies Workforce Platform  
**Version:** Phase 0  
**Date:** 2026-07-13

---

## Problem Statement

Multiple users may simultaneously attempt to:
- Apply to the last open slot on a shift
- Confirm overlapping bookings for the same professional
- Book a professional who is unavailable, suspended, or missing credentials

Conflict prevention **must not** rely on WeWeb UI checks alone.

---

## Conflict Types

| ID | Conflict | Detection | Prevention |
|----|----------|-----------|------------|
| C1 | Double booking same professional, overlapping times | Exclusion constraint on `tstzrange` | DB constraint |
| C2 | Over-capacity shift (workers_required exceeded) | Counter + lock in transaction | Serializable transaction |
| C3 | Duplicate application | UNIQUE (shift_id, professional_id) | Unique constraint |
| C4 | Duplicate booking | UNIQUE (shift_id, professional_id) | Unique constraint |
| C5 | Booking unavailable professional | Availability check in RPC | Function validation |
| C6 | Booking suspended/unverified professional | Profile status check | Function validation |
| C7 | Missing required credentials | Credential join check | Function validation |
| C8 | Race on last slot | Row-level lock on shift | `SELECT FOR UPDATE` |
| C9 | Retry duplicate confirm | Idempotency key | UNIQUE idempotency_key |

---

## Architecture

```mermaid
sequenceDiagram
    participant WW as WeWeb
    participant EF as Edge Function / RPC
    participant DB as PostgreSQL

    WW->>EF: confirm_booking(shift_id, professional_id, idempotency_key)
    EF->>DB: BEGIN
    EF->>DB: SELECT shift FOR UPDATE
    EF->>DB: Validate status, capacity, credentials, availability
    EF->>DB: INSERT booking (exclusion constraint check)
    alt Success
        EF->>DB: UPDATE shift filled count / status
        EF->>DB: INSERT audit_log
        EF->>DB: COMMIT
        EF-->>WW: booking confirmed
    else Conflict
        EF->>DB: ROLLBACK
        EF-->>WW: 409 CONFLICT with reason code
    end
```

---

## Database Mechanisms

### 1. Exclusion Constraint (Professional Overlap)

Requires `btree_gist` extension:

```sql
ALTER TABLE bookings ADD CONSTRAINT bookings_no_professional_overlap
EXCLUDE USING gist (
  professional_id WITH =,
  tstzrange(starts_at, ends_at, '[)') WITH &&
) WHERE (status IN ('pending', 'confirmed'));
```

Prevents any two active bookings for the same professional with overlapping time ranges.

### 2. Shift Capacity Enforcement

```sql
-- In confirm_booking():
SELECT COUNT(*) FROM bookings
WHERE shift_id = p_shift_id AND status = 'confirmed'
FOR UPDATE OF shifts; -- lock parent shift row first

IF confirmed_count >= shift.workers_required THEN
  RAISE EXCEPTION 'SHIFT_FULL';
END IF;
```

### 3. Idempotency

Client generates UUID `idempotency_key` per confirm action:

```sql
UNIQUE (idempotency_key)
```

On retry with same key, return existing booking (upsert pattern or catch unique violation and SELECT).

### 4. Availability Validation

Check against:
- `availability_rules` (recurring, timezone-aware)
- `availability_exceptions` (leave, blocked dates)
- Existing confirmed bookings (redundant with exclusion but gives friendly error)

Use professional's timezone from profile for interpreting rules; store all timestamps UTC.

### 5. Credential Validation

Join `job_requirements` → `credentials` where:
- `status = 'approved'`
- `expiry_date IS NULL OR expiry_date > shift.starts_at`

Failure code: `MISSING_CREDENTIAL`.

### 6. Account Status Validation

```sql
SELECT account_status, verification_status
FROM profiles p
JOIN professional_profiles pp ON pp.user_id = p.id
WHERE pp.id = p_professional_id;

-- Require account_status = 'active'
-- Require verification_status IN ('approved', 'partial') per business rule
```

---

## State Machine

### Application Flow

```
draft → submitted → under_review → accepted | rejected | withdrawn
```

### Booking Flow

```
pending → confirmed → completed | cancelled | no_show | disputed
```

Only `confirmed` and `pending` bookings participate in exclusion constraint.

Cancellation frees the slot immediately (exclusion no longer applies).

---

## Concurrency Model

| Scenario | Isolation | Lock |
|----------|-----------|------|
| Confirm booking | READ COMMITTED + explicit locks | `FOR UPDATE` on shift row |
| Bulk schedule | Serializable (optional) | Batch with retry |
| Professional accepts invite | Same as confirm | Same |

Recommended: **READ COMMITTED** with `FOR UPDATE` on shift — simpler than SERIALIZABLE for most cases.

---

## Error Codes (API Contract)

| Code | HTTP | User Message |
|------|------|--------------|
| `SHIFT_FULL` | 409 | This shift no longer has open positions |
| `PROFESSIONAL_OVERLAP` | 409 | Professional already booked at this time |
| `NOT_AVAILABLE` | 409 | Professional marked unavailable |
| `ACCOUNT_INACTIVE` | 403 | Account cannot be booked |
| `MISSING_CREDENTIAL` | 422 | Required credential missing or expired |
| `DUPLICATE_APPLICATION` | 409 | Already applied to this shift |
| `SHIFT_NOT_PUBLISHED` | 422 | Shift is not open for booking |

---

## WeWeb Responsibilities (UX Only)

- Show conflict indicators on calendar (query conflict view)
- Disable confirm button while request in flight
- Display server error codes — do not pre-compute capacity client-side as authority
- Generate and persist idempotency_key per confirm attempt

---

## Proof of Concept

Implementation: `supabase/migrations/20260713000002_booking_conflict_poc.sql`

Tests: `supabase/tests/booking/conflict_tests.sql`

Test cases:
1. Two concurrent confirms for last slot — one succeeds
2. Overlapping shift times same professional — second fails
3. Same idempotency key retry — returns same booking
4. Cancelled booking frees slot — new confirm succeeds

---

## Future: Matching Engine

Schema reserves `match_scores` table (Phase 2+) for:
- Availability compatibility score
- Credential compatibility score
- Distance score
- Recommendation ranking

Booking conflict logic remains independent of scoring.

---

## Open Questions

1. Grace period for professional-initiated cancellation before penalty?
2. Allow org override of overlap for emergency with admin audit? (break-glass)
3. Minimum rest period between shifts (e.g., 8 hours)? — would be second exclusion rule
