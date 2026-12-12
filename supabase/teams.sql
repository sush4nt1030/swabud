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

