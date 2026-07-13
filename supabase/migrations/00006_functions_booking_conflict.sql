-- EarlyEd Platform: Booking Conflict Prevention (Proof of Concept)
-- Migration: 00006

CREATE OR REPLACE FUNCTION create_booking_secure(
  p_shift_id uuid,
  p_professional_id uuid,
  p_confirmed_by uuid,
  p_idempotency_key text,
  p_require_verified boolean DEFAULT true,
  p_pay_rate numeric DEFAULT NULL
)
RETURNS bookings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_shift shifts%ROWTYPE;
  v_job jobs%ROWTYPE;
  v_prof professional_profiles%ROWTYPE;
  v_profile profiles%ROWTYPE;
  v_booking bookings%ROWTYPE;
  v_org_id uuid;
BEGIN
  -- Idempotency: return existing booking
  IF p_idempotency_key IS NOT NULL THEN
    SELECT * INTO v_booking FROM bookings WHERE idempotency_key = p_idempotency_key;
    IF FOUND THEN
      RETURN v_booking;
    END IF;
  END IF;

  -- Lock shift row for concurrent booking safety
  SELECT * INTO v_shift FROM shifts WHERE id = p_shift_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'SHIFT_NOT_FOUND' USING ERRCODE = 'P0001';
  END IF;

  SELECT * INTO v_job FROM jobs WHERE id = v_shift.job_id;
  v_org_id := v_job.organization_id;

  -- Validate shift is bookable
  IF v_shift.status NOT IN ('open', 'partially_filled') THEN
    RAISE EXCEPTION 'SHIFT_NOT_BOOKABLE' USING ERRCODE = 'P0002';
  END IF;

  IF v_shift.slots_filled >= v_shift.slots_total THEN
    RAISE EXCEPTION 'SHIFT_FULL' USING ERRCODE = 'P0003';
  END IF;

  IF v_job.status NOT IN ('published', 'filled') THEN
    RAISE EXCEPTION 'JOB_NOT_PUBLISHED' USING ERRCODE = 'P0004';
  END IF;

  -- Validate professional
  SELECT * INTO v_prof FROM professional_profiles WHERE id = p_professional_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'PROFESSIONAL_NOT_FOUND' USING ERRCODE = 'P0005';
  END IF;

  SELECT * INTO v_profile FROM profiles WHERE id = v_prof.user_id;
  IF v_profile.account_status != 'active' OR v_profile.deleted_at IS NOT NULL THEN
    RAISE EXCEPTION 'PROFESSIONAL_SUSPENDED' USING ERRCODE = 'P0006';
  END IF;

  IF p_require_verified AND v_prof.verification_status != 'verified' THEN
    RAISE EXCEPTION 'PROFESSIONAL_UNVERIFIED' USING ERRCODE = 'P0007';
  END IF;

  -- Validate credentials
  IF NOT professional_meets_job_requirements(p_professional_id, v_job.id) THEN
    RAISE EXCEPTION 'CREDENTIALS_MISSING' USING ERRCODE = 'P0008';
  END IF;

  -- Validate availability
  IF NOT is_professional_available(p_professional_id, v_shift.starts_at, v_shift.ends_at) THEN
    RAISE EXCEPTION 'PROFESSIONAL_UNAVAILABLE' USING ERRCODE = 'P0009';
  END IF;

  -- Insert booking (EXCLUDE constraint handles overlap races)
  BEGIN
    INSERT INTO bookings (
      shift_id, professional_id, organization_id,
      status, starts_at, ends_at, pay_rate,
      idempotency_key, confirmed_by
    ) VALUES (
      p_shift_id, p_professional_id, v_org_id,
      'confirmed', v_shift.starts_at, v_shift.ends_at,
      COALESCE(p_pay_rate, v_shift.pay_rate),
      p_idempotency_key, p_confirmed_by
    )
    RETURNING * INTO v_booking;
  EXCEPTION
    WHEN unique_violation THEN
      RAISE EXCEPTION 'DUPLICATE_BOOKING' USING ERRCODE = 'P0010';
    WHEN exclusion_violation THEN
      RAISE EXCEPTION 'BOOKING_OVERLAP' USING ERRCODE = 'P0011';
  END;

  -- Update shift capacity
  UPDATE shifts SET
    slots_filled = slots_filled + 1,
    status = CASE
      WHEN slots_filled + 1 >= slots_total THEN 'filled'::shift_status
      ELSE 'partially_filled'::shift_status
    END,
    updated_at = now()
  WHERE id = p_shift_id;

  -- Update application if exists
  UPDATE applications SET status = 'accepted', updated_at = now()
  WHERE shift_id = p_shift_id AND professional_id = p_professional_id AND status = 'pending';

  -- Audit log
  PERFORM write_audit_log(
    p_confirmed_by,
    'booking.created',
    'booking',
    v_booking.id,
    jsonb_build_object(
      'shift_id', p_shift_id,
      'professional_id', p_professional_id,
      'organization_id', v_org_id
    )
  );

  RETURN v_booking;
END;
$$;

-- Grant execute to authenticated (Edge Function validates org membership before call)
GRANT EXECUTE ON FUNCTION create_booking_secure TO authenticated;
GRANT EXECUTE ON FUNCTION create_booking_secure TO service_role;
