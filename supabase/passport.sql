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
