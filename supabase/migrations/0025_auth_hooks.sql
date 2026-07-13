-- 0025 — Auth integration: auto-provision a profile + default notification prefs when a
-- Supabase auth user is created. Runs as definer so it can write to RLS-protected tables.

create or replace function app.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = app, public, pg_temp
as $$
begin
  insert into public.profiles (id, email, full_name)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'full_name', null)
  )
  on conflict (id) do nothing;

  insert into public.notification_preferences (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

-- Attach to auth.users. Guarded so re-running the migration replaces the trigger.
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function app.handle_new_user();
