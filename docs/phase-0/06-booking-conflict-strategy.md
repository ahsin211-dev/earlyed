# Booking Conflict Strategy (Production-Safe)

## Objectives

Prevent:

- Duplicate applications/bookings
- Overlapping confirmed shifts per professional
- Booking unavailable or unverified professionals
- Double-fill race conditions when multiple users accept simultaneously

## Core controls

1. **Transactional booking function** (`SECURITY DEFINER`)
2. **Exclusion constraint** for confirmed time overlap
3. **Unique constraints** for duplicate prevention
4. **Idempotency key** per booking request
5. **Row-level locks** on shift and target candidate rows

## Data model requirements

`bookings` key columns:

- `professional_id`
- `organization_id`
- `shift_id`
- `status` (`pending`, `confirmed`, `cancelled`, `completed`, `no_show`, `disputed`)
- `start_at`, `end_at` (UTC timestamptz)
- `idempotency_key`

## Constraint strategy

1. Prevent duplicate booking intent:
   - Unique on `(shift_id, professional_id)` for active statuses.
2. Prevent duplicate idempotent submission:
   - Unique on `(organization_id, idempotency_key)`.
3. Prevent overlapping confirmed bookings:
   - Exclusion constraint over `tstzrange(start_at, end_at, '[)')` by `professional_id` when status is `confirmed`.

## Transaction flow (accept booking)

1. Begin transaction.
2. Lock target shift row (`SELECT ... FOR UPDATE`).
3. Validate shift is published/open and has capacity.
4. Validate professional account status (active, not suspended/deleted).
5. Validate required credentials present and not expired.
6. Validate availability and max-hour limits.
7. Insert booking with idempotency key (or return existing if duplicate).
8. Confirm booking status transition.
9. Increment filled counters atomically; update shift status if full.
10. Commit transaction.

Any violation rolls back cleanly with domain-specific error code.

## Race-condition hardening

- Use deterministic lock ordering:
  - shift row
  - professional advisory lock (`pg_advisory_xact_lock(hash(professional_id))`)
- Keep transactions short; avoid external API calls inside transaction.
- Emit notifications asynchronously after commit.

## Conflict scenarios and outcomes

| Scenario | Enforcement point | Outcome |
|---|---|---|
| Same user accepts twice | idempotency + unique constraint | existing booking returned |
| Two org users confirm same candidate simultaneously | row lock + unique constraints | one succeeds, one fails safely |
| Candidate already booked in overlapping interval | exclusion constraint | transaction fails with conflict |
| Candidate loses credential during acceptance | validation inside transaction | booking denied |
| Shift reaches capacity mid-request | locked capacity check | excess request denied |

## Proof-of-concept acceptance criteria (Phase 0)

1. Parallel acceptance test demonstrates no double-booking.
2. Overlap insertion attempt fails at DB level.
3. Replay with identical idempotency key returns same booking reference.
4. Suspended professional cannot be confirmed even if UI attempts request.
