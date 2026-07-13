-- Shared test helpers (created after migrations). Portable assertion helpers used by the
-- SQL test suite so it runs on plain PostgreSQL and in CI without extra extensions.

create schema if not exists tests;

-- Raise on a failed assertion; NOTICE on success (keeps output readable).
create or replace function tests.assert(cond boolean, msg text)
returns void language plpgsql as $$
begin
  if cond is not true then
    raise exception 'ASSERT FAILED: %', msg;
  end if;
  raise notice 'ok - %', msg;
end;
$$;

-- Assert that an arbitrary SQL statement raises an error (used for RLS/constraint denials).
create or replace function tests.assert_throws(stmt text, msg text)
returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when others then
    raise notice 'ok - % (denied: %)', msg, sqlerrm;
    return;
  end;
  raise exception 'ASSERT FAILED: expected error but statement succeeded: %', msg;
end;
$$;

-- Create a test auth user (+ profile via trigger). Returns the id.
create or replace function tests.create_user(_id uuid, _email text)
returns uuid language plpgsql as $$
begin
  insert into auth.users (id, email) values (_id, _email)
  on conflict (id) do nothing;
  return _id;
end;
$$;

-- Impersonate a user for subsequent statements in the transaction.
create or replace function tests.login(_id uuid)
returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', _id, 'role', 'authenticated')::text, true);
end;
$$;

create or replace function tests.logout()
returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '', true);
end;
$$;

grant usage on schema tests to anon, authenticated, service_role;
grant execute on all functions in schema tests to anon, authenticated, service_role;
