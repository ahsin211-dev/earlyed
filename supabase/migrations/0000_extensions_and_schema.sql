-- 0000 — Extensions, app schema, shared utility functions
-- Idempotent where practical so it is safe to re-run on a clean database.

create extension if not exists pgcrypto;   -- gen_random_uuid()
create extension if not exists btree_gist; -- exclusion constraints on scalar + range
create extension if not exists citext;     -- case-insensitive email/text

-- Dedicated schema for authorization helpers and privileged procedures.
create schema if not exists app;

-- Restrict the app schema: only the service role executes privileged procedures
-- directly; RLS helper functions are granted to authenticated/anon explicitly.
revoke all on schema app from public;
grant usage on schema app to anon, authenticated, service_role;

-- Shared updated_at trigger.
create or replace function app.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- Optimistic-locking bump: increments version on every update.
create or replace function app.bump_version()
returns trigger
language plpgsql
as $$
begin
  new.version := coalesce(old.version, 0) + 1;
  new.updated_at := now();
  return new;
end;
$$;

-- Great-circle distance in kilometres (haversine). Portable alternative to PostGIS;
-- swap for geography(Point,4326) + ST_DWithin if PostGIS is enabled.
create or replace function app.distance_km(
  lat1 double precision, lon1 double precision,
  lat2 double precision, lon2 double precision
) returns double precision
language sql
immutable
parallel safe
as $$
  select case
    when lat1 is null or lon1 is null or lat2 is null or lon2 is null then null
    else 6371 * 2 * asin(sqrt(
      power(sin(radians(lat2 - lat1) / 2), 2) +
      cos(radians(lat1)) * cos(radians(lat2)) *
      power(sin(radians(lon2 - lon1) / 2), 2)
    ))
  end;
$$;
