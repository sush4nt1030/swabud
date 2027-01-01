-- SWABUD: add the "jobs" category (Jobs & Traineeships) to the live database.
-- Run this once in Supabase (SQL Editor, New query, paste, Run). It is safe to run again.
-- It only widens the allowed category values; no rows are changed or removed.
-- Without it, the site still shows the jobs listed in the code, but the admin panel, the demand
-- form and the Passport cannot save an entry with the category "jobs".

do $$
declare
  t text;
  r record;
  allowed text;
begin
  foreach t in array array['public.opportunities', 'public.demand_requests', 'public.passport_entries'] loop
    if to_regclass(t) is null then
      continue; -- this table isn't set up in this project, so there is nothing to change
    end if;

    -- drop the old category check, whatever Postgres named it
    for r in
      select c.conname
      from pg_constraint c
      where c.contype = 'c'
        and c.conrelid = to_regclass(t)
        and pg_get_constraintdef(c.oid) ilike '%category%internships%'
    loop
      execute format('alter table %s drop constraint %I', t, r.conname);
    end loop;

    allowed := '''hackathons'', ''ctf'', ''internships'', ''jobs'', ''scholarships'', ''events'', ''courses'', ''volunteering'', ''programs''';
    if t = 'public.passport_entries' then
      allowed := allowed || ', ''other''';
    end if;

    execute format('alter table %s add constraint %I check (category in (%s))',
                   t, split_part(t, '.', 2) || '_category_check', allowed);
  end loop;
end $$;
