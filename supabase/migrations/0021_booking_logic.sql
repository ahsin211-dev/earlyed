-- 0021 — Booking concurrency logic: slot maintenance, status transitions, accept_booking.

-- Keep shifts.booked_count in sync with active bookings. Acts as a backstop; the
-- accept_booking procedure also checks availability explicitly before inserting.
create or replace function app.sync_shift_booked_count()
returns trigger
language plpgsql
security definer
set search_path = app, public, pg_temp
as $$
declare
  _shift uuid := coalesce(new.shift_id, old.shift_id);
begin
  update public.shifts s
    set booked_count = (
      select count(*) from public.bookings b
      where b.shift_id = _shift and b.status in ('confirmed', 'in_progress')
    )
    where s.id = _shift;
  return null;
end;
$$;

create trigger trg_bookings_sync_count
  after insert or update of status or delete on bookings
  for each row execute function app.sync_shift_booked_count();

-- Validate booking status transitions.
create or replace function app.validate_booking_transition()
returns trigger
language plpgsql
as $$
begin
  if old.status = new.status then
    return new;
  end if;
  if not (
    (old.status = 'confirmed'   and new.status in ('in_progress','cancelled','no_show','disputed'))
    or (old.status = 'in_progress' and new.status in ('completed','cancelled','disputed'))
    or (old.status = 'disputed'  and new.status in ('completed','cancelled'))
  ) then
    raise exception 'invalid booking status transition from % to %', old.status, new.status
      using errcode = 'check_violation';
  end if;
  if new.status = 'cancelled' and new.cancelled_at is null then
    new.cancelled_at := now();
  end if;
  return new;
end;
$$;

create trigger trg_bookings_transition
  before update of status on bookings
  for each row execute function app.validate_booking_transition();

-- Atomic, race-safe booking creation. Called by the booking-accept Edge Function
-- (service role). Authorization is re-checked here against the passed actor because
-- auth.uid() is not available under the service role.
create or replace function app.accept_booking(
  _shift uuid,
  _professional uuid,
  _actor uuid,
  _application uuid default null,
  _idempotency_key text default null
) returns public.bookings
language plpgsql
security definer
set search_path = app, public, pg_temp
as $$
declare
  _shift_row      public.shifts%rowtype;
  _job_row        public.jobs%rowtype;
  _booking        public.bookings%rowtype;
  _missing        integer;
begin
  -- Idempotency: return the existing booking if this request was already processed.
  if _idempotency_key is not null then
    select * into _booking from public.bookings where idempotency_key = _idempotency_key;
    if found then
      return _booking;
    end if;
  end if;

  -- Lock the shift row to serialize concurrent acceptors for the same shift.
  select * into _shift_row from public.shifts where id = _shift for update;
  if not found then
    raise exception 'shift not found' using errcode = 'no_data_found';
  end if;

  select * into _job_row from public.jobs where id = _shift_row.job_id;

  -- AuthZ: actor must be an active org member with a scheduling role.
  if not exists (
    select 1 from public.organization_members m
    join public.profiles p on p.id = m.user_id
    where m.org_id = _job_row.org_id
      and m.user_id = _actor
      and m.role in ('owner','manager','recruiter')
      and p.status = 'active'
  ) then
    raise exception 'actor % not authorized to book for org %', _actor, _job_row.org_id
      using errcode = 'insufficient_privilege';
  end if;

  -- Professional must be active (not suspended/deleted).
  if not exists (
    select 1 from public.profiles where id = _professional and status = 'active'
  ) then
    raise exception 'professional % is not active', _professional
      using errcode = 'check_violation';
  end if;

  -- All mandatory credential requirements must be approved and unexpired.
  select count(*) into _missing
  from public.job_requirements jr
  where jr.job_id = _job_row.id
    and jr.is_mandatory
    and jr.credential_type_id is not null
    and not exists (
      select 1 from public.credentials c
      where c.owner_id = _professional
        and c.type_id = jr.credential_type_id
        and c.status = 'approved'
        and (c.expires_on is null or c.expires_on >= current_date)
        and c.deleted_at is null
    );
  if _missing > 0 then
    raise exception 'professional % missing % required credential(s)', _professional, _missing
      using errcode = 'check_violation';
  end if;

  -- Slot availability (row is locked above).
  if _shift_row.booked_count >= _shift_row.slots then
    raise exception 'shift % is full', _shift using errcode = 'check_violation';
  end if;

  -- Insert. The exclusion constraint bookings_no_overlap and unique(shift_id,
  -- professional_id) are the final backstops against overlaps and duplicates.
  insert into public.bookings(
    shift_id, job_id, org_id, professional_id, application_id, status,
    starts_at, ends_at, idempotency_key, created_by
  ) values (
    _shift, _job_row.id, _job_row.org_id, _professional, _application, 'confirmed',
    _shift_row.starts_at, _shift_row.ends_at, _idempotency_key, _actor
  ) returning * into _booking;

  -- Reflect acceptance on the originating application, if any.
  if _application is not null then
    update public.applications set status = 'accepted', updated_at = now()
    where id = _application;
  end if;

  perform app.write_audit_log(
    _actor, 'booking.created', 'booking', _booking.id::text,
    null,
    jsonb_build_object('shift_id', _shift, 'professional_id', _professional, 'org_id', _job_row.org_id),
    jsonb_build_object('via', 'accept_booking')
  );

  return _booking;
end;
$$;

revoke all on function app.accept_booking(uuid, uuid, uuid, uuid, text) from public;
grant execute on function app.accept_booking(uuid, uuid, uuid, uuid, text) to service_role;

-- Thin public wrapper so PostgREST (service role, from the booking-accept Edge Function)
-- can invoke the procedure. Exposed only to the service role — never to anon/authenticated.
create or replace function public.accept_booking(
  _shift uuid,
  _professional uuid,
  _actor uuid,
  _application uuid default null,
  _idempotency_key text default null
) returns public.bookings
language sql
security definer
set search_path = app, public, pg_temp
as $$
  select app.accept_booking(_shift, _professional, _actor, _application, _idempotency_key);
$$;

revoke all on function public.accept_booking(uuid, uuid, uuid, uuid, text) from public;
grant execute on function public.accept_booking(uuid, uuid, uuid, uuid, text) to service_role;
