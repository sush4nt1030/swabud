-- SWABUD for organizers: organizer accounts, organizer pages, events sent for review, followers, stats and plans.
-- Run in Supabase: SQL Editor > New query > paste this whole file > Run. Safe to run again.
-- Needs schema.sql, admin.sql (public.is_admin, public.opportunities), insights.sql (page_views) and demand.sql (poster_scans).
--
-- How it works
--   * Any signed-in person with a confirmed email can create an organizer account (up to 3). It starts "pending":
--     nothing is public until a SWABUD admin approves it in the admin panel (Organizers tab).
--   * When an admin approves it, the organizer gets Pro free for 60 days (once per organization). After that the
--     plan falls back to Free by itself: plan_until passes and org_effective_plan() says "free". Nothing is deleted.
--   * Plans are prepaid and switched on by an admin (admin_set_plan), which also writes a payment record.
--     There is no card payment and no automatic renewal.
--   * Organizers send events for review (org_events). Nothing they write goes on the site by itself: an admin opens it
--     in the listing editor, checks it, and publishes it. Only then is it linked to the organizer (org_listings).
--   * Students can follow approved organizers. Organizers never see who follows them or who saved a listing:
--     only totals, and colleges/cities only when 3 or more students share them.
--   * Every table has row level security. Protected fields (status, verified, plan, review notes...) are kept by
--     triggers, so the browser can't change them however the request is written.
--
-- Free:   organizer page, events reviewed in 1-2 days, views and followers, 1 team member.
-- Pro:    same-day review, full stats and CSV report, Verified organizer badge, 1 featured listing a month, 3 team members.
-- Campus: everything in Pro, 2 featured listings a month, 10 team members, a yearly student report from the team.

-- ---------------------------------------------------------------- plan rules (one place)
create or replace function public.org_effective_plan(p_plan text, p_until timestamptz)
returns text language sql stable as $$
  select case when p_plan in ('pro', 'campus') and p_until is not null and p_until > now() then p_plan else 'free' end
$$;
create or replace function public.org_member_limit(p_plan text)
returns integer language sql immutable as $$
  select case p_plan when 'campus' then 10 when 'pro' then 3 else 1 end
$$;
create or replace function public.org_feature_quota(p_plan text)
returns integer language sql immutable as $$
  select case p_plan when 'campus' then 2 when 'pro' then 1 else 0 end
$$;
create or replace function public.org_slug_ok(s text)
returns boolean language sql immutable as $$
  select s not in ('admin', 'swabud', 'support', 'help', 'team', 'official', 'verified', 'staff', 'moderator', 'root', 'api',
    'login', 'signup', 'org', 'orgs', 'organizer', 'organizers', 'organisation', 'organization', 'about', 'contact', 'null',
    'undefined', 'new', 'edit', 'settings', 'dashboard', 'pricing', 'plans', 'billing', 'payment', 'payments', 'security',
    'privacy', 'terms', 'opportunities', 'listing', 'listings', 'profile', 'passport', 'submit', 'government', 'nepal')
$$;

-- ---------------------------------------------------------------- tables
create table if not exists public.organizations (
  id             uuid primary key default gen_random_uuid(),
  slug           text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$' and slug !~ '--'),
  name           text not null check (char_length(btrim(name)) between 2 and 100),
  kind           text not null default 'other' check (kind in ('college', 'club', 'company', 'community', 'ngo', 'government', 'other')),
  about          text not null default '' check (char_length(about) <= 800),
  website        text not null default '' check (website = '' or (website ~* '^https://[a-z0-9.-]+\.[a-z]{2,}(/[^\s<>"]*)?$' and char_length(website) <= 300)),
  city           text not null default '' check (char_length(city) <= 60),
  province       text not null default '' check (province in ('', 'koshi', 'madhesh', 'bagmati', 'gandaki', 'lumbini', 'karnali', 'sudurpashchim')),
  contact_email  text not null default '' check (contact_email = '' or (contact_email ~* '^[^@\s<>"]+@[^@\s<>"]+\.[^@\s<>"]+$' and char_length(contact_email) <= 200)),
  contact_phone  text not null default '' check (contact_phone ~ '^[0-9+() -]{0,24}$'),
  status         text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'suspended')),
  review_note    text not null default '' check (char_length(review_note) <= 600),
  verified       boolean not null default false,
  plan           text not null default 'free' check (plan in ('free', 'pro', 'campus')),
  plan_until     timestamptz,
  plan_source    text not null default '' check (plan_source in ('', 'trial', 'paid', 'gift')),
  trial_used     boolean not null default false,
  created_by     uuid default auth.uid() references auth.users (id) on delete set null,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  approved_at    timestamptz
);
alter table public.organizations drop constraint if exists organizations_slug_reserved;
alter table public.organizations add constraint organizations_slug_reserved check (public.org_slug_ok(slug));
create index if not exists organizations_status_idx on public.organizations (status, created_at);
create index if not exists organizations_creator_idx on public.organizations (created_by);

create table if not exists public.org_members (
  org_id    uuid not null references public.organizations (id) on delete cascade,
  user_id   uuid not null references auth.users (id) on delete cascade,
  role      text not null default 'editor' check (role in ('owner', 'editor')),
  added_at  timestamptz not null default now(),
  primary key (org_id, user_id)
);
create index if not exists org_members_user_idx on public.org_members (user_id);

create table if not exists public.org_invites (
  id          bigint generated always as identity primary key,
  org_id      uuid not null references public.organizations (id) on delete cascade,
  email       text not null check (email = lower(email) and email ~* '^[^@\s<>"]+@[^@\s<>"]+\.[^@\s<>"]+$' and char_length(email) <= 200),
  role        text not null default 'editor' check (role in ('owner', 'editor')),
  invited_by  uuid default auth.uid() references auth.users (id) on delete set null,
  created_at  timestamptz not null default now(),
  unique (org_id, email)
);
create index if not exists org_invites_email_idx on public.org_invites (email);

create table if not exists public.org_events (
  id           bigint generated always as identity primary key,
  org_id       uuid not null references public.organizations (id) on delete cascade,
  title        text not null check (char_length(btrim(title)) between 3 and 140),
  category     text not null check (category in ('hackathons', 'ctf', 'internships', 'scholarships', 'events', 'courses', 'volunteering', 'programs')),
  summary      text not null check (char_length(btrim(summary)) between 20 and 1200),
  who          text not null default '' check (char_length(who) <= 800),
  mode         text not null default 'Online' check (mode in ('Online', 'In person', 'Hybrid')),
  location     text not null default '' check (char_length(location) <= 160),
  region       text not null default 'nepal' check (region in ('nepal', 'online', 'abroad')),
  opens        date check (opens is null or opens between date '2020-01-01' and date '2100-01-01'),
  deadline     date check (deadline is null or deadline between date '2020-01-01' and date '2100-01-01'),
  start_date   date check (start_date is null or start_date between date '2020-01-01' and date '2100-01-01'),
  end_date     date check (end_date is null or end_date between date '2020-01-01' and date '2100-01-01'),
  cost         text not null default '' check (char_length(cost) <= 160),
  free         boolean not null default true,
  benefits     text not null default '' check (char_length(benefits) <= 600),
  level        text not null default 'All levels' check (char_length(level) <= 40),
  link         text not null check (link ~* '^https://[a-z0-9.-]+\.[a-z]{2,}(/[^\s<>"]*)?$' and char_length(link) <= 500),
  note         text not null default '' check (char_length(note) <= 600),
  status       text not null default 'review' check (status in ('review', 'changes', 'published', 'rejected', 'withdrawn')),
  review_note  text not null default '' check (char_length(review_note) <= 600),
  listing_slug text check (listing_slug is null or char_length(listing_slug) between 1 and 120),
  created_by   uuid default auth.uid() references auth.users (id) on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  reviewed_at  timestamptz,
  check (end_date is null or start_date is null or end_date >= start_date)
);
create index if not exists org_events_org_idx on public.org_events (org_id, created_at desc);
create index if not exists org_events_queue_idx on public.org_events (created_at) where status = 'review';

-- which listings on the site belong to which organizer (set only by admins)
create table if not exists public.org_listings (
  slug        text primary key check (char_length(slug) between 1 and 120),
  org_id      uuid not null references public.organizations (id) on delete cascade,
  source      text not null default 'admin' check (source in ('posted', 'claimed', 'admin')),
  created_at  timestamptz not null default now()
);
create index if not exists org_listings_org_idx on public.org_listings (org_id);

create table if not exists public.org_requests (
  id           bigint generated always as identity primary key,
  org_id       uuid not null references public.organizations (id) on delete cascade,
  kind         text not null check (kind in ('claim', 'change', 'upgrade', 'remove', 'other')),
  slug         text check (slug is null or char_length(slug) between 1 and 120),
  message      text not null default '' check (char_length(message) <= 1000),
  plan_wanted  text not null default '' check (plan_wanted in ('', 'pro', 'campus')),
  months       integer not null default 0 check (months in (0, 1, 3, 6, 12)),
  status       text not null default 'open' check (status in ('open', 'done', 'declined')),
  admin_note   text not null default '' check (char_length(admin_note) <= 600),
  created_by   uuid default auth.uid() references auth.users (id) on delete set null,
  created_at   timestamptz not null default now(),
  resolved_at  timestamptz
);
create index if not exists org_requests_org_idx on public.org_requests (org_id, created_at desc);
create index if not exists org_requests_open_idx on public.org_requests (created_at) where status = 'open';

create table if not exists public.org_follows (
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  org_id      uuid not null references public.organizations (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, org_id)
);
create index if not exists org_follows_org_idx on public.org_follows (org_id, created_at);

-- a listing pinned at the top of the opportunities list, shown with a "Featured" label
create table if not exists public.featured_listings (
  id          bigint generated always as identity primary key,
  slug        text not null check (char_length(slug) between 1 and 120),
  org_id      uuid references public.organizations (id) on delete cascade,
  starts_at   timestamptz not null default now(),
  ends_at     timestamptz not null,
  source      text not null default 'admin' check (source in ('plan', 'admin')),
  created_by  uuid default auth.uid() references auth.users (id) on delete set null,
  created_at  timestamptz not null default now(),
  check (ends_at > starts_at and ends_at <= starts_at + interval '60 days')
);
create index if not exists featured_listings_active_idx on public.featured_listings (ends_at desc);
create index if not exists featured_listings_org_idx on public.featured_listings (org_id, starts_at desc);

-- a record of every plan an admin switched on (paid, gift or trial extension)
create table if not exists public.org_payments (
  id          bigint generated always as identity primary key,
  org_id      uuid references public.organizations (id) on delete set null,
  org_name    text not null default '' check (char_length(org_name) <= 100),
  plan        text not null check (plan in ('free', 'pro', 'campus')),
  months      integer not null default 0 check (months between 0 and 36),
  amount_npr  integer not null default 0 check (amount_npr between 0 and 10000000),
  method      text not null default '' check (char_length(method) <= 40),
  reference   text not null default '' check (char_length(reference) <= 120),
  starts_at   timestamptz,
  ends_at     timestamptz,
  created_by  uuid default auth.uid() references auth.users (id) on delete set null,
  created_at  timestamptz not null default now()
);
create index if not exists org_payments_org_idx on public.org_payments (org_id, created_at desc);

-- ---------------------------------------------------------------- who belongs to an organization
create or replace function public.is_org_member(p_org uuid, p_owner_only boolean default false)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.org_members m
    where m.org_id = p_org and m.user_id = (select auth.uid()) and (not p_owner_only or m.role = 'owner')
  );
$$;

-- ---------------------------------------------------------------- guards: what the browser can and can't change
-- true for SWABUD admins, and for the SWABUD team working directly in the database (SQL Editor or the service key),
-- which is never the case for requests from the website (those always run as "anon" or "authenticated")
create or replace function public.org_trusted()
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(current_setting('role', true), 'none') not in ('anon', 'authenticated') or public.is_admin()
$$;

create or replace function public.org_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  new.updated_at := now();
  new.name := btrim(new.name);
  new.contact_email := lower(btrim(new.contact_email));
  if public.org_trusted() then
    if tg_op = 'UPDATE' and new.status = 'approved' and old.status is distinct from 'approved' then
      new.approved_at := coalesce(new.approved_at, now());
      -- first approval: Pro free for 60 days, once per organization
      if not old.trial_used and public.org_effective_plan(new.plan, new.plan_until) = 'free' then
        new.plan := 'pro'; new.plan_until := now() + interval '60 days'; new.plan_source := 'trial'; new.trial_used := true;
      end if;
    end if;
    return new;
  end if;

  if me is null then raise exception 'Please log in again.'; end if;
  if tg_op = 'INSERT' then
    if not exists (select 1 from auth.users u where u.id = me and u.email_confirmed_at is not null) then
      raise exception 'Confirm your email address before creating an organizer account.';
    end if;
    if (select count(*) from public.organizations o where o.created_by = me) >= 3 then
      raise exception 'One account can create up to 3 organizer accounts. Contact SWABUD for more.';
    end if;
    if (select count(*) from public.organizations o where o.created_at > now() - interval '1 hour') >= 30 then
      raise exception 'swabud_busy: Lots of sign-ups right now. Try again in a few minutes.' using errcode = 'P0001';
    end if;
    new.status := 'pending'; new.review_note := ''; new.verified := false;
    new.plan := 'free'; new.plan_until := null; new.plan_source := ''; new.trial_used := false;
    new.created_by := me; new.created_at := now(); new.approved_at := null;
    return new;
  end if;

  -- UPDATE by an owner (row level security already checked that)
  if old.status = 'suspended' then
    raise exception 'This organizer account is suspended. Contact SWABUD.';
  end if;
  if old.status = 'approved' and (new.slug is distinct from old.slug or new.name is distinct from old.name) then
    raise exception 'After approval, the name and page address can only be changed by SWABUD. Send a request from your dashboard.';
  end if;
  new.id := old.id; new.review_note := old.review_note; new.verified := old.verified;
  new.plan := old.plan; new.plan_until := old.plan_until; new.plan_source := old.plan_source; new.trial_used := old.trial_used;
  new.created_by := old.created_by; new.created_at := old.created_at; new.approved_at := old.approved_at;
  -- a rejected account that is edited goes back to the review queue
  new.status := case when old.status = 'rejected' then 'pending' else old.status end;
  return new;
end;
$$;
drop trigger if exists org_guard on public.organizations;
create trigger org_guard before insert or update on public.organizations
  for each row execute procedure public.org_guard();

-- the person who creates an organization becomes its first owner
create or replace function public.org_add_creator()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.created_by is not null then
    insert into public.org_members (org_id, user_id, role) values (new.id, new.created_by, 'owner') on conflict do nothing;
  end if;
  return new;
end;
$$;
drop trigger if exists org_add_creator on public.organizations;
create trigger org_add_creator after insert on public.organizations
  for each row execute procedure public.org_add_creator();

-- an organization always keeps at least one owner
create or replace function public.org_member_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then
    new.org_id := old.org_id; new.user_id := old.user_id; new.added_at := old.added_at;
    if old.role = 'owner' and new.role <> 'owner'
       and not exists (select 1 from public.org_members m where m.org_id = old.org_id and m.role = 'owner' and m.user_id <> old.user_id) then
      raise exception 'Make someone else an owner first.';
    end if;
    return new;
  end if;
  -- DELETE: allowed when the organization or the account itself is being deleted
  if old.role = 'owner'
     and exists (select 1 from public.organizations o where o.id = old.org_id)
     and exists (select 1 from auth.users u where u.id = old.user_id)
     and not exists (select 1 from public.org_members m where m.org_id = old.org_id and m.role = 'owner' and m.user_id <> old.user_id) then
    raise exception 'Make someone else an owner first.';
  end if;
  return old;
end;
$$;
drop trigger if exists org_member_guard on public.org_members;
create trigger org_member_guard before update or delete on public.org_members
  for each row execute procedure public.org_member_guard();

-- invites: only for approved organizations, and within the plan's team size
create or replace function public.org_invite_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  o public.organizations;
  lim integer;
begin
  new.email := lower(btrim(new.email));
  new.created_at := now();
  select * into o from public.organizations where id = new.org_id;
  if public.org_trusted() then return new; end if;
  new.invited_by := auth.uid();
  if o.status is distinct from 'approved' then raise exception 'You can invite your team once SWABUD has approved your organizer account.'; end if;
  if exists (select 1 from public.org_members m join auth.users u on u.id = m.user_id
             where m.org_id = new.org_id and lower(u.email) = new.email) then
    raise exception 'That person is already in your team.';
  end if;
  lim := public.org_member_limit(public.org_effective_plan(o.plan, o.plan_until));
  if (select count(*) from public.org_members m where m.org_id = new.org_id)
     + (select count(*) from public.org_invites i where i.org_id = new.org_id) >= lim then
    raise exception 'Your plan allows % team member%. Upgrade to add more.', lim, case when lim = 1 then '' else 's' end;
  end if;
  return new;
end;
$$;
drop trigger if exists org_invite_guard on public.org_invites;
create trigger org_invite_guard before insert on public.org_invites
  for each row execute procedure public.org_invite_guard();

-- events: organizers send them for review; only admins can review or publish
create or replace function public.org_event_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  st text;
begin
  new.updated_at := now();
  new.title := btrim(new.title);
  if public.org_trusted() then
    if tg_op = 'UPDATE' then
      new.org_id := old.org_id; new.created_by := old.created_by; new.created_at := old.created_at;
      if new.status is distinct from old.status then new.reviewed_at := now(); end if;
    end if;
    return new;
  end if;

  select status into st from public.organizations where id = new.org_id;
  if st is distinct from 'approved' then
    raise exception 'You can send events once SWABUD has approved your organizer account.';
  end if;
  if tg_op = 'INSERT' then
    if (select count(*) from public.org_events e where e.org_id = new.org_id and e.status in ('review', 'changes')) >= 20 then
      raise exception 'You have 20 events waiting for review. Please wait for the team to go through them.';
    end if;
    if (select count(*) from public.org_events e where e.org_id = new.org_id and e.created_at > now() - interval '1 day') >= 10 then
      raise exception 'You can send up to 10 events a day.';
    end if;
    new.status := 'review'; new.review_note := ''; new.listing_slug := null; new.reviewed_at := null;
    new.created_by := auth.uid(); new.created_at := now();
    return new;
  end if;

  -- UPDATE by a team member: only while it is waiting for review or for changes
  if old.status not in ('review', 'changes') then
    raise exception 'This event has already been reviewed. Send a change request instead.';
  end if;
  new.status := case when new.status = 'withdrawn' then 'withdrawn' else 'review' end;
  new.org_id := old.org_id; new.review_note := old.review_note; new.listing_slug := old.listing_slug;
  new.reviewed_at := old.reviewed_at; new.created_by := old.created_by; new.created_at := old.created_at;
  return new;
end;
$$;
drop trigger if exists org_event_guard on public.org_events;
create trigger org_event_guard before insert or update on public.org_events
  for each row execute procedure public.org_event_guard();

create or replace function public.org_request_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  st text;
begin
  if public.org_trusted() then
    if tg_op = 'UPDATE' then
      new.org_id := old.org_id; new.created_by := old.created_by; new.created_at := old.created_at;
      if new.status is distinct from old.status then new.resolved_at := case when new.status = 'open' then null else now() end; end if;
    end if;
    return new;
  end if;
  select status into st from public.organizations where id = new.org_id;
  if st is distinct from 'approved' then raise exception 'Requests open once SWABUD has approved your organizer account.'; end if;
  if (select count(*) from public.org_requests r where r.org_id = new.org_id and r.status = 'open') >= 10 then
    raise exception 'You have 10 open requests. Please wait for the team to answer them.';
  end if;
  new.status := 'open'; new.admin_note := ''; new.resolved_at := null; new.created_by := auth.uid(); new.created_at := now();
  if new.kind <> 'upgrade' then new.plan_wanted := ''; new.months := 0; end if;
  return new;
end;
$$;
drop trigger if exists org_request_guard on public.org_requests;
create trigger org_request_guard before insert or update on public.org_requests
  for each row execute procedure public.org_request_guard();

create or replace function public.org_follow_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.organizations o where o.id = new.org_id and o.status = 'approved') then
    raise exception 'This organizer can''t be followed.';
  end if;
  if (select count(*) from public.org_follows f where f.user_id = new.user_id) >= 300 then
    raise exception 'You can follow up to 300 organizers.';
  end if;
  new.created_at := now();
  return new;
end;
$$;
drop trigger if exists org_follow_guard on public.org_follows;
create trigger org_follow_guard before insert on public.org_follows
  for each row execute procedure public.org_follow_guard();

-- ---------------------------------------------------------------- row level security
alter table public.organizations     enable row level security;
alter table public.org_members       enable row level security;
alter table public.org_invites       enable row level security;
alter table public.org_events        enable row level security;
alter table public.org_listings      enable row level security;
alter table public.org_requests      enable row level security;
alter table public.org_follows       enable row level security;
alter table public.featured_listings enable row level security;
alter table public.org_payments      enable row level security;

drop policy if exists "orgs read team or admin"   on public.organizations;
drop policy if exists "orgs insert signed in"     on public.organizations;
drop policy if exists "orgs update owner or admin" on public.organizations;
drop policy if exists "orgs delete owner or admin" on public.organizations;
create policy "orgs read team or admin" on public.organizations for select to authenticated
  using ((select public.is_org_member(id)) or (select public.is_admin()));
create policy "orgs insert signed in" on public.organizations for insert to authenticated
  with check ((select auth.uid()) is not null);
create policy "orgs update owner or admin" on public.organizations for update to authenticated
  using ((select public.is_org_member(id, true)) or (select public.is_admin()))
  with check ((select public.is_org_member(id, true)) or (select public.is_admin()));
-- owners can delete an account that isn't live yet; approved accounts are removed by SWABUD
create policy "orgs delete owner or admin" on public.organizations for delete to authenticated
  using (((select public.is_org_member(id, true)) and status in ('pending', 'rejected')) or (select public.is_admin()));

drop policy if exists "members read team or admin" on public.org_members;
drop policy if exists "members insert admin"       on public.org_members;
drop policy if exists "members update owner"       on public.org_members;
drop policy if exists "members delete"             on public.org_members;
create policy "members read team or admin" on public.org_members for select to authenticated
  using ((select public.is_org_member(org_id)) or (select public.is_admin()));
create policy "members insert admin" on public.org_members for insert to authenticated
  with check ((select public.is_admin()));
create policy "members update owner" on public.org_members for update to authenticated
  using ((select public.is_org_member(org_id, true)) or (select public.is_admin()))
  with check ((select public.is_org_member(org_id, true)) or (select public.is_admin()));
create policy "members delete" on public.org_members for delete to authenticated
  using (user_id = (select auth.uid()) or (select public.is_org_member(org_id, true)) or (select public.is_admin()));

drop policy if exists "invites read"   on public.org_invites;
drop policy if exists "invites insert" on public.org_invites;
drop policy if exists "invites delete" on public.org_invites;
create policy "invites read" on public.org_invites for select to authenticated
  using ((select public.is_org_member(org_id, true)) or (select public.is_admin())
         or email = lower(coalesce((select auth.jwt()) ->> 'email', '')));
create policy "invites insert" on public.org_invites for insert to authenticated
  with check ((select public.is_org_member(org_id, true)) or (select public.is_admin()));
create policy "invites delete" on public.org_invites for delete to authenticated
  using ((select public.is_org_member(org_id, true)) or (select public.is_admin())
         or email = lower(coalesce((select auth.jwt()) ->> 'email', '')));

drop policy if exists "events read team or admin" on public.org_events;
drop policy if exists "events insert team"        on public.org_events;
drop policy if exists "events update team or admin" on public.org_events;
drop policy if exists "events delete"             on public.org_events;
create policy "events read team or admin" on public.org_events for select to authenticated
  using ((select public.is_org_member(org_id)) or (select public.is_admin()));
create policy "events insert team" on public.org_events for insert to authenticated
  with check ((select public.is_org_member(org_id)) or (select public.is_admin()));
create policy "events update team or admin" on public.org_events for update to authenticated
  using ((select public.is_org_member(org_id)) or (select public.is_admin()))
  with check ((select public.is_org_member(org_id)) or (select public.is_admin()));
create policy "events delete" on public.org_events for delete to authenticated
  using (((select public.is_org_member(org_id)) and status <> 'published') or (select public.is_admin()));

drop policy if exists "org listings read" on public.org_listings;
drop policy if exists "org listings admin" on public.org_listings;
create policy "org listings read" on public.org_listings for select to authenticated
  using ((select public.is_org_member(org_id)) or (select public.is_admin()));
create policy "org listings admin" on public.org_listings for all to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists "requests read"   on public.org_requests;
drop policy if exists "requests insert" on public.org_requests;
drop policy if exists "requests update admin" on public.org_requests;
drop policy if exists "requests delete" on public.org_requests;
create policy "requests read" on public.org_requests for select to authenticated
  using ((select public.is_org_member(org_id)) or (select public.is_admin()));
create policy "requests insert" on public.org_requests for insert to authenticated
  with check ((select public.is_org_member(org_id)) or (select public.is_admin()));
create policy "requests update admin" on public.org_requests for update to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));
create policy "requests delete" on public.org_requests for delete to authenticated
  using (((select public.is_org_member(org_id)) and status = 'open') or (select public.is_admin()));

drop policy if exists "follows read own or admin" on public.org_follows;
drop policy if exists "follows insert own"        on public.org_follows;
drop policy if exists "follows delete own"        on public.org_follows;
create policy "follows read own or admin" on public.org_follows for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));
create policy "follows insert own" on public.org_follows for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "follows delete own" on public.org_follows for delete to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));

drop policy if exists "featured read" on public.featured_listings;
drop policy if exists "featured admin" on public.featured_listings;
create policy "featured read" on public.featured_listings for select to authenticated
  using ((org_id is not null and (select public.is_org_member(org_id))) or (select public.is_admin()));
create policy "featured admin" on public.featured_listings for all to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists "payments read owner or admin" on public.org_payments;
drop policy if exists "payments admin" on public.org_payments;
create policy "payments read owner or admin" on public.org_payments for select to authenticated
  using ((org_id is not null and (select public.is_org_member(org_id, true))) or (select public.is_admin()));
create policy "payments admin" on public.org_payments for all to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

-- visitors who aren't signed in never read these tables directly
revoke all on public.organizations, public.org_members, public.org_invites, public.org_events, public.org_listings,
  public.org_requests, public.org_follows, public.featured_listings, public.org_payments from anon;

-- ---------------------------------------------------------------- functions for the organizer dashboard
-- the organizations the signed-in person belongs to, with their role and current plan
create or replace function public.my_orgs()
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', o.id, 'slug', o.slug, 'name', o.name, 'kind', o.kind, 'about', o.about, 'website', o.website, 'city', o.city,
    'province', o.province, 'contact_email', o.contact_email, 'contact_phone', o.contact_phone, 'status', o.status,
    'review_note', o.review_note, 'verified', o.verified, 'plan', public.org_effective_plan(o.plan, o.plan_until),
    'plan_stored', o.plan, 'plan_until', o.plan_until, 'plan_source', o.plan_source, 'trial_used', o.trial_used,
    'created_at', o.created_at, 'approved_at', o.approved_at, 'role', m.role,
    'members', (select count(*) from public.org_members x where x.org_id = o.id),
    'invites', (select count(*) from public.org_invites x where x.org_id = o.id)
  ) order by o.created_at), '[]'::jsonb)
  from public.org_members m join public.organizations o on o.id = m.org_id
  where m.user_id = (select auth.uid());
$$;

-- invites waiting for the signed-in person (matched on their confirmed email)
create or replace function public.my_org_invites()
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('org_id', o.id, 'name', o.name, 'slug', o.slug, 'role', i.role, 'invited_at', i.created_at)
    order by i.created_at desc), '[]'::jsonb)
  from public.org_invites i
  join public.organizations o on o.id = i.org_id and o.status = 'approved'
  join auth.users u on u.id = (select auth.uid()) and u.email_confirmed_at is not null and lower(u.email) = i.email;
$$;

create or replace function public.org_accept_invite(p_org uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  em text;
  inv public.org_invites;
  o public.organizations;
begin
  select lower(u.email) into em from auth.users u where u.id = me and u.email_confirmed_at is not null;
  if em is null then raise exception 'Log in with a confirmed email first.'; end if;
  select * into inv from public.org_invites where org_id = p_org and email = em;
  if inv.id is null then raise exception 'This invite is no longer open.'; end if;
  select * into o from public.organizations where id = p_org;
  if o.status is distinct from 'approved' then raise exception 'This organizer account isn''t active.'; end if;
  if not exists (select 1 from public.org_members where org_id = p_org and user_id = me) then
    if (select count(*) from public.org_members where org_id = p_org) >= public.org_member_limit(public.org_effective_plan(o.plan, o.plan_until)) then
      raise exception 'This team is full on its current plan. Ask the owner to upgrade.';
    end if;
    insert into public.org_members (org_id, user_id, role) values (p_org, me, inv.role);
  end if;
  delete from public.org_invites where id = inv.id;
  return jsonb_build_object('id', o.id, 'slug', o.slug, 'name', o.name);
end;
$$;

-- the team of an organization: members only
create or replace function public.org_team(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not (public.is_org_member(p_org) or public.org_trusted()) then raise exception 'Not allowed.'; end if;
  return jsonb_build_object(
    'members', coalesce((select jsonb_agg(jsonb_build_object(
        'user_id', m.user_id, 'role', m.role, 'added_at', m.added_at, 'email', u.email, 'me', m.user_id = (select auth.uid()),
        'name', coalesce(nullif(p.full_name, ''), u.raw_user_meta_data ->> 'full_name', split_part(u.email, '@', 1)))
        order by m.role desc, m.added_at)
      from public.org_members m join auth.users u on u.id = m.user_id left join public.profiles p on p.id = m.user_id
      where m.org_id = p_org), '[]'::jsonb),
    'invites', coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'email', i.email, 'role', i.role, 'created_at', i.created_at)
        order by i.created_at)
      from public.org_invites i where i.org_id = p_org and (public.is_org_member(p_org, true) or public.org_trusted())), '[]'::jsonb)
  );
end;
$$;

-- stats for an organization's listings. Free: views and followers. Pro and Campus: everything.
-- Never returns who a student is: only totals, and colleges/cities shared by 3 or more students.
create or replace function public.org_stats(p_org uuid, p_days integer default 30)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  o public.organizations;
  pl text;
  d integer := least(greatest(coalesce(p_days, 30), 7), 365);
  since timestamptz := now() - make_interval(days => least(greatest(coalesce(p_days, 30), 7), 365));
  slugs text[];
  paths text[];
  res jsonb;
begin
  if not (public.is_org_member(p_org) or public.org_trusted()) then raise exception 'Not allowed.'; end if;
  select * into o from public.organizations where id = p_org;
  pl := public.org_effective_plan(o.plan, o.plan_until);
  select coalesce(array_agg(l.slug order by l.created_at), '{}') into slugs from public.org_listings l where l.org_id = p_org;
  select coalesce(array_agg(x), '{}') into paths
    from unnest(slugs) s, lateral (values ('/opportunities/' || s || '.html'), ('/listing.html?id=' || s)) v(x);

  res := jsonb_build_object(
    'plan', pl, 'days', d, 'full', pl <> 'free', 'listings', to_jsonb(slugs),
    'followers', (select count(*) from public.org_follows f where f.org_id = p_org),
    'new_followers', (select count(*) from public.org_follows f where f.org_id = p_org and f.created_at > since),
    'views', (select count(*) from public.page_views v where v.created_at > since and v.path = any (paths)),
    'visitors', (select count(distinct v.visitor) from public.page_views v where v.created_at > since and v.path = any (paths))
  );
  if pl = 'free' then return res; end if;

  return res || jsonb_build_object(
    'per_listing', coalesce((select jsonb_agg(jsonb_build_object(
        'slug', s,
        'views', (select count(*) from public.page_views v where v.created_at > since
                  and v.path in ('/opportunities/' || s || '.html', '/listing.html?id=' || s)),
        'saves', (select count(*) from public.saved x where x.slug = s),
        'applied', (select count(*) from public.saved x where x.slug = s and x.status in ('applied', 'accepted', 'rejected')),
        'scans', (select count(*) from public.poster_scans p where p.created_at > since
                  and p.path in ('/opportunities/' || s || '.html', '/listing.html?id=' || s))
      ) order by s) from unnest(slugs) s), '[]'::jsonb),
    'saves', (select count(*) from public.saved x where x.slug = any (slugs)),
    'preparing', (select count(*) from public.saved x where x.slug = any (slugs) and x.status = 'preparing'),
    'applied', (select count(*) from public.saved x where x.slug = any (slugs) and x.status in ('applied', 'accepted', 'rejected')),
    'scans', (select count(*) from public.poster_scans p where p.created_at > since and p.path = any (paths)),
    'daily', (select coalesce(jsonb_agg(jsonb_build_object('day', g.day::date, 'views', coalesce(c.n, 0)) order by g.day), '[]'::jsonb)
      from generate_series(((now() at time zone 'Asia/Kathmandu')::date - (d - 1)), (now() at time zone 'Asia/Kathmandu')::date, interval '1 day') as g(day)
      left join (select (v.created_at at time zone 'Asia/Kathmandu')::date as day, count(*) as n from public.page_views v
                 where v.created_at > since and v.path = any (paths) group by 1) c on c.day = g.day::date),
    'devices', (select coalesce(jsonb_object_agg(t.device, t.n), '{}'::jsonb) from (
      select v.device, count(*) as n from public.page_views v where v.created_at > since and v.path = any (paths) group by v.device) t),
    'sources', (select coalesce(jsonb_agg(jsonb_build_object('host', t.h, 'n', t.n) order by t.n desc), '[]'::jsonb) from (
      select coalesce(nullif(v.ref_host, ''), 'direct') as h, count(*) as n from public.page_views v
      where v.created_at > since and v.path = any (paths) group by 1 order by 2 desc limit 8) t),
    'colleges', (select coalesce(jsonb_agg(jsonb_build_object('name', t.k, 'n', t.n) order by t.n desc), '[]'::jsonb) from (
      select btrim(p.college) as k, count(distinct x.user_id) as n from public.saved x join public.profiles p on p.id = x.user_id
      where x.slug = any (slugs) and coalesce(btrim(p.college), '') <> ''
      group by 1 having count(distinct x.user_id) >= 3 order by 2 desc limit 10) t),
    'cities', (select coalesce(jsonb_agg(jsonb_build_object('name', t.k, 'n', t.n) order by t.n desc), '[]'::jsonb) from (
      select initcap(btrim(p.city)) as k, count(distinct x.user_id) as n from public.saved x join public.profiles p on p.id = x.user_id
      where x.slug = any (slugs) and coalesce(btrim(p.city), '') <> ''
      group by 1 having count(distinct x.user_id) >= 3 order by 2 desc limit 10) t),
    'featured', (select coalesce(jsonb_agg(jsonb_build_object('slug', f.slug, 'starts_at', f.starts_at, 'ends_at', f.ends_at) order by f.starts_at desc), '[]'::jsonb)
      from public.featured_listings f where f.org_id = p_org and f.ends_at > now() - interval '90 days')
  );
end;
$$;

-- pin one of the organization's listings at the top of the list for 14 days (Pro: 1 a month, Campus: 2 a month)
create or replace function public.org_feature_listing(p_org uuid, p_slug text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  o public.organizations;
  pl text;
  used integer;
  month_start timestamptz := (date_trunc('month', now() at time zone 'Asia/Kathmandu')) at time zone 'Asia/Kathmandu';
  f public.featured_listings;
begin
  if not public.is_org_member(p_org) then raise exception 'Not allowed.'; end if;
  select * into o from public.organizations where id = p_org;
  if o.status is distinct from 'approved' then raise exception 'This organizer account isn''t active.'; end if;
  pl := public.org_effective_plan(o.plan, o.plan_until);
  if public.org_feature_quota(pl) = 0 then raise exception 'Featured listings come with Pro and Campus plans.'; end if;
  if not exists (select 1 from public.org_listings l where l.org_id = p_org and l.slug = p_slug) then
    raise exception 'That listing isn''t linked to your organizer account.';
  end if;
  if exists (select 1 from public.featured_listings x where x.slug = p_slug and x.ends_at > now()) then
    raise exception 'That listing is already featured.';
  end if;
  select count(*) into used from public.featured_listings x where x.org_id = p_org and x.source = 'plan' and x.starts_at >= month_start;
  if used >= public.org_feature_quota(pl) then
    raise exception 'You have used this month''s featured listing%. It resets on the 1st.', case when public.org_feature_quota(pl) = 1 then '' else 's' end;
  end if;
  insert into public.featured_listings (slug, org_id, starts_at, ends_at, source, created_by)
  values (p_slug, p_org, now(), now() + interval '14 days', 'plan', auth.uid()) returning * into f;
  return jsonb_build_object('slug', f.slug, 'starts_at', f.starts_at, 'ends_at', f.ends_at);
end;
$$;

-- the organizations a student follows, with their linked listings (for the profile page)
create or replace function public.my_follows()
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', o.id, 'slug', o.slug, 'name', o.name, 'kind', o.kind, 'since', f.created_at,
    'verified', o.verified and public.org_effective_plan(o.plan, o.plan_until) <> 'free',
    'listings', coalesce((select jsonb_agg(l.slug order by l.created_at desc) from public.org_listings l where l.org_id = o.id), '[]'::jsonb)
  ) order by f.created_at desc), '[]'::jsonb)
  from public.org_follows f join public.organizations o on o.id = f.org_id and o.status = 'approved'
  where f.user_id = (select auth.uid());
$$;

-- ---------------------------------------------------------------- public functions (no sign-in needed)
-- an approved organizer's public page. No contact details, no team, no plan.
create or replace function public.org_public(p_slug text)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', o.id, 'slug', o.slug, 'name', o.name, 'kind', o.kind, 'about', o.about, 'website', o.website,
    'city', o.city, 'province', o.province, 'since', o.approved_at,
    'verified', o.verified and public.org_effective_plan(o.plan, o.plan_until) <> 'free',
    'followers', (select count(*) from public.org_follows f where f.org_id = o.id),
    'following', exists (select 1 from public.org_follows f where f.org_id = o.id and f.user_id = (select auth.uid())),
    'listings', coalesce((select jsonb_agg(l.slug order by l.created_at desc) from public.org_listings l where l.org_id = o.id), '[]'::jsonb)
  )
  from public.organizations o
  where o.slug = lower(left(coalesce(p_slug, ''), 40)) and o.status = 'approved';
$$;

-- what every listing page needs: which organizer posted which listing, and what is featured right now
create or replace function public.org_public_index()
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'orgs', coalesce((select jsonb_object_agg(o.id, jsonb_build_object('slug', o.slug, 'name', o.name,
        'verified', o.verified and public.org_effective_plan(o.plan, o.plan_until) <> 'free'))
      from public.organizations o where o.status = 'approved'), '{}'::jsonb),
    'listings', coalesce((select jsonb_object_agg(l.slug, l.org_id) from public.org_listings l
      join public.organizations o on o.id = l.org_id and o.status = 'approved'), '{}'::jsonb),
    -- sponsored = an organizer's placement (paid); otherwise a pick by the SWABUD team
    'featured', coalesce((select jsonb_agg(jsonb_build_object('slug', t.slug, 'sponsored', t.sponsored)) from (
      select f.slug, bool_or(f.org_id is not null) as sponsored from public.featured_listings f
      left join public.organizations o on o.id = f.org_id
      where f.starts_at <= now() and f.ends_at > now() and (f.org_id is null or o.status = 'approved')
      group by f.slug) t), '[]'::jsonb)
  );
$$;

-- ---------------------------------------------------------------- admin functions
create or replace function public.admin_orgs()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.org_trusted() then raise exception 'Not allowed.'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
    'id', o.id, 'slug', o.slug, 'name', o.name, 'kind', o.kind, 'about', o.about, 'website', o.website, 'city', o.city,
    'province', o.province, 'contact_email', o.contact_email, 'contact_phone', o.contact_phone, 'status', o.status,
    'review_note', o.review_note, 'verified', o.verified, 'plan', public.org_effective_plan(o.plan, o.plan_until),
    'plan_stored', o.plan, 'plan_until', o.plan_until, 'plan_source', o.plan_source, 'trial_used', o.trial_used,
    'created_at', o.created_at, 'approved_at', o.approved_at,
    'owner_email', (select u.email from public.org_members m join auth.users u on u.id = m.user_id
                    where m.org_id = o.id and m.role = 'owner' order by m.added_at limit 1),
    'members', (select count(*) from public.org_members m where m.org_id = o.id),
    'listings', (select count(*) from public.org_listings l where l.org_id = o.id),
    'followers', (select count(*) from public.org_follows f where f.org_id = o.id),
    'events_waiting', (select count(*) from public.org_events e where e.org_id = o.id and e.status = 'review'),
    'requests_open', (select count(*) from public.org_requests r where r.org_id = o.id and r.status = 'open')
  ) order by o.created_at desc) from public.organizations o), '[]'::jsonb);
end;
$$;

-- switch on (or extend) a plan and record the payment. months = 0 with plan 'free' ends the plan now.
create or replace function public.admin_set_plan(p_org uuid, p_plan text, p_months integer, p_amount integer default 0,
                                                 p_method text default '', p_reference text default '')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  o public.organizations;
  start_at timestamptz;
  end_at timestamptz;
begin
  if not public.org_trusted() then raise exception 'Not allowed.'; end if;
  if p_plan not in ('free', 'pro', 'campus') then raise exception 'Unknown plan.'; end if;
  if p_plan <> 'free' and (p_months is null or p_months < 1 or p_months > 36) then raise exception 'Choose 1 to 36 months.'; end if;
  select * into o from public.organizations where id = p_org for update;
  if o.id is null then raise exception 'Organizer not found.'; end if;
  if p_plan = 'free' then
    update public.organizations set plan = 'free', plan_until = null, plan_source = '' where id = p_org;
    start_at := now(); end_at := now();
  else
    -- the same plan, still running: add the months on top; otherwise start today
    start_at := case when o.plan = p_plan and o.plan_until > now() then o.plan_until else now() end;
    end_at := start_at + make_interval(months => p_months);
    update public.organizations set plan = p_plan, plan_until = end_at,
      plan_source = case when coalesce(p_amount, 0) > 0 then 'paid' else 'gift' end where id = p_org;
  end if;
  insert into public.org_payments (org_id, org_name, plan, months, amount_npr, method, reference, starts_at, ends_at)
  values (p_org, o.name, p_plan, coalesce(p_months, 0), coalesce(p_amount, 0), left(coalesce(p_method, ''), 40), left(coalesce(p_reference, ''), 120), start_at, end_at);
  return jsonb_build_object('plan', p_plan, 'plan_until', case when p_plan = 'free' then null else end_at end);
end;
$$;

-- after an admin publishes an organizer's event as a listing: mark it published and link the listing
create or replace function public.admin_org_publish_event(p_event bigint, p_slug text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  ev public.org_events;
begin
  if not public.org_trusted() then raise exception 'Not allowed.'; end if;
  if p_slug is null or p_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then raise exception 'Bad listing address.'; end if;
  update public.org_events set status = 'published', listing_slug = p_slug, review_note = ''
    where id = p_event returning * into ev;
  if ev.id is null then raise exception 'Event not found.'; end if;
  insert into public.org_listings (slug, org_id, source) values (p_slug, ev.org_id, 'posted')
    on conflict (slug) do update set org_id = excluded.org_id, source = 'posted';
  return jsonb_build_object('id', ev.id, 'slug', p_slug, 'org_id', ev.org_id);
end;
$$;

-- ---------------------------------------------------------------- who can call what
revoke all on function public.org_effective_plan(text, timestamptz) from public;
revoke all on function public.org_member_limit(text) from public;
revoke all on function public.org_feature_quota(text) from public;
revoke all on function public.is_org_member(uuid, boolean) from public;
revoke all on function public.org_trusted() from public;
revoke all on function public.org_guard() from public;
revoke all on function public.org_add_creator() from public;
revoke all on function public.org_member_guard() from public;
revoke all on function public.org_invite_guard() from public;
revoke all on function public.org_event_guard() from public;
revoke all on function public.org_request_guard() from public;
revoke all on function public.org_follow_guard() from public;
revoke all on function public.my_orgs() from public;
revoke all on function public.my_org_invites() from public;
revoke all on function public.org_accept_invite(uuid) from public;
revoke all on function public.org_team(uuid) from public;
revoke all on function public.org_stats(uuid, integer) from public;
revoke all on function public.org_feature_listing(uuid, text) from public;
revoke all on function public.my_follows() from public;
revoke all on function public.org_public(text) from public;
revoke all on function public.org_public_index() from public;
revoke all on function public.admin_orgs() from public;
revoke all on function public.admin_set_plan(uuid, text, integer, integer, text, text) from public;
revoke all on function public.admin_org_publish_event(bigint, text) from public;

grant execute on function public.org_effective_plan(text, timestamptz) to anon, authenticated;
grant execute on function public.org_member_limit(text) to authenticated;
grant execute on function public.org_feature_quota(text) to authenticated;
grant execute on function public.is_org_member(uuid, boolean) to authenticated;
grant execute on function public.org_trusted() to authenticated;
grant execute on function public.my_orgs() to authenticated;
grant execute on function public.my_org_invites() to authenticated;
grant execute on function public.org_accept_invite(uuid) to authenticated;
grant execute on function public.org_team(uuid) to authenticated;
grant execute on function public.org_stats(uuid, integer) to authenticated;
grant execute on function public.org_feature_listing(uuid, text) to authenticated;
grant execute on function public.my_follows() to authenticated;
grant execute on function public.org_public(text) to anon, authenticated;
grant execute on function public.org_public_index() to anon, authenticated;
grant execute on function public.admin_orgs() to authenticated;
grant execute on function public.admin_set_plan(uuid, text, integer, integer, text, text) to authenticated;
grant execute on function public.admin_org_publish_event(bigint, text) to authenticated;

-- ---------------------------------------------------------------- handy queries for the SWABUD team
-- Organizer accounts waiting for approval:
--   select name, slug, kind, city, created_at from public.organizations where status = 'pending' order by created_at;
-- Plans ending in the next 14 days:
--   select name, plan, plan_until from public.organizations where plan <> 'free' and plan_until between now() and now() + interval '14 days';
-- Money recorded this year:
--   select sum(amount_npr) from public.org_payments where created_at >= date_trunc('year', now());
