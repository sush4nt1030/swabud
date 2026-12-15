-- SWABUD spam limits for the tables anyone can write to without logging in:
--   page_views (visit counts), poster_scans (notice-board QR scans), demand_requests (Nepal map requests).
-- Run once in the Supabase SQL Editor, after insights.sql and run-all-new.sql. Safe to run again.
--
-- How it works: a check runs before each new row. Visits and scans over the limit are dropped quietly
-- (the visitor notices nothing, the fake numbers never reach your stats). A map request over the limit
-- is refused with a friendly "try again later" message, so a real student knows what happened.
-- No IP addresses are used or stored.
--
-- Limits (change the numbers here and run the file again):
--   visits:       one visitor code: 60 per 10 minutes, 400 per day.  Whole site: 600 per minute.
--   poster scans: one poster tag: 200 per hour.                       Whole site: 60 per minute.
--   map requests: one account or email: 10 per day.                   Whole site: 40 per 10 minutes.
--                 The same request text twice in 10 minutes is refused.

create index if not exists page_views_visitor_idx on public.page_views (visitor, created_at desc);
create index if not exists poster_scans_created_idx on public.poster_scans (created_at desc);
create index if not exists demand_requests_user_idx on public.demand_requests (user_id, created_at desc) where user_id is not null;

-- ---------------------------------------------------------------- visits
create or replace function public.limit_page_views()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.page_views where visitor = new.visitor and created_at > now() - interval '10 minutes') >= 60
     or (select count(*) from public.page_views where visitor = new.visitor and created_at > now() - interval '1 day') >= 400
     or (select count(*) from public.page_views where created_at > now() - interval '1 minute') >= 600 then
    return null;  -- over the limit: skip this row quietly
  end if;
  new.created_at := now();  -- nobody can back-date a visit
  return new;
end $$;
drop trigger if exists page_views_limit on public.page_views;
create trigger page_views_limit before insert on public.page_views for each row execute function public.limit_page_views();

-- ---------------------------------------------------------------- poster scans
create or replace function public.limit_poster_scans()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.poster_scans where src = new.src and created_at > now() - interval '1 hour') >= 200
     or (select count(*) from public.poster_scans where created_at > now() - interval '1 minute') >= 60 then
    return null;
  end if;
  new.created_at := now();
  return new;
end $$;
drop trigger if exists poster_scans_limit on public.poster_scans;
create trigger poster_scans_limit before insert on public.poster_scans for each row execute function public.limit_poster_scans();

-- ---------------------------------------------------------------- map requests
create or replace function public.limit_demand_requests()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.demand_requests where created_at > now() - interval '10 minutes') >= 40 then
    raise exception 'swabud_busy: Lots of requests right now. Please try again in a few minutes.' using errcode = 'P0001';
  end if;
  if new.user_id is not null and (select count(*) from public.demand_requests where user_id = new.user_id and created_at > now() - interval '1 day') >= 10 then
    raise exception 'swabud_busy: You have sent a lot of requests today. Please try again tomorrow.' using errcode = 'P0001';
  end if;
  if new.email <> '' and (select count(*) from public.demand_requests where lower(email) = lower(new.email) and created_at > now() - interval '1 day') >= 10 then
    raise exception 'swabud_busy: You have sent a lot of requests today. Please try again tomorrow.' using errcode = 'P0001';
  end if;
  if new.wants <> '' and exists (select 1 from public.demand_requests where wants = new.wants and province = new.province
        and category = new.category and created_at > now() - interval '10 minutes') then
    raise exception 'swabud_busy: This request was just sent. Thank you!' using errcode = 'P0001';
  end if;
  new.created_at := now();
  return new;
end $$;
drop trigger if exists demand_requests_limit on public.demand_requests;
create trigger demand_requests_limit before insert on public.demand_requests for each row execute function public.limit_demand_requests();

-- the checks are only ever run by the triggers above
revoke all on function public.limit_page_views() from public, anon, authenticated;
revoke all on function public.limit_poster_scans() from public, anon, authenticated;
revoke all on function public.limit_demand_requests() from public, anon, authenticated;

select 'limits ready' as result;
