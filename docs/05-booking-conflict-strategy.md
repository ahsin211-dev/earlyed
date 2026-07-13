# Booking Conflict Prevention Strategy — EarlyEd Technologies

## Problem Statement

A professional may receive simultaneous shift invitations or accept multiple bookings in quick succession. Without server-side conflict detection, a professional could be double-booked for overlapping shifts. Frontend validation is insufficient because:

- Multiple browser tabs or devices can submit concurrently.
- Network latency creates race windows.
- WeWeb workflows can be bypassed by direct API calls.

All conflict prevention must be enforced at the database level.

---

## Strategy: Multi-Layer Conflict Prevention

### Layer 1: PostgreSQL Exclusion Constraint with `btree_gist`

```sql
-- Enable the btree_gist extension (required for temporal exclusion constraints)
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- The bookings table stores confirmed and pending-completion bookings.
-- An exclusion constraint prevents the same professional from having overlapping confirmed shifts.
ALTER TABLE public.bookings
  ADD CONSTRAINT no_overlapping_confirmed_bookings
  EXCLUDE USING gist (
    professional_id WITH =,
    tstzrange(shift_start_at, shift_end_at, '[)') WITH &&
  )
  WHERE (status IN ('confirmed', 'pending_completion'));
```

The `shift_start_at` and `shift_end_at` columns on `bookings` are denormalized copies of the shift's start and end times (stored at booking creation time) to enable this index. They are set by the stored procedure and cannot be changed after creation.

### Layer 2: Stored Procedure with Explicit Row Locking

The booking creation is wrapped in an atomic stored procedure that:

1. Locks the target shift row (`SELECT FOR UPDATE NOWAIT`).
2. Verifies the shift is still open and not over-capacity.
3. Checks the professional's availability and existing bookings.
4. Checks required credentials are approved.
5. Verifies the professional account is active and not suspended.
6. Inserts the booking record.
7. Increments `shifts.filled_count`.
8. Writes an audit log entry.
9. Returns success or a typed error.

```sql
CREATE OR REPLACE FUNCTION public.book_shift_atomic(
  p_shift_id       UUID,
  p_professional_id UUID,
  p_idempotency_key TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_shift         RECORD;
  v_booking_id    UUID;
  v_conflict_count INT;
  v_credential_ok BOOLEAN;
BEGIN
  -- Idempotency: return existing booking if already processed
  IF EXISTS (
    SELECT 1 FROM public.bookings
    WHERE idempotency_key = p_idempotency_key
  ) THEN
    SELECT jsonb_build_object(
      'success', true,
      'booking_id', id,
      'idempotent', true
    ) INTO v_booking_id
    FROM public.bookings WHERE idempotency_key = p_idempotency_key;
    RETURN (SELECT jsonb_build_object('success', true, 'idempotent', true, 'booking_id', id)
            FROM public.bookings WHERE idempotency_key = p_idempotency_key);
  END IF;

  -- Lock the shift row to prevent concurrent modifications
  SELECT * INTO v_shift
  FROM public.shifts
  WHERE id = p_shift_id
  FOR UPDATE NOWAIT; -- Raises exception if another transaction holds the lock

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error', 'SHIFT_NOT_FOUND');
  END IF;

  -- Check shift is still open
  IF v_shift.status NOT IN ('open', 'filling') THEN
    RETURN jsonb_build_object('success', false, 'error', 'SHIFT_NOT_AVAILABLE',
                              'detail', v_shift.status);
  END IF;

  -- Check shift is not full
  IF v_shift.filled_count >= v_shift.workers_required THEN
    RETURN jsonb_build_object('success', false, 'error', 'SHIFT_FULL');
  END IF;

  -- Check professional account is active
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = p_professional_id
      AND suspended_at IS NULL
      AND deleted_at IS NULL
      AND account_status = 'active'
  ) THEN
    RETURN jsonb_build_object('success', false, 'error', 'PROFESSIONAL_NOT_ACTIVE');
  END IF;

  -- Check professional is verified (if shift requires it)
  IF v_shift.requires_verified_professional THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.professional_profiles
      WHERE user_id = p_professional_id
        AND verification_status = 'verified'
    ) THEN
      RETURN jsonb_build_object('success', false, 'error', 'PROFESSIONAL_NOT_VERIFIED');
    END IF;
  END IF;

  -- Check for existing overlapping confirmed bookings (belt-and-suspenders before constraint fires)
  SELECT COUNT(*) INTO v_conflict_count
  FROM public.bookings b
  WHERE b.professional_id = p_professional_id
    AND b.status IN ('confirmed', 'pending_completion')
    AND tstzrange(b.shift_start_at, b.shift_end_at, '[)') &&
        tstzrange(v_shift.start_at, v_shift.end_at, '[)');

  IF v_conflict_count > 0 THEN
    RETURN jsonb_build_object('success', false, 'error', 'BOOKING_CONFLICT',
                              'detail', 'Professional has overlapping confirmed booking');
  END IF;

  -- Check required credentials are approved
  SELECT (
    NOT EXISTS (
      SELECT 1 FROM public.job_requirements jr
      JOIN public.jobs j ON j.id = v_shift.job_id
      WHERE jr.job_id = j.id
        AND jr.is_mandatory = true
        AND jr.requirement_type = 'credential'
        AND NOT EXISTS (
          SELECT 1 FROM public.credentials c
          WHERE c.professional_id = p_professional_id
            AND c.credential_type_id = jr.credential_type_id
            AND c.status = 'approved'
            AND (c.expiry_date IS NULL OR c.expiry_date > CURRENT_DATE)
        )
    )
  ) INTO v_credential_ok;

  IF NOT v_credential_ok THEN
    RETURN jsonb_build_object('success', false, 'error', 'MISSING_REQUIRED_CREDENTIALS');
  END IF;

  -- Insert the booking
  INSERT INTO public.bookings (
    shift_id, professional_id, organisation_id,
    shift_start_at, shift_end_at,
    status, idempotency_key, confirmed_at
  )
  SELECT
    v_shift.id,
    p_professional_id,
    (SELECT organisation_id FROM public.jobs WHERE id = v_shift.job_id),
    v_shift.start_at,
    v_shift.end_at,
    'confirmed',
    p_idempotency_key,
    NOW()
  RETURNING id INTO v_booking_id;

  -- Update shift filled count
  UPDATE public.shifts
  SET filled_count = filled_count + 1,
      status = CASE
        WHEN filled_count + 1 >= workers_required THEN 'filled'
        ELSE 'filling'
      END
  WHERE id = p_shift_id;

  -- Write audit log
  INSERT INTO public.audit_logs (actor_id, action, resource_type, resource_id, metadata)
  VALUES (
    p_professional_id,
    'booking_created',
    'booking',
    v_booking_id,
    jsonb_build_object(
      'shift_id', p_shift_id,
      'professional_id', p_professional_id,
      'idempotency_key', p_idempotency_key
    )
  );

  RETURN jsonb_build_object(
    'success', true,
    'booking_id', v_booking_id,
    'idempotent', false
  );

EXCEPTION
  WHEN lock_not_available THEN
    RETURN jsonb_build_object('success', false, 'error', 'CONCURRENT_BOOKING_ATTEMPT',
                              'detail', 'Another booking is being processed; please retry');
  WHEN exclusion_violation THEN
    RETURN jsonb_build_object('success', false, 'error', 'BOOKING_CONFLICT',
                              'detail', 'Exclusion constraint prevented double-booking');
END;
$$;
```

### Layer 3: Edge Function Validation

The `book-shift` Edge Function:

1. Verifies the user's JWT (confirms they are authenticated and active).
2. Validates the request body (shift_id, idempotency_key present and well-formed).
3. Calls `book_shift_atomic()` using the service-role client (which can use SECURITY DEFINER functions).
4. Returns the result to the WeWeb frontend.
5. Handles the locked-row exception gracefully (return 409 with retry guidance).

### Layer 4: Frontend Idempotency

WeWeb generates a UUID4 idempotency key at the moment the user clicks "Confirm Booking". If the user double-clicks, refreshes, or resubmits, the same key is sent. The stored procedure returns the existing booking result without creating a duplicate.

---

## Cancellation Conflict Handling

When a booking is cancelled:

1. The `bookings.status` is set to `cancelled`.
2. The exclusion constraint's `WHERE` clause excludes cancelled bookings, so the slot becomes available again.
3. The shift's `filled_count` is decremented.
4. An audit log is written.
5. A notification is triggered.

Cancellation also goes through an Edge Function to ensure audit logging and to check cancellation business rules (e.g. late-cancellation policies).

---

## Testing Conflict Prevention

Automated tests in `supabase/tests/rls_tests.sql` simulate:

1. Two concurrent booking attempts for the same shift (using `pg_background` or separate transactions).
2. Booking a fully-filled shift.
3. Booking with overlapping time ranges.
4. Replaying the same idempotency key.
5. Booking a suspended professional.
6. Booking without required credentials.
