-- SWABUD admin insights: page visits, and the "Members & activity" section of the admin panel.
-- Run in Supabase: SQL Editor > New query > paste this file > Run. Safe to run again.
-- Needs schema.sql, admin.sql and run-all-new.sql (team finder, demand map, Passport) first.
--
-- What it adds:
--   * public.page_views: one row per page opened on swabud.tech (page path, the site the visitor came from,
--     phone/tablet/desktop, a random browser id, and the account id when the visitor is logged in).
--     No IP address, no exact location, no third-party analytics. Browsers that send "Do Not Track" are skipped.
--   * admin_overview(), admin_members(), admin_member(), admin_activity(), admin_popular(): read-only reports.
--     Every one of them checks public.is_admin() first, so only emails in public.admins get any data.
--   * page views older than 13 months can be removed with: select public.admin_prune_page_views();

-- ---------------------------------------------------------------- page visits
create table if not exists public.page_views (
  id          bigint generated always as identity primary key,
  visitor     text not null check (visitor ~ '^[a-z0-9]{8,32}$'),
  user_id     uuid references auth.users (id) on delete set null,
  path        text not null check (char_length(path) between 1 and 200),
  ref_host    text not null default '' check (char_length(ref_host) <= 100),
  device      text not null default 'desktop' check (device in ('mobile', 'tablet', 'desktop')),
  created_at  timestamptz not null default now()
);
create index if not exists page_views_created_idx on public.page_views (created_at desc);
create index if not exists page_views_user_idx on public.page_views (user_id, created_at desc) where user_id is not null;

alter table public.page_views enable row level security;
drop policy if exists "views insert anyone" on public.page_views;
drop policy if exists "views admin read"    on public.page_views;
-- anyone can add a visit; a logged-in visitor can only tag it with their own account
create policy "views insert anyone" on public.page_views for insert to anon, authenticated
  with check (user_id is null or user_id = (select auth.uid()));
create policy "views admin read" on public.page_views for select to authenticated using ((select public.is_admin()));

-- ---------------------------------------------------------------- guard used by every report
create or replace function public.admin_guard()
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.is_admin() then
    raise exception 'Only SWABUD admins can see this.' using errcode = '42501';
  end if;
end;
$$;

-- ---------------------------------------------------------------- 1. headline numbers and 30-day trends
create or replace function public.admin_overview()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare out jsonb;
begin
  perform public.admin_guard();
  select jsonb_build_object(
    'members',          (select count(*) from auth.users),
    'members_new_7d',   (select count(*) from auth.users where created_at > now() - interval '7 days'),
    'members_new_30d',  (select count(*) from auth.users where created_at > now() - interval '30 days'),
    'active_7d',        (select count(*) from auth.users where last_sign_in_at > now() - interval '7 days'),
    'active_30d',       (select count(*) from auth.users where last_sign_in_at > now() - interval '30 days'),
    'weekly_email',     (select count(*) from public.profiles where alerts),
    'saved',            (select count(*) from public.saved),
    'applied',          (select count(*) from public.saved where status in ('applied', 'accepted', 'rejected')),
    'accepted',         (select count(*) from public.saved where status = 'accepted'),
    'submissions_pending', (select count(*) from public.submissions where status = 'pending'),
    'passports',        (select count(*) from public.passports),
    'passports_public', (select count(*) from public.passports where is_public),
    'entries',          (select count(*) from public.passport_entries),
    'proofs_pending',   (select count(*) from public.passport_entries where status = 'pending'),
    'verified',         (select count(*) from public.passport_entries where status = 'verified'),
    'team_posts',       (select count(*) from public.team_posts),
    'demand_30d',       (select count(*) from public.demand_requests where created_at > now() - interval '30 days'),
    'scans_30d',        (select count(*) from public.poster_scans where created_at > now() - interval '30 days'),
    'views_7d',         (select count(*) from public.page_views where created_at > now() - interval '7 days'),
    'visitors_7d',      (select count(distinct visitor) from public.page_views where created_at > now() - interval '7 days'),
    'views_30d',        (select count(*) from public.page_views where created_at > now() - interval '30 days'),
    'visitors_30d',     (select count(distinct visitor) from public.page_views where created_at > now() - interval '30 days'),
    'days', (
      select jsonb_agg(jsonb_build_object('d', d::date, 'signups', s, 'views', v, 'visitors', u) order by d)
      from (
        select g.d,
          (select count(*) from auth.users x where (x.created_at at time zone 'Asia/Kathmandu')::date = g.d::date) as s,
          (select count(*) from public.page_views p where (p.created_at at time zone 'Asia/Kathmandu')::date = g.d::date) as v,
          (select count(distinct visitor) from public.page_views p where (p.created_at at time zone 'Asia/Kathmandu')::date = g.d::date) as u
        from generate_series((now() at time zone 'Asia/Kathmandu')::date - 29, (now() at time zone 'Asia/Kathmandu')::date, interval '1 day') as g(d)
      ) t)
  ) into out;
  return out;
end;
$$;

-- ---------------------------------------------------------------- 2. members list (search by name, email, college or city)
create or replace function public.admin_members(p_search text default '', p_limit int default 50, p_offset int default 0, p_sort text default 'recent')
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare q text := '%' || lower(coalesce(left(p_search, 80), '')) || '%'; out jsonb;
begin
  perform public.admin_guard();
  with m as (
    select u.id, u.email, u.created_at, u.last_sign_in_at,
      coalesce(u.raw_app_meta_data ->> 'provider', 'email') as provider,
      coalesce(nullif(p.full_name, ''), u.raw_user_meta_data ->> 'full_name', '') as name,
      coalesce(p.college, '') as college, coalesce(p.city, '') as city, coalesce(p.programme, '') as programme,
      coalesce(p.interests, '{}') as interests, coalesce(p.alerts, false) as alerts,
      (select count(*) from public.saved s where s.user_id = u.id) as saved,
      (select count(*) from public.saved s where s.user_id = u.id and s.status in ('applied', 'accepted', 'rejected')) as applied,
      (select count(*) from public.saved s where s.user_id = u.id and s.status = 'accepted') as accepted,
      (select count(*) from public.submissions s where s.user_id = u.id) as submissions,
      (select pp.handle from public.passports pp where pp.user_id = u.id) as handle,
      (select pp.is_public from public.passports pp where pp.user_id = u.id) as is_public,
      (select count(*) from public.passport_entries e where e.user_id = u.id) as entries,
      (select count(*) from public.team_posts t where t.user_id = u.id) as team_posts,
      (select count(*) from public.page_views v where v.user_id = u.id and v.created_at > now() - interval '30 days') as views_30d,
      (select max(v.created_at) from public.page_views v where v.user_id = u.id) as last_seen
    from auth.users u left join public.profiles p on p.id = u.id
  ), f as (
    select * from m
    where q = '%%' or lower(coalesce(m.email, '')) like q or lower(m.name) like q or lower(m.college) like q or lower(m.city) like q or lower(coalesce(m.handle, '')) like q
  )
  select jsonb_build_object(
    'total', (select count(*) from f),
    'rows', coalesce((select jsonb_agg(to_jsonb(x)) from (
      select * from f
      order by case when p_sort = 'active' then greatest(f.last_sign_in_at, f.last_seen) end desc nulls last,
               case when p_sort = 'engaged' then f.saved + f.applied * 3 + f.entries * 3 + f.team_posts * 2 end desc nulls last,
               case when p_sort = 'name' then lower(f.name) end asc,
               f.created_at desc
      limit least(greatest(coalesce(p_limit, 50), 1), 500) offset greatest(coalesce(p_offset, 0), 0)) x), '[]'::jsonb)
  ) into out;
  return out;
end;
$$;

-- ---------------------------------------------------------------- 3. one member, everything in one place
create or replace function public.admin_member(p_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare out jsonb;
begin
  perform public.admin_guard();
  select jsonb_build_object(
    'account', (select jsonb_build_object('id', u.id, 'email', u.email, 'created_at', u.created_at, 'last_sign_in_at', u.last_sign_in_at,
                  'confirmed', u.email_confirmed_at is not null, 'provider', coalesce(u.raw_app_meta_data ->> 'provider', 'email'))
                from auth.users u where u.id = p_id),
    'profile', (select to_jsonb(p) - 'learn_progress' || jsonb_build_object('learn_steps', (select count(*) from jsonb_each(p.learn_progress))) from public.profiles p where p.id = p_id),
    'saved', coalesce((select jsonb_agg(jsonb_build_object('slug', s.slug, 'status', s.status, 'note', s.note, 'created_at', s.created_at, 'updated_at', s.updated_at) order by s.updated_at desc) from public.saved s where s.user_id = p_id), '[]'::jsonb),
    'submissions', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'title', s.title, 'status', s.status, 'created_at', s.created_at) order by s.created_at desc) from public.submissions s where s.user_id = p_id), '[]'::jsonb),
    'passport', (select to_jsonb(pp) from public.passports pp where pp.user_id = p_id),
    'entries', coalesce((select jsonb_agg(to_jsonb(e) - 'user_id' order by e.happened_on desc) from public.passport_entries e where e.user_id = p_id), '[]'::jsonb),
    'team_posts', coalesce((select jsonb_agg(to_jsonb(t) - 'user_id' order by t.created_at desc) from public.team_posts t where t.user_id = p_id), '[]'::jsonb),
    'demand', coalesce((select jsonb_agg(jsonb_build_object('province', d.province, 'category', d.category, 'wants', d.wants, 'created_at', d.created_at) order by d.created_at desc) from public.demand_requests d where d.user_id = p_id), '[]'::jsonb),
    'pages', coalesce((select jsonb_agg(jsonb_build_object('path', v.path, 'n', v.n, 'last', v.last) order by v.n desc) from (
       select path, count(*) as n, max(created_at) as last from public.page_views where user_id = p_id and created_at > now() - interval '90 days' group by path order by count(*) desc limit 15) v), '[]'::jsonb),
    'recent_views', coalesce((select jsonb_agg(jsonb_build_object('path', v.path, 'device', v.device, 'at', v.created_at) order by v.created_at desc) from (
       select path, device, created_at from public.page_views where user_id = p_id order by created_at desc limit 25) v), '[]'::jsonb)
  ) into out;
  return out;
end;
$$;

-- ---------------------------------------------------------------- 4. what's happening: newest first, across every feature
create or replace function public.admin_activity(p_limit int default 80)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare out jsonb;
begin
  perform public.admin_guard();
  with who as (
    select u.id, coalesce(nullif(p.full_name, ''), u.raw_user_meta_data ->> 'full_name', split_part(u.email, '@', 1)) as name
    from auth.users u left join public.profiles p on p.id = u.id
  ), ev as (
    select u.created_at as at, 'signup' as kind, u.id as user_id, coalesce(u.raw_app_meta_data ->> 'provider', 'email') as detail, '' as slug from auth.users u
    union all select s.created_at, 'saved', s.user_id, '', s.slug from public.saved s
    union all select s.updated_at, 'stage', s.user_id, s.status, s.slug from public.saved s where s.status <> 'saved' and s.updated_at > s.created_at + interval '1 minute'
    union all select s.created_at, 'submission', s.user_id, s.title, '' from public.submissions s
    union all select pp.created_at, 'passport', pp.user_id, pp.handle, '' from public.passports pp
    union all select e.created_at, case when e.proof_url is not null then 'proof' else 'entry' end, e.user_id, e.title, coalesce(e.slug, '') from public.passport_entries e
    union all select e.reviewed_at, 'reviewed', e.user_id, e.status || ': ' || e.title, coalesce(e.slug, '') from public.passport_entries e where e.reviewed_at is not null
    union all select t.created_at, 'team_post', t.user_id, t.kind, t.slug from public.team_posts t
    union all select d.created_at, 'demand', d.user_id, d.province || ' · ' || d.category || case when d.wants <> '' then ' · ' || d.wants else '' end, '' from public.demand_requests d
    union all select max(ps.created_at), 'scans', null, ps.src || ' (' || count(*) || ' today)', '' from public.poster_scans ps
      where ps.created_at > date_trunc('day', now()) group by ps.src
  )
  select coalesce(jsonb_agg(jsonb_build_object('at', x.at, 'kind', x.kind, 'user_id', x.user_id, 'name', x.name, 'detail', x.detail, 'slug', x.slug) order by x.at desc), '[]'::jsonb)
  into out
  from (select ev.*, who.name from ev left join who on who.id = ev.user_id where ev.at is not null order by ev.at desc limit least(greatest(coalesce(p_limit, 80), 1), 300)) x;
  return out;
end;
$$;

-- ---------------------------------------------------------------- 5. what's popular
create or replace function public.admin_popular()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare out jsonb;
begin
  perform public.admin_guard();
  select jsonb_build_object(
    'saved',     coalesce((select jsonb_agg(x) from (select slug, count(*) as n, count(*) filter (where status in ('applied', 'accepted')) as applied from public.saved group by slug order by count(*) desc limit 15) x), '[]'::jsonb),
    'pages',     coalesce((select jsonb_agg(x) from (select path, count(*) as n, count(distinct visitor) as visitors from public.page_views where created_at > now() - interval '30 days' group by path order by count(*) desc limit 20) x), '[]'::jsonb),
    'referrers', coalesce((select jsonb_agg(x) from (select case when ref_host = '' then '(direct or app)' else ref_host end as host, count(*) as n from public.page_views where created_at > now() - interval '30 days' group by 1 order by count(*) desc limit 12) x), '[]'::jsonb),
    'devices',   coalesce((select jsonb_agg(x) from (select device, count(*) as n from public.page_views where created_at > now() - interval '30 days' group by device order by count(*) desc) x), '[]'::jsonb),
    'colleges',  coalesce((select jsonb_agg(x) from (select college, count(*) as n from public.profiles where coalesce(college, '') <> '' group by college order by count(*) desc limit 12) x), '[]'::jsonb),
    'cities',    coalesce((select jsonb_agg(x) from (select initcap(trim(city)) as city, count(*) as n from public.profiles where coalesce(city, '') <> '' group by 1 order by count(*) desc limit 12) x), '[]'::jsonb),
    'interests', coalesce((select jsonb_agg(x) from (select i as interest, count(*) as n from public.profiles, unnest(interests) as i group by i order by count(*) desc) x), '[]'::jsonb),
    'demand',    coalesce((select jsonb_agg(x) from (select province, category, count(*) as n from public.demand_requests where created_at > now() - interval '180 days' group by province, category order by count(*) desc limit 12) x), '[]'::jsonb),
    'posters',   coalesce((select jsonb_agg(x) from (select src, count(*) as n from public.poster_scans where created_at > now() - interval '30 days' group by src order by count(*) desc limit 12) x), '[]'::jsonb)
  ) into out;
  return out;
end;
$$;

-- ---------------------------------------------------------------- 6. housekeeping: remove page visits older than 13 months
create or replace function public.admin_prune_page_views()
returns bigint language plpgsql volatile security definer set search_path = '' as $$
declare n bigint;
begin
  perform public.admin_guard();
  delete from public.page_views where created_at < now() - interval '13 months';
  get diagnostics n = row_count;
  return n;
end;
$$;

-- only signed-in accounts can even call these, and each one refuses anyone who isn't an admin
do $$ declare f text; begin
  foreach f in array array['admin_guard()', 'admin_overview()', 'admin_members(text, integer, integer, text)', 'admin_member(uuid)', 'admin_activity(integer)', 'admin_popular()', 'admin_prune_page_views()'] loop
    execute 'revoke all on function public.' || f || ' from public, anon';
    execute 'grant execute on function public.' || f || ' to authenticated';
  end loop;
end $$;

notify pgrst, 'reload schema';
select 'insights ready' as result;
