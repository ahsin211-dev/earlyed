-- EarlyEd Booking Conflict Test Suite
-- Run: psql "$DATABASE_URL" -f tests/booking/conflict_tests.sql

\set ON_ERROR_STOP on

BEGIN;

-- Setup test data
INSERT INTO profiles (id, email, account_status) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'booking_prof@test.local', 'active'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'booking_org@test.local', 'active')
ON CONFLICT DO NOTHING;

INSERT INTO professional_profiles (id, user_id, verification_status) VALUES
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'verified')
ON CONFLICT (user_id) DO NOTHING;

INSERT INTO organizations (id, legal_name) VALUES
  ('cccccccc-cccc-cccc-cccc-ccccccccccc1', 'Booking Test Org')
ON CONFLICT DO NOTHING;

INSERT INTO organization_members (organization_id, user_id, role, accepted_at) VALUES
  ('cccccccc-cccc-cccc-cccc-ccccccccccc1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'owner', now())
ON CONFLICT DO NOTHING;

INSERT INTO organization_locations (id, organization_id, name) VALUES
  ('dddddddd-dddd-dddd-dddd-ddddddddddd1', 'cccccccc-cccc-cccc-cccc-ccccccccccc1', 'Main')
ON CONFLICT DO NOTHING;

INSERT INTO jobs (id, organization_id, location_id, title, status, job_type) VALUES
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1', 'cccccccc-cccc-cccc-cccc-ccccccccccc1',
   'dddddddd-dddd-dddd-dddd-ddddddddddd1', 'Test Shift Job', 'published', 'shift')
ON CONFLICT DO NOTHING;

INSERT INTO shifts (id, job_id, starts_at, ends_at, slots_total, slots_filled, status) VALUES
  ('ffffffff-ffff-ffff-ffff-fffffffffff1', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1',
   now() + interval '1 day', now() + interval '1 day 4 hours', 1, 0, 'open'),
  ('ffffffff-ffff-ffff-ffff-fffffffffff2', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeee1',
   now() + interval '1 day 2 hours', now() + interval '1 day 6 hours', 1, 0, 'open')
ON CONFLICT DO NOTHING;

-- Add availability for professional
INSERT INTO availability_rules (professional_id, day_of_week, start_time, end_time) VALUES
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1',
   EXTRACT(DOW FROM now() + interval '1 day')::integer,
   '00:00', '23:59')
ON CONFLICT DO NOTHING;

-- Test 1: Successful booking
DO $$
DECLARE
  v_booking bookings%ROWTYPE;
BEGIN
  SELECT * INTO v_booking FROM create_booking_secure(
    'ffffffff-ffff-ffff-ffff-fffffffffff1',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1',
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
    'idem-test-001',
    false
  );
  IF v_booking.id IS NULL THEN
    RAISE EXCEPTION 'FAIL: Booking should succeed';
  END IF;
  RAISE NOTICE 'PASS: Booking created successfully';
END $$;

-- Test 2: Idempotency - same key returns same booking
DO $$
DECLARE
  v_booking1 bookings%ROWTYPE;
  v_booking2 bookings%ROWTYPE;
BEGIN
  SELECT * INTO v_booking1 FROM create_booking_secure(
    'ffffffff-ffff-ffff-ffff-fffffffffff1',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1',
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
    'idem-test-001',
    false
  );
  SELECT * INTO v_booking2 FROM create_booking_secure(
    'ffffffff-ffff-ffff-ffff-fffffffffff1',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1',
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
    'idem-test-001',
    false
  );
  IF v_booking1.id != v_booking2.id THEN
    RAISE EXCEPTION 'FAIL: Idempotency should return same booking';
  END IF;
  RAISE NOTICE 'PASS: Idempotent booking returns same record';
END $$;

-- Test 3: Shift full - second professional rejected
DO $$
DECLARE
  v_prof2 uuid := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2';
BEGIN
  INSERT INTO profiles (id, email, account_status) VALUES
    ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa3', 'prof2@test.local', 'active')
  ON CONFLICT DO NOTHING;

  INSERT INTO professional_profiles (id, user_id, verification_status) VALUES
    (v_prof2, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa3', 'verified')
  ON CONFLICT (user_id) DO NOTHING;

  INSERT INTO availability_rules (professional_id, day_of_week, start_time, end_time) VALUES
    (v_prof2, EXTRACT(DOW FROM now() + interval '1 day')::integer, '00:00', '23:59')
  ON CONFLICT DO NOTHING;

  BEGIN
    PERFORM create_booking_secure(
      'ffffffff-ffff-ffff-ffff-fffffffffff1',
      v_prof2,
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
      'idem-test-002',
      false
    );
    RAISE EXCEPTION 'FAIL: Should reject when shift is full';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%SHIFT_FULL%' OR SQLERRM LIKE '%P0003%' THEN
      RAISE NOTICE 'PASS: Shift full correctly rejected';
    ELSE
      RAISE;
    END IF;
  END;
END $$;

-- Test 4: Overlapping booking rejected
DO $$
BEGIN
  BEGIN
    PERFORM create_booking_secure(
      'ffffffff-ffff-ffff-ffff-fffffffffff2',
      'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1',
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
      'idem-test-003',
      false
    );
    RAISE EXCEPTION 'FAIL: Should reject overlapping booking';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%BOOKING_OVERLAP%' OR SQLERRM LIKE '%P0011%' OR SQLERRM LIKE '%exclusion%' THEN
      RAISE NOTICE 'PASS: Overlapping booking correctly rejected';
    ELSE
      RAISE;
    END IF;
  END;
END $$;

-- Test 5: Duplicate application constraint
DO $$
BEGIN
  INSERT INTO applications (shift_id, professional_id) VALUES
    ('ffffffff-ffff-ffff-ffff-fffffffffff2', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');
  BEGIN
    INSERT INTO applications (shift_id, professional_id) VALUES
      ('ffffffff-ffff-ffff-ffff-fffffffffff2', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1');
    RAISE EXCEPTION 'FAIL: Duplicate application should be rejected';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'PASS: Duplicate application constraint works';
  END;
END $$;

ROLLBACK;

\echo 'All booking conflict tests completed successfully.'
