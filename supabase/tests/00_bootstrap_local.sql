-- Local test bootstrap ONLY. Not a production migration.
-- Emulates the parts of a Supabase project the migrations depend on (auth schema, roles,
-- auth.uid()) so the schema, RLS, and stored procedures can be validated on a plain
-- PostgreSQL instance. On a real Supabase project these already exist.

-- Roles used by RLS. service_role bypasses RLS like Supabase's service role.
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin bypassrls; end if;
end $$;

grant usage on schema public to anon, authenticated, service_role;

-- Minimal auth schema stub.
create schema if not exists auth;

create table if not exists auth.users (
  id                 uuid primary key default gen_random_uuid(),
  instance_id        uuid default '00000000-0000-0000-0000-000000000000',
  aud                text default 'authenticated',
  role               text default 'authenticated',
  email              text,
  encrypted_password text,
  raw_user_meta_data jsonb default '{}'::jsonb,
  raw_app_meta_data  jsonb default '{}'::jsonb,
  created_at         timestamptz default now(),
  updated_at         timestamptz default now()
);

-- Supabase-compatible auth.uid(): reads the 'sub' claim from request.jwt.claims.
create or replace function auth.uid()
returns uuid
language sql
stable
as $$
  select nullif(current_setting('request.jwt.claims', true)::json->>'sub', '')::uuid;
$$;

grant usage on schema auth to anon, authenticated, service_role;
