-- 0023 — Public (anon-safe) views exposing only whitelisted columns, plus server-side
-- search RPCs with pagination and result counts. The frontend never loads full datasets.

-- Public views run with the definer's rights (they bypass RLS) but hard-code the public
-- filter and expose ONLY whitelisted, non-sensitive columns. Anon is granted the views,
-- never the base tables.

create or replace view public.professionals_public as
  select
    pp.user_id,
    pp.headline,
    pp.location_label,
    pp.skills,
    pp.qualifications,
    pp.specializations,
    pp.languages,
    pp.preferred_age_groups,
    pp.years_experience,
    pp.verification_status,
    pp.hourly_rate_min,
    pp.hourly_rate_max
  from public.professional_profiles pp
  where pp.visibility = 'public'
    and pp.deleted_at is null
    and pp.verification_status = 'verified';

create or replace view public.organizations_public as
  select
    o.id,
    coalesce(o.trading_name, o.legal_name) as name,
    o.org_type,
    o.description,
    o.logo_url,
    o.verification_status
  from public.organizations o
  where o.deleted_at is null
    and o.verification_status = 'verified';

create or replace view public.jobs_public as
  select
    j.id,
    j.org_id,
    coalesce(o.trading_name, o.legal_name) as org_name,
    j.title,
    j.job_type,
    j.role_type,
    j.description,
    j.latitude,
    j.longitude,
    j.pay_rate_min,
    j.pay_rate_max,
    j.workers_needed,
    j.application_deadline,
    j.published_at
  from public.jobs j
  join public.organizations o on o.id = j.org_id
  where j.status = 'published'
    and j.visibility = 'public'
    and j.deleted_at is null;

grant select on public.professionals_public, public.organizations_public, public.jobs_public
  to anon, authenticated;

-- ---------------------------------------------------------------------------
-- search_jobs: server-side filtered, paginated, with total count. SECURITY INVOKER so
-- RLS on jobs (published-only for non-members) still applies.
-- ---------------------------------------------------------------------------
create or replace function public.search_jobs(
  filters jsonb default '{}'::jsonb,
  page int default 1,
  page_size int default 20
) returns jsonb
language sql
stable
security invoker
set search_path = public, app, pg_temp
as $$
  with p as (
    select
      nullif(filters->>'job_type','')::job_type as f_type,
      (filters->>'pay_min')::numeric            as f_pay_min,
      nullif(filters->>'q','')                  as f_q,
      (filters->>'lat')::double precision       as f_lat,
      (filters->>'lng')::double precision       as f_lng,
      (filters->>'radius_km')::double precision as f_radius,
      greatest(coalesce(page,1),1)                     as pg,
      least(greatest(coalesce(page_size,20),1),100)    as ps
  ),
  filtered as (
    select j.id, j.org_id, j.title, j.job_type, j.role_type, j.pay_rate_min,
           j.pay_rate_max, j.workers_needed, j.application_deadline, j.published_at,
           count(*) over() as total
    from public.jobs j, p
    where j.status = 'published' and j.deleted_at is null
      and (p.f_type is null or j.job_type = p.f_type)
      and (p.f_pay_min is null or coalesce(j.pay_rate_max, j.pay_rate_min) >= p.f_pay_min)
      and (p.f_q is null or j.title ilike '%'||p.f_q||'%' or coalesce(j.description,'') ilike '%'||p.f_q||'%')
      and (p.f_lat is null or p.f_lng is null or p.f_radius is null
           or app.distance_km(p.f_lat, p.f_lng, j.latitude, j.longitude) <= p.f_radius)
    order by j.published_at desc nulls last
    offset (select (pg-1)*ps from p) limit (select ps from p)
  )
  select jsonb_build_object(
    'page', (select pg from p),
    'page_size', (select ps from p),
    'total', coalesce((select max(total) from filtered), 0),
    'results', coalesce((select jsonb_agg(to_jsonb(f) - 'total') from filtered f), '[]'::jsonb)
  );
$$;

-- ---------------------------------------------------------------------------
-- search_professionals: discovery search for organizations. SECURITY DEFINER so it can
-- surface opted-in professionals the caller has no prior relationship with, while
-- exposing ONLY public-safe columns and honoring each professional's visibility choice.
-- Callers must be an active org member (or admin); otherwise returns empty.
-- ---------------------------------------------------------------------------
create or replace function public.search_professionals(
  filters jsonb default '{}'::jsonb,
  page int default 1,
  page_size int default 20
) returns jsonb
language sql
stable
security definer
set search_path = public, app, pg_temp
as $$
  with p as (
    select
      nullif(filters->>'q','')                    as f_q,
      (filters->>'lat')::double precision         as f_lat,
      (filters->>'lng')::double precision         as f_lng,
      (filters->>'radius_km')::double precision   as f_radius,
      (filters->>'rate_max')::numeric             as f_rate_max,
      coalesce(
        (select array_agg(value::text) from jsonb_array_elements_text(
          case when jsonb_typeof(filters->'skills')='array' then filters->'skills' else '[]'::jsonb end)),
        '{}'
      )                                           as f_skills,
      coalesce(
        (select array_agg(value::text) from jsonb_array_elements_text(
          case when jsonb_typeof(filters->'languages')='array' then filters->'languages' else '[]'::jsonb end)),
        '{}'
      )                                           as f_langs,
      greatest(coalesce(page,1),1)                       as pg,
      least(greatest(coalesce(page_size,20),1),100)      as ps,
      -- caller authorization
      (app.is_platform_admin()
       or exists (select 1 from public.organization_members m
                  join public.profiles pr on pr.id = m.user_id
                  where m.user_id = auth.uid() and pr.status = 'active')) as authorized
  ),
  filtered as (
    select pp.user_id, pp.headline, pp.location_label, pp.skills, pp.qualifications,
           pp.specializations, pp.languages, pp.preferred_age_groups, pp.years_experience,
           pp.hourly_rate_min, pp.hourly_rate_max, pp.verification_status,
           count(*) over() as total
    from public.professional_profiles pp, p
    where p.authorized
      and pp.deleted_at is null
      and pp.open_to_work
      and pp.verification_status = 'verified'
      and pp.visibility in ('organizations','public')
      and (p.f_q is null or coalesce(pp.headline,'') ilike '%'||p.f_q||'%' or coalesce(pp.location_label,'') ilike '%'||p.f_q||'%')
      and (array_length(p.f_skills,1) is null or pp.skills && p.f_skills)
      and (array_length(p.f_langs,1) is null or pp.languages && p.f_langs)
      and (p.f_rate_max is null or coalesce(pp.hourly_rate_min, 0) <= p.f_rate_max)
      and (p.f_lat is null or p.f_lng is null or p.f_radius is null
           or app.distance_km(p.f_lat, p.f_lng, pp.latitude, pp.longitude) <= p.f_radius)
    order by pp.years_experience desc nulls last
    offset (select (pg-1)*ps from p) limit (select ps from p)
  )
  select jsonb_build_object(
    'page', (select pg from p),
    'page_size', (select ps from p),
    'total', coalesce((select max(total) from filtered), 0),
    'results', coalesce((select jsonb_agg(to_jsonb(f) - 'total') from filtered f), '[]'::jsonb)
  );
$$;

grant execute on function public.search_jobs(jsonb, int, int) to authenticated;
grant execute on function public.search_professionals(jsonb, int, int) to authenticated;
