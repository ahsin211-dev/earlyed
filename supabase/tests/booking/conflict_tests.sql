-- Booking conflict tests
-- Validates exclusion constraint and confirm_booking RPC behavior

BEGIN;

-- Test setup would require seed auth.users in integration environment.
-- This file documents expected test cases for CI with Supabase local.

/*
TEST CASE 1: Overlapping bookings rejected
  - Professional booked shift A: 09:00-17:00
  - Attempt shift B: 14:00-18:00 same day
  - Expected: PROFESSIONAL_OVERLAP

TEST CASE 2: Shift capacity enforced
  - Shift workers_required = 1
  - Two concurrent confirm_booking calls
  - Expected: one succeeds, one SHIFT_FULL

TEST CASE 3: Idempotency
  - Same idempotency_key twice
  - Expected: same booking returned, no duplicate

TEST CASE 4: Cancelled booking frees slot
  - Cancel confirmed booking
  - New confirm succeeds

TEST CASE 5: Missing credential
  - Job requires WWCC
  - Professional without approved WWCC
  - Expected: MISSING_CREDENTIAL
*/

DO $$
BEGIN
  RAISE NOTICE 'Booking conflict test cases defined. Run against supabase local with seed data.';
END $$;

ROLLBACK;
