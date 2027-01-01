-- SWABUD: everything new in one go (team finder, Nepal map demand + poster scans, Passport).
-- Paste this whole file into Supabase > SQL Editor > New query, click once in the editor (nothing highlighted), then Run.
-- Safe to run more than once. Needs schema.sql and admin.sql, which are already live.

-- ================================================================ teams.sql
-- SWABUD team finder: students looking for a hackathon or CTF team, or for teammates.
-- Run in Supabase: SQL Editor > New query > paste this file > Run. Safe to run again.
-- Needs schema.sql first, and admin.sql for the moderation rule (public.is_admin()).
--
-- Who sees what:
--   * Only signed-in students can read posts (so contact details are never public to search engines or bots).
--   * Students can add one post per listing and delete their own post.
--   * SWABUD admins can delete any post (moderation).
-- Until this file is run, the "Find a team" box simply doesn't show on the site.

create table if not exists public.team_posts (
  id          bigint generated always as identity primary key,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  slug        text not null check (char_length(slug) between 1 and 120),
  kind        text not null check (kind in ('need_team', 'need_members')),
  name        text not null check (char_length(name) between 1 and 60),
  skills      text not null check (char_length(skills) between 2 and 160),
  city        text not null default '' check (char_length(city) <= 60),
  note        text not null default '' check (char_length(note) <= 400),
  contact     text not null check (char_length(contact) between 3 and 120),
  created_at  timestamptz not null default now(),
  unique (user_id, slug)
);
create index if not exists team_posts_slug_idx on public.team_posts (slug, created_at desc);

alter table public.team_posts enable row level security;

drop policy if exists "team posts read signed in" on public.team_posts;
drop policy if exists "team posts insert own"     on public.team_posts;
drop policy if exists "team posts delete own"     on public.team_posts;
create policy "team posts read signed in" on public.team_posts for select to authenticated using (true);
create policy "team posts insert own"     on public.team_posts for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "team posts delete own"     on public.team_posts for delete to authenticated
  using ((select auth.uid()) = user_id or (select public.is_admin()));

-- Handy query: which listings have the most team posts
--   select slug, count(*) from public.team_posts group by slug order by count(*) desc;

-- SWABUD team finder: students looking for a hackathon or CTF team, or for teammates.
-- Run in Supabase: SQL Editor > New query > paste this file > Run. Safe to run again.
-- Needs schema.sql first, and admin.sql for the moderation rule (public.is_admin()).
--
-- Who sees what:
--   * Only signed-in students can read posts (so contact details are never public to search engines or bots).
--   * Students can add one post per listing and delete their own post.
--   * SWABUD admins can delete any post (moderation).
-- Until this file is run, the "Find a team" box simply doesn't show on the site.

create table if not exists public.team_posts (
  id          bigint generated always as identity primary key,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  slug        text not null check (char_length(slug) between 1 and 120),
  kind        text not null check (kind in ('need_team', 'need_members')),
  name        text not null check (char_length(name) between 1 and 60),
  skills      text not null check (char_length(skills) between 2 and 160),
  city        text not null default '' check (char_length(city) <= 60),
  note        text not null default '' check (char_length(note) <= 400),
  contact     text not null check (char_length(contact) between 3 and 120),
  created_at  timestamptz not null default now(),
  unique (user_id, slug)
);
create index if not exists team_posts_slug_idx on public.team_posts (slug, created_at desc);

alter table public.team_posts enable row level security;

drop policy if exists "team posts read signed in" on public.team_posts;
drop policy if exists "team posts insert own"     on public.team_posts;
drop policy if exists "team posts delete own"     on public.team_posts;
create policy "team posts read signed in" on public.team_posts for select to authenticated using (true);
create policy "team posts insert own"     on public.team_posts for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "team posts delete own"     on public.team_posts for delete to authenticated
  using ((select auth.uid()) = user_id or (select public.is_admin()));

-- Handy query: which listings have the most team posts
--   select slug, count(*) from public.team_posts group by slug order by count(*) desc;


-- ================================================================ demand.sql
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

-- ================================================================ passport.sql
-- SWABUD Passport: a public page where a student shows what they've done (hackathons, CTFs, scholarships,
-- courses, volunteering...), with badges and "Verified by SWABUD" ticks for entries whose proof the team checked.
-- Run in Supabase: SQL Editor > New query > paste this file > Run. Safe to run again.
-- Needs schema.sql first, and admin.sql for public.is_admin().
--
-- Who sees what:
--   * A student creates one passport (a handle like "aarav-k") and adds entries. Everything starts private.
--   * Only when the student turns "Public" on can anyone see it, and only through passport_public(handle),
--     which returns the passport's chosen fields and its entries: never the email or the account id.
--   * Entries can't be edited once added (delete and add again), so a verified tick can never be moved to
--     different details. New entries are "self" (no proof) or "pending" (a proof link was given).
--   * Only SWABUD admins can mark an entry "verified" or "rejected", and only admins see the proof links of other students.
-- Until this file is run, the Passport tab says the feature is launching soon.

-- ---------------------------------------------------------------- tables
create table if not exists public.passports (
  user_id     uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  handle      text not null unique check (handle ~ '^[a-z0-9][a-z0-9-]{1,28}[a-z0-9]$' and handle !~ '--'),
  name        text not null check (char_length(name) between 2 and 60),
  headline    text not null default '' check (char_length(headline) <= 120),
  college     text not null default '' check (char_length(college) <= 120),
  city        text not null default '' check (char_length(city) <= 60),
  province    text not null default '' check (province in ('', 'koshi', 'madhesh', 'bagmati', 'gandaki', 'lumbini', 'karnali', 'sudurpashchim')),
  bio         text not null default '' check (char_length(bio) <= 400),
  links       text[] not null default '{}' check (cardinality(links) <= 4),
  is_public   boolean not null default false,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.passport_entries (
  id           bigint generated always as identity primary key,
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  slug         text check (slug is null or char_length(slug) between 1 and 120),
  title        text not null check (char_length(title) between 2 and 140),
  category     text not null check (category in ('hackathons', 'ctf', 'internships', 'jobs', 'scholarships', 'events', 'courses', 'volunteering', 'programs', 'other')),
  organizer    text not null default '' check (char_length(organizer) <= 120),
  result       text not null check (result in ('participated', 'finalist', 'winner', 'selected', 'completed', 'volunteered', 'organized')),
  happened_on  date not null check (happened_on between date '2000-01-01' and date '2100-01-01'),
  proof_url    text check (proof_url is null or (proof_url ~* '^https://' and char_length(proof_url) <= 500)),
  note         text not null default '' check (char_length(note) <= 300),
  status       text not null default 'self' check (status in ('self', 'pending', 'verified', 'rejected')),
  review_note  text check (review_note is null or char_length(review_note) <= 300),
  reviewed_at  timestamptz,
  created_at   timestamptz not null default now()
);
create index if not exists passport_entries_user_idx on public.passport_entries (user_id, happened_on desc);
create index if not exists passport_entries_pending_idx on public.passport_entries (created_at) where status = 'pending';

-- ---------------------------------------------------------------- handles that can't be taken
create or replace function public.passport_handle_ok(h text)
returns boolean language sql immutable as $$
  select h not in ('admin', 'swabud', 'support', 'help', 'team', 'official', 'verified', 'staff', 'moderator', 'root', 'api', 'login', 'signup', 'passport', 'profile', 'about', 'contact', 'null', 'undefined')
$$;
alter table public.passports drop constraint if exists passports_handle_reserved;
alter table public.passports add constraint passports_handle_reserved check (public.passport_handle_ok(handle));

-- ---------------------------------------------------------------- entry status is set by the server, not the browser
-- Students: new entries become 'pending' with a proof link, 'self' without. Admins can set anything.
create or replace function public.passport_entry_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then
    if tg_op = 'INSERT' and (select count(*) from public.passport_entries x where x.user_id = new.user_id) >= 100 then
      raise exception 'A passport can hold up to 100 entries.';
    end if;
    if new.happened_on > current_date + 31 then
      raise exception 'The date can''t be more than a month in the future.';
    end if;
    new.status := case when coalesce(new.proof_url, '') <> '' then 'pending' else 'self' end;
    new.review_note := null;
    new.reviewed_at := null;
  elsif tg_op = 'UPDATE' and new.status is distinct from old.status then
    new.reviewed_at := now();
  end if;
  return new;
end;
$$;
drop trigger if exists passport_entry_guard on public.passport_entries;
create trigger passport_entry_guard before insert or update on public.passport_entries
  for each row execute procedure public.passport_entry_guard();

-- ---------------------------------------------------------------- row level security
alter table public.passports        enable row level security;
alter table public.passport_entries enable row level security;

drop policy if exists "passports read own or admin" on public.passports;
drop policy if exists "passports insert own"        on public.passports;
drop policy if exists "passports update own"        on public.passports;
drop policy if exists "passports delete own"        on public.passports;
create policy "passports read own or admin" on public.passports for select to authenticated
  using ((select auth.uid()) = user_id or (select public.is_admin()));
create policy "passports insert own" on public.passports for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "passports update own" on public.passports for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "passports delete own" on public.passports for delete to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "entries read own or admin" on public.passport_entries;
drop policy if exists "entries insert own"        on public.passport_entries;
drop policy if exists "entries update admin"      on public.passport_entries;
drop policy if exists "entries delete own"        on public.passport_entries;
create policy "entries read own or admin" on public.passport_entries for select to authenticated
  using ((select auth.uid()) = user_id or (select public.is_admin()));
create policy "entries insert own" on public.passport_entries for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "entries update admin" on public.passport_entries for update to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));
create policy "entries delete own" on public.passport_entries for delete to authenticated
  using ((select auth.uid()) = user_id or (select public.is_admin()));

-- ---------------------------------------------------------------- the public page
-- Anyone (signed in or not) can read a PUBLIC passport by its handle. Returns null when it doesn't exist or is private.
-- Proof links and review notes are left out; rejected entries are hidden.
create or replace function public.passport_public(p_handle text)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'handle', p.handle, 'name', p.name, 'headline', p.headline, 'college', p.college, 'city', p.city,
    'province', p.province, 'bio', p.bio, 'links', to_jsonb(p.links), 'since', p.created_at,
    'entries', coalesce((
      select jsonb_agg(jsonb_build_object(
        'slug', e.slug, 'title', e.title, 'category', e.category, 'organizer', e.organizer, 'result', e.result,
        'happened_on', e.happened_on, 'note', e.note, 'verified', e.status = 'verified', 'reviewed_at', e.reviewed_at
      ) order by e.happened_on desc, e.id desc)
      from public.passport_entries e where e.user_id = p.user_id and e.status <> 'rejected'), '[]'::jsonb)
  )
  from public.passports p
  where p.handle = lower(left(coalesce(p_handle, ''), 30)) and p.is_public;
$$;
revoke all on function public.passport_public(text) from public;
grant execute on function public.passport_public(text) to anon, authenticated;

-- ---------------------------------------------------------------- handy queries for the SWABUD team
-- Proofs waiting for review (the admin panel's "Passport proofs" tab shows the same):
--   select e.id, p.handle, e.title, e.result, e.happened_on, e.proof_url from public.passport_entries e
--   join public.passports p using (user_id) where e.status = 'pending' order by e.created_at;
--
-- How many public passports, and how many verified entries:
--   select count(*) filter (where is_public) as public, count(*) as total from public.passports;
--   select count(*) from public.passport_entries where status = 'verified';

-- refresh the website's view of the database, then show the result (should say 5)
notify pgrst, 'reload schema';
select count(*) as swabud_new_tables from pg_tables where schemaname = 'public' and tablename in ('passports', 'passport_entries', 'team_posts', 'demand_requests', 'poster_scans');
