-- SWABUD student demand map (demand.html) and notice-board poster scans (poster.html).
-- Run in Supabase: SQL Editor > New query > paste this file > Run. Safe to run again.
-- Needs schema.sql and admin.sql first (public.is_admin()).
--
-- Privacy:
--   * Anyone can add a request (no account needed) and anyone can log a poster scan.
--   * Nobody but SWABUD admins can read the rows themselves. The public map only gets totals through the
--     two summary functions below: counts by province and category, never a name, email or free text.

-- ---------------------------------------------------------------- what students ask for
create table if not exists public.demand_requests (
  id          bigint generated always as identity primary key,
  user_id     uuid references auth.users (id) on delete set null,
  province    text not null check (province in ('koshi', 'madhesh', 'bagmati', 'gandaki', 'lumbini', 'karnali', 'sudurpashchim')),
  category    text not null check (category in ('hackathons', 'ctf', 'internships', 'jobs', 'scholarships', 'events', 'courses', 'volunteering', 'programs')),
  level       text not null default '' check (level in ('', 'school', 'plus2', 'bachelor', 'graduate')),
  paid_only   boolean not null default false,
  online_ok   boolean not null default true,
  wants       text not null default '' check (char_length(wants) <= 160),
  email       text not null default '' check (email = '' or (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and char_length(email) <= 200)),
  created_at  timestamptz not null default now()
);
create index if not exists demand_requests_created_idx on public.demand_requests (created_at desc);

alter table public.demand_requests enable row level security;
drop policy if exists "demand insert anyone" on public.demand_requests;
drop policy if exists "demand admin read"    on public.demand_requests;
drop policy if exists "demand admin delete"  on public.demand_requests;
create policy "demand insert anyone" on public.demand_requests for insert to anon, authenticated
  with check (user_id is null or user_id = (select auth.uid()));
create policy "demand admin read"    on public.demand_requests for select to authenticated using ((select public.is_admin()));
create policy "demand admin delete"  on public.demand_requests for delete to authenticated using ((select public.is_admin()));

-- Public totals for the map: requests in the last 180 days, by province and category.
create or replace function public.demand_summary()
returns table (province text, category text, paid_only boolean, n bigint)
language sql stable security definer set search_path = ''
as $$
  select d.province, d.category, d.paid_only, count(*)::bigint
  from public.demand_requests d
  where d.created_at > now() - interval '180 days'
  group by d.province, d.category, d.paid_only;
$$;
revoke all on function public.demand_summary() from public;
grant execute on function public.demand_summary() to anon, authenticated;

-- ---------------------------------------------------------------- notice-board poster scans
create table if not exists public.poster_scans (
  id          bigint generated always as identity primary key,
  src         text not null check (src ~ '^[a-z0-9-]{2,60}$'),
  path        text not null default '' check (char_length(path) <= 160),
  created_at  timestamptz not null default now()
);
create index if not exists poster_scans_src_idx on public.poster_scans (src, created_at desc);

alter table public.poster_scans enable row level security;
drop policy if exists "scans insert anyone" on public.poster_scans;
drop policy if exists "scans admin read"    on public.poster_scans;
create policy "scans insert anyone" on public.poster_scans for insert to anon, authenticated with check (true);
create policy "scans admin read"    on public.poster_scans for select to authenticated using ((select public.is_admin()));

-- Public leaderboard: which campuses' posters were scanned most in the last 30 days.
create or replace function public.poster_leaderboard()
returns table (src text, n bigint)
language sql stable security definer set search_path = ''
as $$
  select s.src, count(*)::bigint from public.poster_scans s
  where s.created_at > now() - interval '30 days'
  group by s.src order by count(*) desc limit 20;
$$;
revoke all on function public.poster_leaderboard() from public;
grant execute on function public.poster_leaderboard() to anon, authenticated;

-- Handy queries for the SWABUD team:
--   Latest requests with their notes:  select created_at, province, category, level, paid_only, wants, email from public.demand_requests order by created_at desc limit 100;
--   Students to email when a match is published (example):
--     select email from public.demand_requests where email <> '' and province = 'lumbini' and category = 'internships';

-- SWABUD student demand map (demand.html) and notice-board poster scans (poster.html).
-- Run in Supabase: SQL Editor > New query > paste this file > Run. Safe to run again.
-- Needs schema.sql and admin.sql first (public.is_admin()).
--
-- Privacy:
--   * Anyone can add a request (no account needed) and anyone can log a poster scan.
--   * Nobody but SWABUD admins can read the rows themselves. The public map only gets totals through the
--     two summary functions below: counts by province and category, never a name, email or free text.

-- ---------------------------------------------------------------- what students ask for
create table if not exists public.demand_requests (
  id          bigint generated always as identity primary key,
  user_id     uuid references auth.users (id) on delete set null,
  province    text not null check (province in ('koshi', 'madhesh', 'bagmati', 'gandaki', 'lumbini', 'karnali', 'sudurpashchim')),
  category    text not null check (category in ('hackathons', 'ctf', 'internships', 'jobs', 'scholarships', 'events', 'courses', 'volunteering', 'programs')),
  level       text not null default '' check (level in ('', 'school', 'plus2', 'bachelor', 'graduate')),
  paid_only   boolean not null default false,
  online_ok   boolean not null default true,
  wants       text not null default '' check (char_length(wants) <= 160),
  email       text not null default '' check (email = '' or (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and char_length(email) <= 200)),
  created_at  timestamptz not null default now()
);
create index if not exists demand_requests_created_idx on public.demand_requests (created_at desc);

alter table public.demand_requests enable row level security;
drop policy if exists "demand insert anyone" on public.demand_requests;
drop policy if exists "demand admin read"    on public.demand_requests;
drop policy if exists "demand admin delete"  on public.demand_requests;
create policy "demand insert anyone" on public.demand_requests for insert to anon, authenticated
  with check (user_id is null or user_id = (select auth.uid()));
create policy "demand admin read"    on public.demand_requests for select to authenticated using ((select public.is_admin()));
create policy "demand admin delete"  on public.demand_requests for delete to authenticated using ((select public.is_admin()));

-- Public totals for the map: requests in the last 180 days, by province and category.
create or replace function public.demand_summary()
returns table (province text, category text, paid_only boolean, n bigint)
language sql stable security definer set search_path = ''
as $$
  select d.province, d.category, d.paid_only, count(*)::bigint
  from public.demand_requests d
  where d.created_at > now() - interval '180 days'
  group by d.province, d.category, d.paid_only;
$$;
revoke all on function public.demand_summary() from public;
grant execute on function public.demand_summary() to anon, authenticated;

-- ---------------------------------------------------------------- notice-board poster scans
create table if not exists public.poster_scans (
  id          bigint generated always as identity primary key,
  src         text not null check (src ~ '^[a-z0-9-]{2,60}$'),
  path        text not null default '' check (char_length(path) <= 160),
  created_at  timestamptz not null default now()
);
create index if not exists poster_scans_src_idx on public.poster_scans (src, created_at desc);

alter table public.poster_scans enable row level security;
drop policy if exists "scans insert anyone" on public.poster_scans;
drop policy if exists "scans admin read"    on public.poster_scans;
create policy "scans insert anyone" on public.poster_scans for insert to anon, authenticated with check (true);
create policy "scans admin read"    on public.poster_scans for select to authenticated using ((select public.is_admin()));

-- Public leaderboard: which campuses' posters were scanned most in the last 30 days.
create or replace function public.poster_leaderboard()
returns table (src text, n bigint)
language sql stable security definer set search_path = ''
as $$
  select s.src, count(*)::bigint from public.poster_scans s
  where s.created_at > now() - interval '30 days'
  group by s.src order by count(*) desc limit 20;
$$;
revoke all on function public.poster_leaderboard() from public;
grant execute on function public.poster_leaderboard() to anon, authenticated;

-- Handy queries for the SWABUD team:
--   Latest requests with their notes:  select created_at, province, category, level, paid_only, wants, email from public.demand_requests order by created_at desc limit 100;
--   Students to email when a match is published (example):
--     select email from public.demand_requests where email <> '' and province = 'lumbini' and category = 'internships';
