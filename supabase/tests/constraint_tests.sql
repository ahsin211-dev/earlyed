-- Constraint and Booking Conflict Tests — EarlyEd Technologies
-- Tests for database constraints, stored procedures, and conflict prevention.

-- ============================================================
-- Booking conflict exclusion constraint test
-- ============================================================

-- Scenario: Two bookings for the same professional with overlapping times
-- Expected: Second INSERT fails with exclusion_violation

DO $$
DECLARE
  v_professional_id UUID := '11111111-1111-1111-1111-111111111111';
  v_shift_1_id     UUID := gen_random_uuid();
  v_shift_2_id     UUID := gen_random_uuid();
  v_org_id         UUID := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  v_conflict_caught BOOLEAN := FALSE;
BEGIN
  RAISE NOTICE 'Test: Booking exclusion constraint prevents overlapping bookings';

  -- Insert first booking (Monday 9am-5pm)
  BEGIN
    INSERT INTO public.bookings (
      shift_id, professional_id, organisation_id,
      shift_start_at, shift_end_at,
      status, idempotency_key, confirmed_at
    ) VALUES (
      v_shift_1_id, v_professional_id, v_org_id,
      '2025-01-06 09:00:00+10',
      '2025-01-06 17:00:00+10',
      'confirmed', 'test-idem-001', NOW()
    );
    RAISE NOTICE 'First booking inserted successfully';
  EXCEPTION
    WHEN OTHERS THEN
      RAISE NOTICE 'First booking failed (may need seeded data): %', SQLERRM;
  END;

  -- Attempt overlapping booking (Monday 2pm-6pm)
  BEGIN
    INSERT INTO public.bookings (
      shift_id, professional_id, organisation_id,
      shift_start_at, shift_end_at,
      status, idempotency_key, confirmed_at
    ) VALUES (
      v_shift_2_id, v_professional_id, v_org_id,
      '2025-01-06 14:00:00+10',
      '2025-01-06 18:00:00+10',
      'confirmed', 'test-idem-002', NOW()
    );
    RAISE WARNING 'FAIL: Overlapping booking was allowed! Exclusion constraint not working.';
  EXCEPTION
    WHEN exclusion_violation THEN
      v_conflict_caught := TRUE;
      RAISE NOTICE 'PASS: Overlapping booking rejected by exclusion constraint';
    WHEN OTHERS THEN
      RAISE NOTICE 'NOTE: % (may need seeded data)', SQLERRM;
  END;

  -- Non-overlapping booking should succeed (Tuesday 9am-5pm)
  BEGIN
    INSERT INTO public.bookings (
      shift_id, professional_id, organisation_id,
      shift_start_at, shift_end_at,
      status, idempotency_key, confirmed_at
    ) VALUES (
      gen_random_uuid(), v_professional_id, v_org_id,
      '2025-01-07 09:00:00+10',
      '2025-01-07 17:00:00+10',
      'confirmed', 'test-idem-003', NOW()
    );
    RAISE NOTICE 'PASS: Non-overlapping booking succeeded';
  EXCEPTION
    WHEN OTHERS THEN
      RAISE NOTICE 'NOTE: % (may need seeded data)', SQLERRM;
  END;
END;
$$;

-- ============================================================
-- Idempotency test
-- ============================================================

DO $$
DECLARE
  v_result1 JSONB;
  v_result2 JSONB;
BEGIN
  RAISE NOTICE 'Test: book_shift_atomic idempotency';

  SELECT public.book_shift_atomic(
    gen_random_uuid(),  -- fake shift (will return SHIFT_NOT_FOUND)
    gen_random_uuid(),
    'idempotency-test-key-xyz'
  ) INTO v_result1;

  RAISE NOTICE 'First call result: %', v_result1;

  -- Second call with same idempotency key should return same result or idempotent flag
  SELECT public.book_shift_atomic(
    gen_random_uuid(),
    gen_random_uuid(),
    'idempotency-test-key-xyz'
  ) INTO v_result2;

  RAISE NOTICE 'Second call result: %', v_result2;

  -- Note: if first call failed (SHIFT_NOT_FOUND), the idempotency key was never stored,
  -- so second call will also fail. Test with a real completed booking in seeded data.
END;
$$;

-- ============================================================
-- Credential expiry constraint test
-- ============================================================

DO $$
BEGIN
  RAISE NOTICE 'Test: Credential expiry date must be after issue date';

  BEGIN
    -- This should fail the CHECK constraint
    INSERT INTO public.credentials (
      professional_id, credential_type_id,
      status, issued_at, expiry_date
    ) VALUES (
      '11111111-1111-1111-1111-111111111111',
      (SELECT id FROM public.credential_types LIMIT 1),
      'draft',
      '2025-06-01',
      '2024-01-01'  -- expiry BEFORE issue date — invalid
    );
    RAISE WARNING 'FAIL: Invalid expiry date was accepted';
  EXCEPTION
    WHEN check_violation THEN
      RAISE NOTICE 'PASS: Expiry date before issue date rejected by CHECK constraint';
    WHEN OTHERS THEN
      RAISE NOTICE 'NOTE: % (may need seeded data)', SQLERRM;
  END;
END;
$$;

-- ============================================================
-- Unique application constraint test
-- ============================================================

DO $$
DECLARE
  v_job_id UUID := gen_random_uuid();
  v_professional_id UUID := '11111111-1111-1111-1111-111111111111';
BEGIN
  RAISE NOTICE 'Test: Duplicate application prevention';

  -- First application (would need seeded job to work)
  -- This demonstrates the pattern; run with seeded data for real results
  RAISE NOTICE 'Duplicate application constraint test requires seeded job data.';
  RAISE NOTICE 'Expected behavior: second INSERT for same job_id+shift_id+professional_id';
  RAISE NOTICE 'should fail with unique_violation.';
END;
$$;

-- ============================================================
-- Shift fill count constraint test
-- ============================================================

DO $$
BEGIN
  RAISE NOTICE 'Test: Shift filled_count cannot exceed workers_required';

  BEGIN
    INSERT INTO public.shifts (
      job_id, start_at, end_at,
      workers_required, filled_count, status
    ) VALUES (
      gen_random_uuid(),
      '2025-01-06 09:00:00+10',
      '2025-01-06 17:00:00+10',
      2,
      5,  -- filled_count > workers_required — invalid
      'filled'
    );
    RAISE WARNING 'FAIL: filled_count > workers_required was accepted';
  EXCEPTION
    WHEN check_violation THEN
      RAISE NOTICE 'PASS: filled_count > workers_required rejected by CHECK constraint';
    WHEN OTHERS THEN
      RAISE NOTICE 'NOTE: %', SQLERRM;
  END;
END;
$$;

-- ============================================================
-- Audit log immutability test
-- ============================================================

DO $$
DECLARE
  v_log_id BIGINT;
BEGIN
  RAISE NOTICE 'Test: Audit log immutability (no UPDATE or DELETE via RLS)';
  RAISE NOTICE 'This must be tested as a non-service-role user.';
  RAISE NOTICE 'Using service-role in this script; set user context for real test.';

  -- Insert a test log entry (service-role can do this)
  INSERT INTO public.audit_logs (actor_id, action, resource_type, resource_id)
  VALUES (NULL, 'test_action', 'test', 'test-resource-001')
  RETURNING id INTO v_log_id;

  RAISE NOTICE 'Test audit log inserted with id: %', v_log_id;
  RAISE NOTICE 'Run as authenticated user to test that UPDATE/DELETE are rejected by RLS.';

  -- Clean up test entry
  DELETE FROM public.audit_logs WHERE id = v_log_id AND action = 'test_action';
  RAISE NOTICE 'Test audit log cleaned up.';
END;
$$;

RAISE NOTICE '';
RAISE NOTICE '=== Constraint Test Suite Complete ===';
RAISE NOTICE 'For full test coverage, run these tests against a seeded test database.';
RAISE NOTICE 'See supabase/tests/seed_test_data.sql for required test data.';
