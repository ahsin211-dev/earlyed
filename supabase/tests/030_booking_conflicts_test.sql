-- Booking conflict / concurrency proof-of-concept tests. See docs/06.
begin;

-- ---- Fixtures ----
select tests.create_user('d1111111-1111-1111-1111-111111111111', 'p1@test.dev');
select tests.create_user('d2222222-2222-2222-2222-222222222222', 'p2@test.dev');
select tests.create_user('e1111111-1111-1111-1111-111111111111', 'owner@test.dev');

insert into user_roles(user_id, role) values
  ('d1111111-1111-1111-1111-111111111111','professional'),
  ('d2222222-2222-2222-2222-222222222222','professional');
insert into professional_profiles(user_id, verification_status, open_to_work) values
  ('d1111111-1111-1111-1111-111111111111','verified',true),
  ('d2222222-2222-2222-2222-222222222222','verified',true);

insert into organizations(id, legal_name, created_by)
values ('f1111111-1111-1111-1111-111111111111','Booking Org','e1111111-1111-1111-1111-111111111111');
insert into organization_members(org_id, user_id, role)
values ('f1111111-1111-1111-1111-111111111111','e1111111-1111-1111-1111-111111111111','owner');

insert into jobs(id, org_id, title, job_type, status, visibility, published_at, created_by)
values ('c1111111-1111-1111-1111-111111111111','f1111111-1111-1111-1111-111111111111',
        'Shift Job','one_time_shift','published','public', now(),
        'e1111111-1111-1111-1111-111111111111');

insert into shifts(id, job_id, starts_at, ends_at, slots) values
  ('a0000001-0000-0000-0000-000000000001','c1111111-1111-1111-1111-111111111111','2030-01-01 10:00+00','2030-01-01 14:00+00',1),
  ('a0000002-0000-0000-0000-000000000002','c1111111-1111-1111-1111-111111111111','2030-01-01 12:00+00','2030-01-01 16:00+00',1),
  ('a0000003-0000-0000-0000-000000000003','c1111111-1111-1111-1111-111111111111','2030-01-01 20:00+00','2030-01-01 22:00+00',1),
  ('a0000004-0000-0000-0000-000000000004','c1111111-1111-1111-1111-111111111111','2030-01-02 10:00+00','2030-01-02 12:00+00',1),
  ('a000000a-0000-0000-0000-00000000000a','c1111111-1111-1111-1111-111111111111','2030-01-03 09:00+00','2030-01-03 11:00+00',1),
  ('a000000b-0000-0000-0000-00000000000b','c1111111-1111-1111-1111-111111111111','2030-01-03 10:00+00','2030-01-03 12:00+00',1);

-- 1. Successful booking.
select public.accept_booking(
  'a0000001-0000-0000-0000-000000000001','d1111111-1111-1111-1111-111111111111',
  'e1111111-1111-1111-1111-111111111111');
select tests.assert(
  (select count(*) from bookings where shift_id = 'a0000001-0000-0000-0000-000000000001'
     and professional_id = 'd1111111-1111-1111-1111-111111111111' and status = 'confirmed') = 1,
  'booking is created and confirmed');
select tests.assert(
  (select booked_count from shifts where id = 'a0000001-0000-0000-0000-000000000001') = 1,
  'shift booked_count incremented by trigger');

-- 2. Overlapping confirmed booking for the same professional is rejected.
select tests.assert_throws(
  $$select public.accept_booking(
      'a0000002-0000-0000-0000-000000000002','d1111111-1111-1111-1111-111111111111',
      'e1111111-1111-1111-1111-111111111111')$$,
  'overlapping booking for same professional rejected (exclusion constraint)');

-- 3. Unauthorized actor cannot book.
select tests.assert_throws(
  $$select public.accept_booking(
      'a0000003-0000-0000-0000-000000000003','d1111111-1111-1111-1111-111111111111',
      'd2222222-2222-2222-2222-222222222222')$$,
  'non-member actor cannot create a booking');

-- 4. Over-filling a single-slot shift is rejected.
select public.accept_booking(
  'a0000003-0000-0000-0000-000000000003','d1111111-1111-1111-1111-111111111111',
  'e1111111-1111-1111-1111-111111111111');  -- fills the 1 slot
select tests.assert_throws(
  $$select public.accept_booking(
      'a0000003-0000-0000-0000-000000000003','d2222222-2222-2222-2222-222222222222',
      'e1111111-1111-1111-1111-111111111111')$$,
  'over-filling a full shift is rejected');

-- 5. Idempotency: replaying the same key returns the existing booking (no duplicate).
select public.accept_booking(
  'a0000004-0000-0000-0000-000000000004','d1111111-1111-1111-1111-111111111111',
  'e1111111-1111-1111-1111-111111111111', null, 'idem-key-1');
select public.accept_booking(
  'a0000004-0000-0000-0000-000000000004','d1111111-1111-1111-1111-111111111111',
  'e1111111-1111-1111-1111-111111111111', null, 'idem-key-1');
select tests.assert(
  (select count(*) from bookings where idempotency_key = 'idem-key-1') = 1,
  'idempotent re-submit does not create a duplicate booking');

-- 6. A cancelled booking frees the time window for a new (overlapping) booking.
select public.accept_booking(
  'a000000a-0000-0000-0000-00000000000a','d1111111-1111-1111-1111-111111111111',
  'e1111111-1111-1111-1111-111111111111');
update bookings set status = 'cancelled'
  where shift_id = 'a000000a-0000-0000-0000-00000000000a'
    and professional_id = 'd1111111-1111-1111-1111-111111111111';
select public.accept_booking(
  'a000000b-0000-0000-0000-00000000000b','d1111111-1111-1111-1111-111111111111',
  'e1111111-1111-1111-1111-111111111111');
select tests.assert(
  (select count(*) from bookings where shift_id = 'a000000b-0000-0000-0000-00000000000b'
     and status = 'confirmed') = 1,
  'cancelled booking does not block a new overlapping booking');

rollback;
