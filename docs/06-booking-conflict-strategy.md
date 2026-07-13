# 06 — Booking Conflict Strategy (Proof of Concept)

Conflict prevention is enforced **at the database level**, never in WeWeb. Three
mechanisms combine:

1. **Exclusion constraint** — prevents two overlapping *confirmed* bookings for the same
   professional at the database level, even under concurrent transactions.
2. **`SECURITY DEFINER` stored procedure** (`app.accept_booking`) — validates all business
   rules atomically with row locking.
3. **Idempotency key** — prevents duplicate submissions from retries/double clicks.

## 1. Exclusion constraint

`bookings` carries a `time_range tstzrange` generated from `starts_at`/`ends_at`. With the
`btree_gist` extension:

```sql
ALTER TABLE bookings ADD CONSTRAINT bookings_no_overlap
  EXCLUDE USING gist (
    professional_id WITH =,
    time_range      WITH &&
  ) WHERE (status IN ('confirmed', 'in_progress'));
```

Two confirmed bookings for the same professional whose time ranges overlap cannot both
exist — the second `INSERT`/`UPDATE` raises `exclusion_violation` (SQLSTATE `23P01`). This
holds under concurrency because GiST exclusion constraints take predicate locks.

Uniqueness constraints additionally prevent:

- Duplicate applications: `UNIQUE (job_id, professional_id)` on `applications`.
- Duplicate bookings per shift/professional: `UNIQUE (shift_id, professional_id)` on
  `bookings`.
- Over-filling a shift: enforced in the procedure via `SELECT count(*) ... FOR UPDATE`
  against `shifts.slots`.

## 2. Stored procedure `app.accept_booking`

Runs inside a single transaction and performs, in order:

1. **AuthZ:** caller is an active member of the shift's org with role in
   (`owner`,`manager`,`recruiter`) — else raise.
2. **Lock:** `SELECT ... FROM shifts WHERE id = _shift FOR UPDATE` (serializes acceptors
   for this shift) and lock the professional's overlapping bookings.
3. **Eligibility checks:**
   - professional's `profiles.status = 'active'` (not suspended/deleted);
   - professional is verified where required;
   - all `job_requirements` credential types are `approved` and not expired for the
     professional;
   - shift still has open slots (`booked_count < slots`);
   - professional is available (no conflicting `availability_exceptions`, within
     `availability_rules`).
4. **Insert booking** with `status = 'confirmed'` and `time_range`. The exclusion
   constraint is the final backstop against overlaps and race conditions.
5. **Update** application/invitation status to `accepted`; increment shift booked count.
6. **Audit** via `app.write_audit_log(...)`.
7. **Return** the booking row (or a structured error the Edge Function maps to HTTP).

Idempotency: the Edge Function passes an `idempotency_key`; a `UNIQUE` index on
`bookings.idempotency_key` makes a replayed request return the existing booking instead of
creating a second one.

## 3. Race-condition scenarios covered

| Scenario | Mechanism |
|----------|-----------|
| Two recruiters accept the same last slot simultaneously | `FOR UPDATE` on shift row serializes; second sees `booked_count = slots` and is rejected |
| Same professional double-booked across two overlapping shifts | Exclusion constraint `bookings_no_overlap` |
| Same application accepted twice (double click / retry) | `idempotency_key` unique + `UNIQUE(shift_id, professional_id)` |
| Booking a suspended/unverified professional | Eligibility check in procedure |
| Booking without required credentials | `job_requirements` vs `credentials` check |
| Booking an unavailable professional | availability check + exclusion constraint |

## 4. Cancellation & lifecycle

Booking `status` transitions are validated by a trigger/check:
`confirmed → in_progress → completed`, `confirmed → cancelled`, `confirmed → no_show`.
Cancelling frees the slot (decrements `booked_count`) and re-opens the exclusion window.
`completed`/`cancelled` bookings are excluded from the overlap constraint via its `WHERE`
clause, preserving history without blocking new bookings.

## 5. Proof-of-concept test

[`../supabase/tests/030_booking_conflicts_test.sql`](../supabase/tests/030_booking_conflicts_test.sql)
runs concurrent-style inserts and asserts:
- overlapping confirmed bookings are rejected,
- duplicate applications are rejected,
- over-filling a shift is rejected,
- idempotent re-submit returns the same booking,
- cancelled bookings do not block a new booking in the same window.
