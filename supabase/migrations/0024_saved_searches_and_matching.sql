-- 0024 — Saved searches + matching-engine scaffolding.

create table saved_searches (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references profiles(id) on delete cascade,
  name        text not null,
  target      text not null check (target in ('jobs','professionals')),
  filters     jsonb not null default '{}'::jsonb,
  notify      boolean not null default false,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create trigger trg_saved_updated_at
  before update on saved_searches
  for each row execute function app.set_updated_at();
create index idx_saved_user on saved_searches(user_id);

grant select, insert, update, delete on saved_searches to authenticated;
alter table saved_searches enable row level security;
alter table saved_searches force row level security;
create policy saved_all on saved_searches for all
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- Matching engine scaffold. A transparent, explainable score (0..100) combining
-- credential, location, and availability compatibility. Designed to be extended
-- (weights, recency, rating) without schema changes. SECURITY DEFINER so an authorized
-- org can score candidates it may not yet have a relationship with.
-- ---------------------------------------------------------------------------
create or replace function app.match_score(_job uuid, _professional uuid)
returns integer
language sql
stable
security definer
set search_path = app, public, pg_temp
as $$
  with j as (select * from public.jobs where id = _job),
  reqs as (
    select count(*) as total,
           count(*) filter (where exists (
             select 1 from public.credentials c
             where c.owner_id = _professional and c.type_id = jr.credential_type_id
               and c.status = 'approved'
               and (c.expires_on is null or c.expires_on >= current_date)
               and c.deleted_at is null
           )) as met
    from public.job_requirements jr
    where jr.job_id = _job and jr.credential_type_id is not null and jr.is_mandatory
  ),
  loc as (
    select case
      when j.latitude is null or pp.latitude is null then 0.5
      else greatest(0, 1 - (app.distance_km(j.latitude, j.longitude, pp.latitude, pp.longitude)
                            / nullif(pp.travel_radius_km, 0)))
    end as score
    from j, public.professional_profiles pp where pp.user_id = _professional
  )
  select round((
      0.6 * (case when (select total from reqs) = 0 then 1
                  else (select met::numeric / total from reqs) end)
    + 0.3 * coalesce((select least(greatest(score,0),1) from loc), 0.5)
    + 0.1 * (case when exists (select 1 from public.professional_profiles pp
                               where pp.user_id = _professional and pp.open_to_work) then 1 else 0 end)
  ) * 100)::int;
$$;

-- Recommended candidates for a job (organization-facing). Honors visibility + verification.
create or replace function public.recommended_candidates(_job uuid, limit_n int default 20)
returns jsonb
language sql
stable
security definer
set search_path = public, app, pg_temp
as $$
  with j as (select * from public.jobs where id = _job)
  select coalesce(jsonb_agg(row_to_json(t) order by t.score desc), '[]'::jsonb)
  from (
    select pp.user_id, pp.headline, pp.location_label, pp.skills, pp.languages,
           pp.years_experience, app.match_score(_job, pp.user_id) as score
    from public.professional_profiles pp, j
    where (app.is_platform_admin() or app.is_org_member(j.org_id))
      and pp.deleted_at is null
      and pp.open_to_work
      and pp.verification_status = 'verified'
      and pp.visibility in ('organizations','public')
    order by score desc
    limit least(greatest(limit_n,1),100)
  ) t;
$$;

grant execute on function public.recommended_candidates(uuid, int) to authenticated;
