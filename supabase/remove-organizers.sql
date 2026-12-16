-- Removes the organizer accounts feature from the database: its 9 tables and 25 functions.
-- Run in Supabase: SQL Editor > New query > paste this whole file > Run. Safe to run again.
-- Nothing else is touched: listings, accounts, profiles, Passport, saved items, teams, visit counts
-- and the admin panel stay exactly as they are. If anything unexpected depends on these objects,
-- the whole script stops with an error and nothing is removed.

begin;

-- Tables. Their rules, triggers and indexes go with them.
drop table if exists
  public.featured_listings,
  public.org_payments,
  public.org_follows,
  public.org_requests,
  public.org_listings,
  public.org_events,
  public.org_invites,
  public.org_members,
  public.organizations;

-- Functions
drop function if exists public.org_effective_plan(text, timestamptz);
drop function if exists public.org_member_limit(text);
drop function if exists public.org_feature_quota(text);
drop function if exists public.org_slug_ok(text);
drop function if exists public.is_org_member(uuid, boolean);
drop function if exists public.org_trusted();
drop function if exists public.org_guard();
drop function if exists public.org_add_creator();
drop function if exists public.org_member_guard();
drop function if exists public.org_invite_guard();
drop function if exists public.org_event_guard();
drop function if exists public.org_request_guard();
drop function if exists public.org_follow_guard();
drop function if exists public.my_orgs();
drop function if exists public.my_org_invites();
drop function if exists public.org_accept_invite(uuid);
drop function if exists public.org_team(uuid);
drop function if exists public.org_stats(uuid, integer);
drop function if exists public.org_feature_listing(uuid, text);
drop function if exists public.my_follows();
drop function if exists public.org_public(text);
drop function if exists public.org_public_index();
drop function if exists public.admin_orgs();
drop function if exists public.admin_set_plan(uuid, text, integer, integer, text, text);
drop function if exists public.admin_org_publish_event(bigint, text);

commit;

-- Tell the API the tables and functions are gone.
notify pgrst, 'reload schema';

-- Check: both numbers should be 0.
select
  (select count(*) from information_schema.tables
     where table_schema = 'public'
       and table_name in ('organizations', 'org_members', 'org_invites', 'org_events', 'org_listings',
                          'org_requests', 'org_follows', 'featured_listings', 'org_payments')) as organizer_tables_left,
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and (p.proname like 'org\_%' or p.proname in ('is_org_member', 'my_orgs', 'my_org_invites', 'my_follows',
                                                    'admin_orgs', 'admin_set_plan', 'admin_org_publish_event'))) as organizer_functions_left;
