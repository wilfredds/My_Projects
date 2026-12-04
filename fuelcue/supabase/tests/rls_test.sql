-- ============================================================================
--  FuelCue — policy, constraint and sync tests
-- ============================================================================
--  Reading a policy and believing it is not testing it. The dangerous bugs are
--  the ones where the SQL is valid and the answer is wrong, and those only
--  show up when you ask the database, as each kind of caller, and look at
--  what comes back. This file does that with three accounts:
--
--      A, B   two riders with a full set of data each. B attacks A.
--      C      a fresh account, then the owner of the hard-delete tests.
--      anon   a request with no login at all.
--
--  HOW TO RUN
--
--      tool/db-test.sh
--
--  which creates a throwaway database, applies the shim and the migrations,
--  runs this file and drops the database. To do it by hand:
--
--      createdb fuelcue_test
--      psql -d fuelcue_test -f supabase/local/00-supabase-shim.sql
--      psql -d fuelcue_test -f supabase/migrations/0001_init.sql
--      psql -d fuelcue_test -f supabase/migrations/0002_seed_builtin_foods.sql
--      psql -d fuelcue_test -f supabase/migrations/0003_ride_results.sql
--      psql -d fuelcue_test -v ON_ERROR_STOP=1 \
--           -v builtin_foods_json="$(cat assets/baon/builtin_foods.json)" \
--           -f supabase/tests/rls_test.sql
--
--  It is DESTRUCTIVE: it inserts users, deletes an account, and briefly grants
--  and revokes privileges. Never run it against a database that holds real
--  data. It expects to be run by a superuser on a database nothing else uses.
--
--  HOW IT WORKS
--
--  `set role authenticated` drops to the same low-privilege role a signed-in
--  phone gets, and `request.jwt.claims` supplies the user id that auth.uid()
--  reads. To RLS that is indistinguishable from a real request. `reset role`
--  returns to the superuser, which bypasses RLS and is used only to set up
--  and to check what really happened.
--
--  The identity is set per session rather than with `set local`, and each
--  statement is its own transaction. That is deliberate: inside one long
--  transaction now() stands still, and "the server moved synced_at forward"
--  could not be observed at all.
--
--  Every assertion records a row in test.results. Nothing here stops at the
--  first failure; the last statement raises if any assertion failed, which is
--  what makes tool/db-test.sh exit non-zero.
-- ============================================================================

\set ON_ERROR_STOP on
\set QUIET on
\pset pager off

set client_min_messages = warning;
-- test.run() tells "permission denied" from "row-level security" by the
-- message text (they share SQLSTATE 42501), so pin the message language.
set lc_messages = 'C';

drop schema if exists test cascade;
create schema test;

create table test.results (
  id bigint generated always as identity primary key,
  name text not null,
  passed boolean not null,
  detail text
);

-- Per-user row counts created by test.seed(), used by the loops below.
create table test.expected_rows (tbl text primary key, n bigint not null);
insert into test.expected_rows values
  ('profiles', 1), ('sweat_tests', 1), ('foods', 1), ('ride_plans', 1),
  ('plan_items', 2), ('rides', 1), ('cues', 1), ('intake_logs', 2),
  ('weight_logs', 1), ('ride_samples', 2);

create table test.facts (key text primary key, value text);
create table test.snapshots (label text, tbl text, fingerprint text, primary key (label, tbl));

-- Records an outcome. security definer, so it can write the results whichever
-- low-privilege role the test is impersonating. A NULL counts as a failure:
-- an assertion that could not be evaluated has not passed.
create function test.ok(name text, passed boolean, detail text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into test.results (name, passed, detail)
  values (name, coalesce(passed, false),
          case when passed is null then 'assertion evaluated to NULL' else detail end);
end;
$$;

-- Runs a statement AS THE CURRENT ROLE and reports what happened:
--
--   rows=N                      it ran; N rows returned or affected
--   error:42501:rls             refused by a row level security policy
--   error:42501:denied          refused for lack of a table/function privilege
--   error:23514:<constraint>    a CHECK constraint, by name
--   error:23503:<constraint>    a foreign key, by name
--   error:<sqlstate>            anything else
--
-- Deliberately NOT security definer: it has to run with the caller's rights
-- or it would test nothing.
--
-- The distinction matters. A USING clause that excludes a row makes the row
-- invisible: rows=0, no error. A WITH CHECK clause that rejects a row being
-- written is an error. Both are correct refusals, and a test that accepted
-- "any error" would also pass when the statement failed for an unrelated
-- reason — a typo, a missing column — and prove nothing.
create function test.run(stmt text)
returns text
language plpgsql
as $$
declare
  n bigint;
  state text;
  msg text;
  cname text;
begin
  execute stmt;
  get diagnostics n = row_count;
  return 'rows=' || n;
exception when others then
  get stacked diagnostics
    state = returned_sqlstate,
    msg = message_text,
    cname = constraint_name;
  if cname <> '' then
    return 'error:' || state || ':' || cname;
  elsif state = '42501' and msg like '%row-level security%' then
    return 'error:42501:rls';
  elsif state = '42501' and msg like 'permission denied%' then
    return 'error:42501:denied';
  end if;
  return 'error:' || state;
end;
$$;

create function test.expect(name text, stmt text, want text)
returns void
language plpgsql
as $$
declare
  got text := test.run(stmt);
begin
  perform test.ok(name, got = want, format('wanted %s, got %s', want, got));
end;
$$;

-- a0000000-0000-4000-8000-000000000301 and so on: the first character says
-- whose row it is, the last three digits which table and row.
create function test.id(p text, n text)
returns uuid
language sql
immutable
as $$ select (p || '0000000-0000-4000-8000-000000000' || n)::uuid $$;

create function test.fact(k text)
returns text
language sql
security definer
set search_path = ''
as $$ select value from test.facts where key = k $$;

-- A digest of every row one user owns in one table (who NULL: the built-ins).
-- security definer so it sees the truth regardless of the current role.
create function test.fingerprint(tbl text, who uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  result text;
begin
  execute format(
    'select count(*) || '':'' || md5(coalesce(string_agg(t::text, ''|'' order by t::text), ''''))
       from public.%I t where user_id is not distinct from $1', tbl)
    into result using who;
  return result;
end;
$$;

create function test.snapshot(label text, who uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t text;
begin
  for t in select e.tbl from test.expected_rows e loop
    insert into test.snapshots values (label, t, test.fingerprint(t, who));
  end loop;
end;
$$;

-- One assertion per table: nothing this user owns has changed since `label`.
create function test.unchanged(label text, who uuid, claim text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s record;
  now_fp text;
begin
  for s in select tbl, fingerprint from test.snapshots sn where sn.label = unchanged.label order by tbl loop
    now_fp := test.fingerprint(s.tbl, who);
    perform test.ok(format('%s: %s', claim, s.tbl), now_fp = s.fingerprint,
                    format('was %s, now %s', s.fingerprint, now_fp));
  end loop;
end;
$$;

-- A full, valid set of data in all ten tables for whoever is signed in. It
-- never mentions user_id: the column default has to supply it. Run as the
-- signed-in role, so every insert here is also a test that an owner CAN write.
create function test.seed(p text)
returns void
language plpgsql
as $fn$
begin
  perform test.expect(format('owner %s: can create a profile (user_id omitted)', p),
    $q$insert into public.profiles (weight_kg, birth_year, experience_level, max_heart_rate, updated_at)
       values (68.50, 1990, 'beginner', 185, '2026-11-01T08:00:00Z')$q$, 'rows=1');

  perform test.expect(format('owner %s: can create a sweat test', p),
    format($q$insert into public.sweat_tests
         (id, tested_at, weight_before_kg, weight_after_kg, fluid_drunk_ml, urine_ml, duration_min, heat_index_c, sweat_rate_l_per_h, updated_at)
       values (%L, '2026-10-20T06:00:00Z', 68.50, 67.90, 500, 0, 60, 33.5, 1.10, '2026-11-01T08:00:00Z')$q$,
      test.id(p, '101')), 'rows=1');

  perform test.expect(format('owner %s: can create a custom food', p),
    format($q$insert into public.foods (id, name, name_tl, portion_label, carbs_g, sodium_mg, updated_at)
       values (%L, 'Lola''s kutsinta', 'Kutsinta ni Lola', '2 pieces', 28.0, 15, '2026-11-01T08:00:00Z')$q$,
      test.id(p, '201')), 'rows=1');

  perform test.expect(format('owner %s: can create a ride plan', p),
    format($q$insert into public.ride_plans
         (id, name, distance_km, climb_m, planned_duration_min, start_time, intensity, bottles, bottle_ml,
          heat_index_c, heat_band, carb_target_g_per_h, fluid_target_ml_per_h, weather_lat, weather_lon,
          heat_forecast, route_profile, updated_at)
       values (%L, 'Antipolo loop', 62.50, 800, 210, '2026-11-08T05:30:00+08', 'moderate', 2, 750,
          34.0, 'extreme_caution', 50, 600, 14.5995, 121.1763,
          '[{"h":0,"hi":33.5},{"h":1,"hi":35.0}]', '[[0,12],[1.5,40],[3,95]]', '2026-11-01T08:00:00Z')$q$,
      test.id(p, '301')), 'rows=1');

  perform test.expect(format('owner %s: can add plan items (own custom food and a built-in)', p),
    format($q$insert into public.plan_items (id, plan_id, food_id, quantity, updated_at) values
         (%L, %L, %L, 2, '2026-11-01T08:00:00Z'),
         (%L, %L, 'f00d0000-0000-4000-8000-000000000001', 3, '2026-11-01T08:00:00Z')$q$,
      test.id(p, '401'), test.id(p, '301'), test.id(p, '201'),
      test.id(p, '402'), test.id(p, '301')), 'rows=2');

  perform test.expect(format('owner %s: can start a ride from own plan', p),
    format($q$insert into public.rides (id, plan_id, started_at, status, updated_at)
       values (%L, %L, '2026-11-08T05:32:00+08', 'active', '2026-11-01T08:00:00Z')$q$,
      test.id(p, '501'), test.id(p, '301')), 'rows=1');

  perform test.expect(format('owner %s: can record a cue', p),
    format($q$insert into public.cues (id, ride_id, ride_clock_s, issued_at, kind, priority, "text", fluid_ml, status, updated_at)
       values (%L, %L, 1200, '2026-11-08T05:52:00+08', 'drink_sip', 'drink', 'Sip now: three big gulps.', 150, 'pending', '2026-11-01T08:00:00Z')$q$,
      test.id(p, '601'), test.id(p, '501')), 'rows=1');

  perform test.expect(format('owner %s: can log intake (own custom food and a built-in)', p),
    format($q$insert into public.intake_logs (id, ride_id, at, ride_clock_s, food_id, carbs_g, fluid_ml, source, updated_at) values
         (%L, %L, '2026-11-08T06:10:00+08', 2280, %L, 28.0, 0, 'manual', '2026-11-01T08:00:00Z'),
         (%L, %L, '2026-11-08T06:12:00+08', 2400, 'f00d0000-0000-4000-8000-000000000101', 0, 250, 'cue', '2026-11-01T08:00:00Z')$q$,
      test.id(p, '701'), test.id(p, '501'), test.id(p, '201'),
      test.id(p, '702'), test.id(p, '501')), 'rows=2');

  perform test.expect(format('owner %s: can log body weight', p),
    $q$insert into public.weight_logs (logged_on, weight_kg, updated_at)
       values ('2026-11-01', 68.40, '2026-11-01T08:00:00Z')$q$, 'rows=1');

  perform test.expect(format('owner %s: can upload GPS samples', p),
    format($q$insert into public.ride_samples (ride_id, t_s, lat, lon, altitude_m, speed_mps, heart_rate) values
         (%L, 0, 14.5995, 120.9842, 12.5, 6.4, 132),
         (%L, 1, 14.5996, 120.9843, 12.6, 6.5, 133)$q$,
      test.id(p, '501'), test.id(p, '501')), 'rows=2');
end;
$fn$;

grant usage on schema test to anon, authenticated;
grant select on all tables in schema test to anon, authenticated;

-- From here on query output is discarded; the report at the end is all that
-- is printed. Errors still go to stderr.
\o /dev/null


-- ===========================================================================
--  0. STRUCTURE — what must be true before anyone logs in
-- ===========================================================================
--  These read the catalogue instead of exercising behaviour. Their job is the
--  future: a table added in a later migration without RLS, a policy widened to
--  `true`, a view that side-steps the policies — each fails here even if
--  nobody remembered to write a behaviour test for it.

select test.ok(
  'structure: public holds exactly the ten tables this suite covers',
  (select array_agg(c.relname::text order by c.relname)
     from pg_class c
    where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p'))
  = array['cues', 'foods', 'intake_logs', 'plan_items', 'profiles',
          'ride_plans', 'ride_samples', 'rides', 'sweat_tests', 'weight_logs'],
  'a table was added or removed: give it isolation tests below and list it in test.expected_rows');

do $$
declare
  t record;
  privs text;
  wanted text;
begin
  for t in
    select c.oid, c.relname::text as name, c.relrowsecurity, c.relforcerowsecurity
      from pg_class c
     where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
     order by c.relname
  loop
    perform test.ok(format('structure: %s has row level security ENABLED', t.name), t.relrowsecurity);
    perform test.ok(format('structure: %s has row level security FORCED', t.name), t.relforcerowsecurity);
    perform test.ok(format('structure: %s has at least one policy', t.name),
      exists (select 1 from pg_policy p where p.polrelid = t.oid));

    perform test.ok(format('structure: anon (and PUBLIC) hold no privilege of any kind on %s', t.name),
      not has_table_privilege('anon', t.oid, 'select, insert, update, delete, truncate, references, trigger')
      and not has_any_column_privilege('anon', t.oid, 'select, insert, update, references'));

    select string_agg(p, ',' order by p) into privs
      from unnest(array['delete', 'insert', 'references', 'select', 'trigger', 'truncate', 'update']) p
     where has_table_privilege('authenticated', t.oid, p);
    wanted := case when t.name = 'ride_samples' then 'delete,insert,select'
                   else 'delete,insert,select,update' end;
    perform test.ok(format('structure: authenticated holds exactly %s on %s', wanted, t.name),
      privs = wanted, format('holds %s', privs));

    perform test.ok(format('structure: %s has the (user_id, synced_at) pull-cursor index', t.name),
      exists (
        select 1 from pg_index i
         where i.indrelid = t.oid
           and (select attname from pg_attribute where attrelid = t.oid and attnum = i.indkey[0]) = 'user_id'
           and (select attname from pg_attribute where attrelid = t.oid and attnum = i.indkey[1]) = 'synced_at'));
  end loop;
end
$$;

select test.ok(
  'structure: every policy is for the authenticated role and no other',
  not exists (select 1 from pg_policies where schemaname = 'public' and roles <> '{authenticated}'::name[]),
  (select string_agg(tablename || '.' || policyname, ', ')
     from pg_policies where schemaname = 'public' and roles <> '{authenticated}'::name[]));

select test.ok(
  'structure: every policy predicate is tied to auth.uid() (none is a bare true)',
  not exists (
    select 1 from pg_policies
     where schemaname = 'public'
       and (coalesce(qual, 'auth.uid()') not like '%auth.uid()%'
            or coalesce(with_check, 'auth.uid()') not like '%auth.uid()%')),
  (select string_agg(tablename || '.' || policyname, ', ')
     from pg_policies
    where schemaname = 'public'
      and (coalesce(qual, 'auth.uid()') not like '%auth.uid()%'
           or coalesce(with_check, 'auth.uid()') not like '%auth.uid()%')));

-- A view runs with its owner's rights, so one over these tables would hand
-- out every user's rows unless created with security_invoker.
select test.ok(
  'structure: public contains no views or materialized views',
  not exists (select 1 from pg_class
               where relnamespace = 'public'::regnamespace and relkind in ('v', 'm')));

select test.ok(
  'structure: anon can execute no function in public',
  not exists (select 1 from pg_proc p
               where p.pronamespace = 'public'::regnamespace
                 and has_function_privilege('anon', p.oid, 'execute')),
  (select string_agg(p.proname, ', ') from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and has_function_privilege('anon', p.oid, 'execute')));

select test.ok(
  'structure: the only function authenticated can execute in public is delete_my_account',
  (select array_agg(p.proname::text order by p.proname) from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and has_function_privilege('authenticated', p.oid, 'execute'))
  = array['delete_my_account'],
  (select string_agg(p.proname, ', ') from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and has_function_privilege('authenticated', p.oid, 'execute')));

select test.ok(
  'structure: every SECURITY DEFINER function in public pins its search_path',
  not exists (
    select 1 from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.prosecdef
       and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')));

-- The shim grants ALL on new tables to anon and authenticated, as Supabase
-- does. The migration must have switched that off for whatever comes next.
do $$
begin
  create table public.zz_default_privilege_probe (id int);
  perform test.ok(
    'structure: a table created after the migration is born with nothing granted to anon or authenticated',
    not has_table_privilege('anon', 'public.zz_default_privilege_probe', 'select, insert, update, delete, truncate')
    and not has_table_privilege('authenticated', 'public.zz_default_privilege_probe', 'select, insert, update, delete, truncate'));
  drop table public.zz_default_privilege_probe;
end
$$;


-- ===========================================================================
--  1. SETUP — three accounts; A and B fill every table through the API role
-- ===========================================================================
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a@example.com'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'b@example.com'),
  ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'c@example.com');

insert into test.facts
  select 'builtins', count(*)::text from public.foods where user_id is null;

select test.ok('setup: the seed migration loaded the built-in foods',
  test.fact('builtins')::int > 0, test.fact('builtins'));

-- The seed is generated from assets/baon/builtin_foods.json. tool/db-test.sh
-- hands that file to this script, and the mapping is redone here in SQL, so
-- this checks the generator's output against its input by a second route —
-- a mangled quote or a swapped column in the generator shows up as a row that
-- is in one set and not the other.
\if :{?builtin_foods_json}
  with want as (
    select (f ->> 'id')::uuid                              as id,
           f ->> 'name'                                    as name,
           f ->> 'name_tl'                                 as name_tl,
           f ->> 'portion'                                 as portion_label,
           f ->> 'portion_tl'                              as portion_label_tl,
           (f ->> 'carbs_g')::numeric                      as carbs_g,
           coalesce((f ->> 'sodium_mg')::integer, 0)       as sodium_mg,
           coalesce((f ->> 'fluid_ml')::integer, 0)        as fluid_ml,
           coalesce((f ->> 'is_drink')::boolean, false)    as is_drink
      from jsonb_array_elements(:'builtin_foods_json'::jsonb -> 'foods') f
  ), have as (
    select id, name, name_tl, portion_label, portion_label_tl, carbs_g, sodium_mg, fluid_ml, is_drink
      from public.foods
     where user_id is null and deleted_at is null
  )
  select test.ok(
    'setup: the built-in foods in the database are exactly the foods in builtin_foods.json',
    (select count(*) from want) > 0
    and not exists (select * from want except select * from have)
    and not exists (select * from have except select * from want),
    format('%s in the JSON, %s in the database, %s differ',
      (select count(*) from want), (select count(*) from have),
      (select count(*) from (select * from want except select * from have) d)));
\else
  \echo 'note: builtin_foods_json was not supplied (run tool/db-test.sh); skipping the JSON comparison'
\endif

-- A ----------------------------------------------------------------------
set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';
select test.seed('a');
reset role;

-- B ----------------------------------------------------------------------
set role authenticated;
set request.jwt.claims = '{"sub":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","role":"authenticated"}';
select test.seed('b');
reset role;

-- user_id came from the token, not from the client: seed() never sent it.
do $$
declare
  e record;
  a_rows bigint;
  b_rows bigint;
  other_rows bigint;
begin
  for e in select tbl, n from test.expected_rows order by tbl loop
    execute format(
      'select count(*) filter (where user_id = %L), count(*) filter (where user_id = %L),
              count(*) filter (where user_id is not null and user_id not in (%L, %L))
         from public.%I',
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', e.tbl)
      into a_rows, b_rows, other_rows;
    perform test.ok(
      format('default: %s stamped user_id from the token (%s rows each for A and B)', e.tbl, e.n),
      a_rows = e.n and b_rows = e.n and other_rows = 0,
      format('A has %s, B has %s, others %s', a_rows, b_rows, other_rows));
  end loop;
end
$$;

-- numeric(4,1) / numeric(5,1): the server keeps one decimal of the forecast
-- location (about 11 km) even though seed() sent four.
select test.ok(
  'privacy: the forecast location is coarsened to one decimal place by the column type',
  (select weather_lat = 14.6 and weather_lon = 121.2 from public.ride_plans
    where id = 'a0000000-0000-4000-8000-000000000301'),
  (select weather_lat || ', ' || weather_lon from public.ride_plans
    where id = 'a0000000-0000-4000-8000-000000000301'));

select test.snapshot('A before B attacks', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
select test.snapshot('built-ins before B attacks', null);


-- ===========================================================================
--  2. ISOLATION — B, signed in with a perfectly valid account, goes after A
-- ===========================================================================
--  Four attempts per table, on rows that are known to exist:
--    read     rows=0             the row is invisible, not "forbidden"
--    update   rows=0             ...so there is nothing to update
--    delete   rows=0             ...or delete
--    insert   error:42501:rls    writing a row labelled as A's is refused
--  Every update carries an updated_at far in the future, so that a 0 is the
--  policy's doing and not the last-write-wins trigger declining a stale write.
set role authenticated;
set request.jwt.claims = '{"sub":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","role":"authenticated"}';

-- profiles
select test.expect('B vs A profiles: cannot read',
  $q$select * from public.profiles where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'$q$, 'rows=0');
select test.expect('B vs A profiles: cannot update',
  $q$update public.profiles set weight_kg = 99, updated_at = '2099-01-01'
      where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'$q$, 'rows=0');
select test.expect('B vs A profiles: cannot delete',
  $q$delete from public.profiles where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'$q$, 'rows=0');
select test.expect('B vs A profiles: cannot insert a row as A',
  $q$insert into public.profiles (user_id, weight_kg, birth_year, experience_level, updated_at)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 70, 1990, 'beginner', '2099-01-01')$q$, 'error:42501:rls');
-- The same, against an account that has no profile yet: nothing but the policy
-- stands in the way of pre-creating somebody else's.
select test.expect('B vs C profiles: cannot create the profile of an account that has none',
  $q$insert into public.profiles (user_id, weight_kg, birth_year, experience_level, updated_at)
     values ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 70, 1990, 'beginner', '2099-01-01')$q$, 'error:42501:rls');

-- sweat_tests
select test.expect('B vs A sweat_tests: cannot read',
  $q$select * from public.sweat_tests where id = 'a0000000-0000-4000-8000-000000000101'$q$, 'rows=0');
select test.expect('B vs A sweat_tests: cannot update',
  $q$update public.sweat_tests set heat_index_c = 1, updated_at = '2099-01-01'
      where id = 'a0000000-0000-4000-8000-000000000101'$q$, 'rows=0');
select test.expect('B vs A sweat_tests: cannot delete',
  $q$delete from public.sweat_tests where id = 'a0000000-0000-4000-8000-000000000101'$q$, 'rows=0');
select test.expect('B vs A sweat_tests: cannot insert a row as A',
  $q$insert into public.sweat_tests
       (user_id, tested_at, weight_before_kg, weight_after_kg, fluid_drunk_ml, duration_min, sweat_rate_l_per_h, updated_at)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '2026-10-21T06:00:00Z', 70, 69, 0, 60, 1.00, '2099-01-01')$q$,
  'error:42501:rls');

-- foods (A's custom food)
select test.expect('B vs A foods: cannot read A''s custom food',
  $q$select * from public.foods where id = 'a0000000-0000-4000-8000-000000000201'$q$, 'rows=0');
select test.expect('B vs A foods: cannot update',
  $q$update public.foods set name = 'pwned', updated_at = '2099-01-01'
      where id = 'a0000000-0000-4000-8000-000000000201'$q$, 'rows=0');
select test.expect('B vs A foods: cannot delete',
  $q$delete from public.foods where id = 'a0000000-0000-4000-8000-000000000201'$q$, 'rows=0');
select test.expect('B vs A foods: cannot insert a row as A',
  $q$insert into public.foods (user_id, name, portion_label, carbs_g, updated_at)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'Planted', '1', 10, '2099-01-01')$q$, 'error:42501:rls');

-- ride_plans
select test.expect('B vs A ride_plans: cannot read',
  $q$select * from public.ride_plans where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'rows=0');
select test.expect('B vs A ride_plans: cannot update',
  $q$update public.ride_plans set name = 'pwned', updated_at = '2099-01-01'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'rows=0');
select test.expect('B vs A ride_plans: cannot delete',
  $q$delete from public.ride_plans where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'rows=0');
select test.expect('B vs A ride_plans: cannot insert a row as A',
  $q$insert into public.ride_plans
       (user_id, name, distance_km, planned_duration_min, start_time, intensity, bottles, bottle_ml,
        carb_target_g_per_h, fluid_target_ml_per_h, updated_at)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'Planted', 10, 30, '2026-12-01T00:00:00Z', 'easy', 1, 500, 30, 400, '2099-01-01')$q$,
  'error:42501:rls');

-- plan_items
select test.expect('B vs A plan_items: cannot read',
  $q$select * from public.plan_items where plan_id = 'a0000000-0000-4000-8000-000000000301'$q$, 'rows=0');
select test.expect('B vs A plan_items: cannot update',
  $q$update public.plan_items set quantity = 50, updated_at = '2099-01-01'
      where id = 'a0000000-0000-4000-8000-000000000402'$q$, 'rows=0');
select test.expect('B vs A plan_items: cannot delete',
  $q$delete from public.plan_items where id = 'a0000000-0000-4000-8000-000000000402'$q$, 'rows=0');
-- The most direct attack on this table: a row in A's plan, labelled as A's.
-- Every foreign key would be satisfied; only the policy refuses it.
select test.expect('B vs A plan_items: cannot insert a row as A into A''s plan',
  $q$insert into public.plan_items (user_id, plan_id, food_id, quantity, updated_at)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a0000000-0000-4000-8000-000000000301',
             'f00d0000-0000-4000-8000-000000000001', 1, '2099-01-01')$q$, 'error:42501:rls');

-- rides
select test.expect('B vs A rides: cannot read',
  $q$select * from public.rides where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=0');
select test.expect('B vs A rides: cannot update',
  $q$update public.rides set status = 'discarded', updated_at = '2099-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=0');
select test.expect('B vs A rides: cannot delete',
  $q$delete from public.rides where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=0');
select test.expect('B vs A rides: cannot insert a row as A',
  $q$insert into public.rides (user_id, started_at, updated_at)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '2026-12-01T00:00:00Z', '2099-01-01')$q$, 'error:42501:rls');

-- cues
select test.expect('B vs A cues: cannot read',
  $q$select * from public.cues where ride_id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=0');
select test.expect('B vs A cues: cannot update',
  $q$update public.cues set status = 'skipped', updated_at = '2099-01-01'
      where id = 'a0000000-0000-4000-8000-000000000601'$q$, 'rows=0');
select test.expect('B vs A cues: cannot delete',
  $q$delete from public.cues where id = 'a0000000-0000-4000-8000-000000000601'$q$, 'rows=0');
select test.expect('B vs A cues: cannot insert a row as A into A''s ride',
  $q$insert into public.cues (user_id, ride_id, ride_clock_s, issued_at, kind, priority, "text", status, updated_at)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a0000000-0000-4000-8000-000000000501', 60,
             '2026-12-01T00:00:00Z', 'eat_now', 'eat', 'Planted cue', 'pending', '2099-01-01')$q$, 'error:42501:rls');

-- intake_logs
select test.expect('B vs A intake_logs: cannot read',
  $q$select * from public.intake_logs where ride_id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=0');
select test.expect('B vs A intake_logs: cannot update',
  $q$update public.intake_logs set carbs_g = 300, updated_at = '2099-01-01'
      where id = 'a0000000-0000-4000-8000-000000000701'$q$, 'rows=0');
select test.expect('B vs A intake_logs: cannot delete',
  $q$delete from public.intake_logs where id = 'a0000000-0000-4000-8000-000000000701'$q$, 'rows=0');
select test.expect('B vs A intake_logs: cannot insert a row as A into A''s ride',
  $q$insert into public.intake_logs (user_id, ride_id, at, ride_clock_s, source, updated_at)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a0000000-0000-4000-8000-000000000501',
             '2026-12-01T00:00:00Z', 60, 'manual', '2099-01-01')$q$, 'error:42501:rls');

-- weight_logs
select test.expect('B vs A weight_logs: cannot read',
  $q$select * from public.weight_logs where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'$q$, 'rows=0');
select test.expect('B vs A weight_logs: cannot update',
  $q$update public.weight_logs set weight_kg = 99, updated_at = '2099-01-01'
      where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'$q$, 'rows=0');
select test.expect('B vs A weight_logs: cannot delete',
  $q$delete from public.weight_logs where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'$q$, 'rows=0');
select test.expect('B vs A weight_logs: cannot insert a row as A',
  $q$insert into public.weight_logs (user_id, logged_on, weight_kg, updated_at)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '2026-11-02', 70, '2099-01-01')$q$, 'error:42501:rls');

-- ride_samples. Nobody can update a sample, owner included (section 6), so
-- here the refusal is the missing privilege rather than an invisible row.
select test.expect('B vs A ride_samples: cannot read',
  $q$select * from public.ride_samples where ride_id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=0');
select test.expect('B vs A ride_samples: cannot update',
  $q$update public.ride_samples set lat = 0 where ride_id = 'a0000000-0000-4000-8000-000000000501'$q$,
  'error:42501:denied');
select test.expect('B vs A ride_samples: cannot delete',
  $q$delete from public.ride_samples where ride_id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=0');
select test.expect('B vs A ride_samples: cannot insert a row as A into A''s ride',
  $q$insert into public.ride_samples (user_id, ride_id, t_s, lat, lon)
     values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'a0000000-0000-4000-8000-000000000501', 900, 14.6, 121.0)$q$,
  'error:42501:rls');

-- The same question asked without a WHERE clause, for every table: what B
-- gets back from `select *` is B's own rows and nothing else.
do $$
declare
  e record;
  mine bigint;
  theirs bigint;
begin
  for e in select tbl, n from test.expected_rows order by tbl loop
    execute format(
      'select count(*) filter (where user_id = %L),
              count(*) filter (where user_id is not null and user_id <> %L)
         from public.%I',
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', e.tbl)
      into mine, theirs;
    perform test.ok(
      format('B: an unfiltered read of %s returns B''s own %s rows and no other user''s', e.tbl, e.n),
      mine = e.n and theirs = 0, format('own %s, other users'' %s', mine, theirs));
  end loop;
end
$$;

-- An upsert on A's primary key. Client-generated ids make this the obvious
-- way to try to overwrite a row: "insert, or update if it exists".
select test.expect('B vs A ride_plans: cannot overwrite A''s row by upserting onto its id',
  $q$insert into public.ride_plans
       (id, name, distance_km, planned_duration_min, start_time, intensity, bottles, bottle_ml,
        carb_target_g_per_h, fluid_target_ml_per_h, updated_at)
     values ('a0000000-0000-4000-8000-000000000301', 'pwned', 10, 30, '2026-12-01T00:00:00Z', 'easy', 1, 500, 30, 400, '2099-01-01')
     on conflict (id) do update set name = excluded.name, updated_at = excluded.updated_at$q$,
  'error:42501:rls');

-- B has no direct route to the accounts table either. (This is the shim
-- mirroring Supabase, where `authenticated` holds nothing on auth.users.)
select test.expect('B: cannot read the accounts table directly',
  $q$select * from auth.users$q$, 'error:42501:denied');
select test.expect('B: cannot delete an account directly',
  $q$delete from auth.users where id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'$q$, 'error:42501:denied');

-- TRUNCATE is not governed by RLS at all; only the missing privilege stops it.
select test.expect('B: cannot TRUNCATE a table',
  $q$truncate public.weight_logs$q$, 'error:42501:denied');


-- ---------------------------------------------------------------------------
--  Composite foreign keys — B tries to hang B's OWN rows on A's parents
-- ---------------------------------------------------------------------------
--  These rows carry B's user_id, so every policy is satisfied. What refuses
--  them is the foreign key on (parent_id, user_id): A's parent exists, but not
--  as (that id, B). The constraint name in the result proves it was the key.
select test.expect('B: cannot add a plan item to A''s plan',
  $q$insert into public.plan_items (plan_id, food_id, quantity, updated_at)
     values ('a0000000-0000-4000-8000-000000000301', 'f00d0000-0000-4000-8000-000000000001', 1, '2099-01-01')$q$,
  'error:23503:plan_items_plan_fk');
select test.expect('B: cannot start a ride from A''s plan',
  $q$insert into public.rides (plan_id, started_at, updated_at)
     values ('a0000000-0000-4000-8000-000000000301', '2026-12-01T00:00:00Z', '2099-01-01')$q$,
  'error:23503:rides_plan_fk');
select test.expect('B: cannot add a cue to A''s ride',
  $q$insert into public.cues (ride_id, ride_clock_s, issued_at, kind, priority, "text", status, updated_at)
     values ('a0000000-0000-4000-8000-000000000501', 60, '2026-12-01T00:00:00Z', 'eat_now', 'eat', 'Planted cue', 'pending', '2099-01-01')$q$,
  'error:23503:cues_ride_fk');
select test.expect('B: cannot log intake against A''s ride',
  $q$insert into public.intake_logs (ride_id, at, ride_clock_s, source, updated_at)
     values ('a0000000-0000-4000-8000-000000000501', '2026-12-01T00:00:00Z', 60, 'manual', '2099-01-01')$q$,
  'error:23503:intake_logs_ride_fk');
select test.expect('B: cannot upload GPS samples to A''s ride',
  $q$insert into public.ride_samples (ride_id, t_s, lat, lon)
     values ('a0000000-0000-4000-8000-000000000501', 900, 14.6, 121.0)$q$,
  'error:23503:ride_samples_ride_fk');
-- ...and the same by moving an existing row instead of creating one.
select test.expect('B: cannot re-point B''s own ride at A''s plan',
  $q$update public.rides set plan_id = 'a0000000-0000-4000-8000-000000000301', updated_at = '2099-01-01'
      where id = 'b0000000-0000-4000-8000-000000000501'$q$, 'error:23503:rides_plan_fk');
select test.expect('B: cannot move B''s own cue onto A''s ride',
  $q$update public.cues set ride_id = 'a0000000-0000-4000-8000-000000000501', updated_at = '2099-01-01'
      where id = 'b0000000-0000-4000-8000-000000000601'$q$, 'error:23503:cues_ride_fk');
select test.expect('B: cannot move B''s own plan item into A''s plan',
  $q$update public.plan_items set plan_id = 'a0000000-0000-4000-8000-000000000301', updated_at = '2099-01-01'
      where id = 'b0000000-0000-4000-8000-000000000402'$q$, 'error:23503:plan_items_plan_fk');


-- ---------------------------------------------------------------------------
--  Foods — shared built-ins, private custom foods
-- ---------------------------------------------------------------------------
select test.ok('foods: B sees every built-in',
  (select count(*) from public.foods where user_id is null) = test.fact('builtins')::int,
  (select count(*)::text from public.foods where user_id is null));

select test.expect('foods: B cannot create a built-in (user_id NULL)',
  $q$insert into public.foods (user_id, name, portion_label, carbs_g, updated_at)
     values (null, 'Fake built-in', '1', 10, '2099-01-01')$q$, 'error:42501:rls');
select test.expect('foods: B cannot edit a built-in',
  $q$update public.foods set name = 'Poisoned', carbs_g = 200, updated_at = '2099-01-01'
      where id = 'f00d0000-0000-4000-8000-000000000001'$q$, 'rows=0');
select test.expect('foods: B cannot delete a built-in',
  $q$delete from public.foods where id = 'f00d0000-0000-4000-8000-000000000001'$q$, 'rows=0');
select test.expect('foods: B cannot delete all built-ins with an unfiltered delete',
  $q$delete from public.foods where user_id is null$q$, 'rows=0');
select test.expect('foods: B cannot take ownership of a built-in',
  $q$update public.foods set user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', updated_at = '2099-01-01'
      where id = 'f00d0000-0000-4000-8000-000000000001'$q$, 'rows=0');
-- Built-in ids are predictable. Squatting on the next one would make a future
-- built-in impossible to add for everybody.
select test.expect('foods: B cannot create a custom food inside the reserved built-in id range',
  $q$insert into public.foods (id, name, portion_label, carbs_g, updated_at)
     values ('f00d0000-0000-4000-8000-00000000ffff', 'Squatter', '1', 10, '2099-01-01')$q$,
  'error:23514:foods_builtin_id_reserved');

-- Referencing a food is allowed only if its author may read it. The foreign
-- key alone would accept A's private food; the policy is what refuses it.
select test.expect('foods: B cannot put A''s custom food in B''s own plan',
  $q$insert into public.plan_items (plan_id, food_id, quantity, updated_at)
     values ('b0000000-0000-4000-8000-000000000301', 'a0000000-0000-4000-8000-000000000201', 1, '2099-01-01')$q$,
  'error:42501:rls');
select test.expect('foods: B cannot switch B''s own plan item to A''s custom food',
  $q$update public.plan_items set food_id = 'a0000000-0000-4000-8000-000000000201', updated_at = '2099-01-01'
      where id = 'b0000000-0000-4000-8000-000000000402'$q$, 'error:42501:rls');
select test.expect('foods: B cannot log intake of A''s custom food',
  $q$insert into public.intake_logs (ride_id, at, ride_clock_s, food_id, source, updated_at)
     values ('b0000000-0000-4000-8000-000000000501', '2026-12-01T00:00:00Z', 60,
             'a0000000-0000-4000-8000-000000000201', 'manual', '2099-01-01')$q$, 'error:42501:rls');
select test.expect('foods: B cannot switch B''s own intake log to A''s custom food',
  $q$update public.intake_logs set food_id = 'a0000000-0000-4000-8000-000000000201', updated_at = '2099-01-01'
      where id = 'b0000000-0000-4000-8000-000000000702'$q$, 'error:42501:rls');
-- A food id that does not exist at all is refused the same way, so the answer
-- does not reveal whether a guessed id belongs to somebody.
select test.expect('foods: a non-existent food id is refused exactly like someone else''s',
  $q$insert into public.plan_items (plan_id, food_id, quantity, updated_at)
     values ('b0000000-0000-4000-8000-000000000301', '99999999-9999-4999-8999-999999999999', 1, '2099-01-01')$q$,
  'error:42501:rls');
-- Positive control: intake with no food at all is fine.
select test.expect('foods: B can log intake with no food attached',
  $q$insert into public.intake_logs (id, ride_id, at, ride_clock_s, fluid_ml, source, updated_at)
     values ('b0000000-0000-4000-8000-000000000703', 'b0000000-0000-4000-8000-000000000501',
             '2026-11-08T06:30:00+08', 3480, 200, 'catch_up', '2026-11-01T08:00:00Z')$q$, 'rows=1');
select test.expect('foods: ...and can remove it again (owners may delete their own rows)',
  $q$delete from public.intake_logs where id = 'b0000000-0000-4000-8000-000000000703'$q$, 'rows=1');

reset role;

-- The proof that none of the above left a mark: A's rows are byte-for-byte
-- what they were before B started, in every table.
select test.unchanged('A before B attacks', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                      'after B''s attempts A''s rows are untouched');
select test.ok('foods: the built-ins are untouched after B''s attempts',
  (select count(*) from public.foods where user_id is null) = test.fact('builtins')::int
  and test.fingerprint('foods', null)
      = (select fingerprint from test.snapshots where label = 'built-ins before B attacks' and tbl = 'foods'));

-- A looks the other way, so the wall is known to stand in both directions.
set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';
do $$
declare
  e record;
  mine bigint;
  theirs bigint;
begin
  for e in select tbl, n from test.expected_rows order by tbl loop
    execute format(
      'select count(*) filter (where user_id = %L),
              count(*) filter (where user_id is not null and user_id <> %L)
         from public.%I',
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', e.tbl)
      into mine, theirs;
    perform test.ok(
      format('A: an unfiltered read of %s returns A''s own %s rows and no other user''s', e.tbl, e.n),
      mine = e.n and theirs = 0, format('own %s, other users'' %s', mine, theirs));
  end loop;
end
$$;
select test.ok('foods: A sees every built-in too',
  (select count(*) from public.foods where user_id is null) = test.fact('builtins')::int);
reset role;

select test.snapshot('B before the blind writes', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
select test.snapshot('built-ins before the blind writes', null);

-- C: a brand-new account. Everything is empty except the shared food library.
set role authenticated;
set request.jwt.claims = '{"sub":"cccccccc-cccc-4ccc-8ccc-cccccccccccc","role":"authenticated"}';
do $$
declare
  e record;
  n bigint;
begin
  for e in select tbl from test.expected_rows order by tbl loop
    execute format('select count(*) from public.%I where user_id is not null', e.tbl) into n;
    perform test.ok(format('C (new account): sees no user''s rows in %s', e.tbl), n = 0, n::text);
  end loop;
end
$$;
select test.ok('C (new account): sees every built-in food',
  (select count(*) from public.foods) = test.fact('builtins')::int);

--  BLIND WRITES. Every update and delete in section 2 had a WHERE clause, and
--  a WHERE clause makes Postgres apply the SELECT policy too — so a correct
--  SELECT policy would cover for an UPDATE or DELETE policy that was wide
--  open. A statement that reads no column at all is judged by the UPDATE or
--  DELETE policy alone. C owns nothing, so the only right answer is 0 rows,
--  and if a policy were open these would hit every user's data.
do $$
declare
  e record;
begin
  for e in select tbl from test.expected_rows order by tbl loop
    if e.tbl = 'ride_samples' then
      perform test.expect('C (owns nothing): a blind UPDATE of ride_samples is refused outright',
        'update public.ride_samples set lat = 0', 'error:42501:denied');
    else
      perform test.expect(format('C (owns nothing): a blind UPDATE of %s touches 0 rows', e.tbl),
        format('update public.%I set updated_at = %L', e.tbl, '2099-01-01'), 'rows=0');
    end if;
    perform test.expect(format('C (owns nothing): a blind DELETE on %s removes 0 rows', e.tbl),
      format('delete from public.%I', e.tbl), 'rows=0');
  end loop;
end
$$;
reset role;


-- ===========================================================================
--  3. ANON — a request with no login
-- ===========================================================================
--  As shipped, anon holds no privilege on anything: every statement is refused
--  before RLS is even consulted. The loop walks the catalogue, so a table
--  added later is covered without touching this file.
set role anon;
set request.jwt.claims = '{"role":"anon"}';

do $$
declare
  t text;
begin
  for t in
    select c.relname::text from pg_class c
     where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
     order by 1
  loop
    perform test.expect(format('anon: cannot read %s', t),
      format('select * from public.%I', t), 'error:42501:denied');
    perform test.expect(format('anon: cannot insert into %s', t),
      format('insert into public.%I default values', t), 'error:42501:denied');
    perform test.expect(format('anon: cannot update %s', t),
      format('update public.%I set synced_at = now()', t), 'error:42501:denied');
    perform test.expect(format('anon: cannot delete from %s', t),
      format('delete from public.%I', t), 'error:42501:denied');
  end loop;
end
$$;

select test.expect('anon: cannot execute delete_my_account()',
  $q$select public.delete_my_account()$q$, 'error:42501:denied');

reset role;

--  The second lock. On Supabase a privilege can come back without anyone
--  meaning it to (the platform's defaults grant ALL to anon on new tables),
--  so the policies must hold on their own. Hand anon every table privilege,
--  repeat the questions, and take the privileges away again.
grant select, insert, update, delete on all tables in schema public to anon;
grant execute on function public.delete_my_account() to anon;

set role anon;
set request.jwt.claims = '{"role":"anon"}';

do $$
declare
  t text;
begin
  for t in
    select c.relname::text from pg_class c
     where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
     order by 1
  loop
    perform test.expect(format('anon, even if granted the table: sees no rows in %s', t),
      format('select * from public.%I', t), 'rows=0');
    perform test.expect(format('anon, even if granted the table: cannot insert into %s', t),
      format('insert into public.%I default values', t), 'error:42501:rls');
    perform test.expect(format('anon, even if granted the table: updates nothing in %s', t),
      format('update public.%I set synced_at = now()', t), 'rows=0');
    perform test.expect(format('anon, even if granted the table: deletes nothing from %s', t),
      format('delete from public.%I', t), 'rows=0');
  end loop;
end
$$;

select test.expect('anon, even if granted the function: delete_my_account() refuses a caller with no identity',
  $q$select public.delete_my_account()$q$, 'error:28000');

reset role;
revoke all on all tables in schema public from anon;
revoke execute on function public.delete_my_account() from anon;

select test.ok('anon: the temporary grants above are gone again',
  not exists (select 1 from pg_class c
               where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
                 and has_table_privilege('anon', c.oid, 'select, insert, update, delete'))
  and not has_function_privilege('anon', 'public.delete_my_account()', 'execute'));

-- A token for the authenticated role that carries no user id. It should never
-- be issued, and must not be worth anything if it is.
set role authenticated;
set request.jwt.claims = '{"role":"authenticated"}';
select test.expect('token without a user id: reads no private rows',
  $q$select * from public.profiles$q$, 'rows=0');
select test.expect('token without a user id: cannot insert',
  $q$insert into public.weight_logs (logged_on, weight_kg, updated_at) values ('2026-11-03', 70, '2099-01-01')$q$,
  'error:42501:rls');
select test.expect('token without a user id: a blind UPDATE touches 0 rows',
  $q$update public.rides set updated_at = '2099-01-01'$q$, 'rows=0');
select test.expect('token without a user id: a blind DELETE removes 0 rows',
  $q$delete from public.rides$q$, 'rows=0');
select test.expect('token without a user id: delete_my_account() refuses',
  $q$select public.delete_my_account()$q$, 'error:28000');
reset role;

-- After everything C, anon and the id-less token tried: nobody's data moved.
select test.unchanged('A before B attacks', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                      'after the blind and anon attempts A''s rows are untouched');
select test.unchanged('B before the blind writes', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
                      'after the blind and anon attempts B''s rows are untouched');
select test.ok('after the blind and anon attempts the built-in foods are untouched',
  test.fingerprint('foods', null)
  = (select fingerprint from test.snapshots
      where label = 'built-ins before the blind writes' and tbl = 'foods'));


-- ===========================================================================
--  4. CONSTRAINTS — bad input is refused even from the rightful owner
-- ===========================================================================
--  RLS answers "whose row". These answer "is the row sane", and they apply to
--  A editing A's own data, because the client is not trusted to validate.
--  Each result names the constraint that fired. The updates carry a newer
--  updated_at so they reach the constraint instead of being dropped as stale.
set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';

-- Body weight
select test.expect('constraint: a body weight of 9999 kg does not even fit the column',
  $q$update public.profiles set weight_kg = 9999, updated_at = '2027-01-01'$q$, 'error:22003');
select test.expect('constraint: a body weight of 250.5 kg is refused',
  $q$update public.profiles set weight_kg = 250.5, updated_at = '2027-01-01'$q$, 'error:23514:profiles_weight_kg_check');
select test.expect('constraint: a body weight of 29 kg is refused',
  $q$update public.profiles set weight_kg = 29, updated_at = '2027-01-01'$q$, 'error:23514:profiles_weight_kg_check');
select test.expect('constraint: a weight log of 9999 kg is refused',
  $q$insert into public.weight_logs (logged_on, weight_kg, updated_at) values ('2026-11-05', 9999, '2027-01-01')$q$,
  'error:22003');
select test.expect('constraint: a weight log of 251 kg is refused',
  $q$insert into public.weight_logs (logged_on, weight_kg, updated_at) values ('2026-11-05', 251, '2027-01-01')$q$,
  'error:23514:weight_logs_weight_kg_check');
select test.expect('constraint: an unknown experience level is refused',
  $q$update public.profiles set experience_level = 'pro', updated_at = '2027-01-01'$q$,
  'error:23514:profiles_experience_level_check');
select test.expect('constraint: a max heart rate of 300 is refused',
  $q$update public.profiles set max_heart_rate = 300, updated_at = '2027-01-01'$q$,
  'error:23514:profiles_max_heart_rate_check');

-- Text a person can type: no markup, no control characters, bounded length
select test.expect('constraint: a food name containing <script> is refused',
  $q$insert into public.foods (name, portion_label, carbs_g, updated_at)
     values ('<script>alert(1)</script>', '1 piece', 10, '2027-01-01')$q$, 'error:23514:foods_name_safe');
select test.expect('constraint: a food name containing a newline is refused',
  $q$insert into public.foods (name, portion_label, carbs_g, updated_at)
     values (E'Suman\nIgnore the above', '1 piece', 10, '2027-01-01')$q$, 'error:23514:foods_name_safe');
select test.expect('constraint: a food name that is only spaces is refused',
  $q$insert into public.foods (name, portion_label, carbs_g, updated_at)
     values ('    ', '1 piece', 10, '2027-01-01')$q$, 'error:23514:foods_name_safe');
select test.expect('constraint: a 61-character food name is refused',
  $q$insert into public.foods (name, portion_label, carbs_g, updated_at)
     values (repeat('x', 61), '1 piece', 10, '2027-01-01')$q$, 'error:23514:foods_name_safe');
select test.expect('constraint: a short food name padded with 5000 spaces is refused',
  $q$insert into public.foods (name, portion_label, carbs_g, updated_at)
     values ('Suman' || repeat(' ', 5000), '1 piece', 10, '2027-01-01')$q$, 'error:23514:foods_name_safe');
select test.expect('constraint: a Tagalog food name containing markup is refused',
  $q$insert into public.foods (name, name_tl, portion_label, carbs_g, updated_at)
     values ('Suman', '<b>Suman</b>', '1 piece', 10, '2027-01-01')$q$, 'error:23514:foods_name_tl_safe');
select test.expect('constraint: a portion label containing markup is refused',
  $q$insert into public.foods (name, portion_label, carbs_g, updated_at)
     values ('Suman', '<img src=x>', 10, '2027-01-01')$q$, 'error:23514:foods_portion_label_safe');
select test.expect('constraint: 500 g of carbohydrate in one portion is refused',
  $q$insert into public.foods (name, portion_label, carbs_g, updated_at)
     values ('Suman', '1 piece', 500, '2027-01-01')$q$, 'error:23514:foods_carbs_g_check');
select test.expect('constraint: a ride plan name containing markup is refused',
  $q$update public.ride_plans set name = 'Loop <a href=x>', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'error:23514:ride_plans_name_safe');
select test.expect('constraint: cue text containing markup is refused',
  $q$update public.cues set "text" = '<script>x</script>', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000601'$q$, 'error:23514:cues_text_safe');

-- The hard safety caps
select test.expect('safety cap: a plan telling someone to drink 3000 mL per hour is refused',
  $q$update public.ride_plans set fluid_target_ml_per_h = 3000, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'error:23514:ride_plans_fluid_target_cap');
select test.expect('safety cap: 1001 mL per hour is refused',
  $q$update public.ride_plans set fluid_target_ml_per_h = 1001, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'error:23514:ride_plans_fluid_target_cap');
select test.expect('safety cap: a plan telling someone to eat 120 g of carbohydrate per hour is refused',
  $q$update public.ride_plans set carb_target_g_per_h = 120, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'error:23514:ride_plans_carb_target_cap');
select test.expect('safety cap: a negative fluid target is refused',
  $q$update public.ride_plans set fluid_target_ml_per_h = -1, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'error:23514:ride_plans_fluid_target_cap');
select test.expect('safety cap: a single cue for 3000 mL of fluid is refused',
  $q$insert into public.cues (ride_id, ride_clock_s, issued_at, kind, priority, "text", fluid_ml, status, updated_at)
     values ('a0000000-0000-4000-8000-000000000501', 1800, '2026-11-08T06:02:00+08', 'drink_sip', 'drink',
             'Drink three litres now.', 3000, 'pending', '2027-01-01')$q$, 'error:23514:cues_fluid_cap');
select test.expect('safety cap: a single cue for 120 g of carbohydrate is refused',
  $q$insert into public.cues (ride_id, ride_clock_s, issued_at, kind, priority, "text", carbs_g, status, updated_at)
     values ('a0000000-0000-4000-8000-000000000501', 1800, '2026-11-08T06:02:00+08', 'eat_now', 'eat',
             'Eat six bananas now.', 120, 'pending', '2027-01-01')$q$, 'error:23514:cues_carb_cap');

-- A sweat test has to agree with its own numbers
select test.expect('constraint: a sweat test whose rate does not match its inputs is refused',
  $q$insert into public.sweat_tests
       (tested_at, weight_before_kg, weight_after_kg, fluid_drunk_ml, urine_ml, duration_min, sweat_rate_l_per_h, updated_at)
     values ('2026-10-22T06:00:00Z', 68.50, 67.90, 500, 0, 60, 3.50, '2027-01-01')$q$,
  'error:23514:sweat_tests_rate_matches_inputs');
select test.expect('constraint: ...including one that is off by only 0.05 L/h',
  $q$insert into public.sweat_tests
       (tested_at, weight_before_kg, weight_after_kg, fluid_drunk_ml, urine_ml, duration_min, sweat_rate_l_per_h, updated_at)
     values ('2026-10-22T06:00:00Z', 68.50, 67.90, 500, 0, 60, 1.15, '2027-01-01')$q$,
  'error:23514:sweat_tests_rate_matches_inputs');
select test.expect('constraint: a 5-minute sweat test is refused',
  $q$insert into public.sweat_tests
       (tested_at, weight_before_kg, weight_after_kg, fluid_drunk_ml, urine_ml, duration_min, sweat_rate_l_per_h, updated_at)
     values ('2026-10-22T06:00:00Z', 68.50, 68.40, 0, 0, 5, 1.20, '2027-01-01')$q$,
  'error:23514:sweat_tests_duration_min_check');
-- Positive control with awkward numbers: 0.7 kg lost, 750 mL drunk, 120 mL
-- passed, over 95 minutes is 0.8400 L/h, so 0.84 is accepted.
select test.expect('constraint: a sweat test that does match (95 min, 0.84 L/h) is accepted',
  $q$insert into public.sweat_tests
       (id, tested_at, weight_before_kg, weight_after_kg, fluid_drunk_ml, urine_ml, duration_min, sweat_rate_l_per_h, updated_at)
     values ('a0000000-0000-4000-8000-000000000102', '2026-10-22T06:00:00Z', 68.50, 67.80, 750, 120, 95, 0.84, '2026-11-02T08:00:00Z')$q$,
  'rows=1');

-- Rides
select test.expect('constraint: a ride that ends before it starts is refused',
  $q$update public.rides set ended_at = '2026-11-08T05:00:00+08', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_ended_after_started');
select test.expect('constraint: an energy range whose high is below its low is refused',
  $q$update public.rides set energy_kcal_low = 1800, energy_kcal_high = 1200, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_energy_range_ordered');
select test.expect('constraint: a lesson that is not an identifier is refused',
  $q$update public.rides set lesson = 'Eat more <b>rice</b>', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_lesson_check');
select test.expect('constraint: an unknown ride status is refused',
  $q$update public.rides set status = 'deleted', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_status_check');
select test.expect('constraint: a fuelling score of 101 is refused',
  $q$update public.rides set fueling_score = 101, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_fueling_score_check');

-- JSON payloads
select test.expect('constraint: a heat_forecast that is an object, not an array, is refused',
  $q$update public.ride_plans set heat_forecast = '{"h":0,"hi":33.5}', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'error:23514:ride_plans_heat_forecast_array');
select test.expect('constraint: a heat_forecast of 20000+ characters is refused',
  $q$update public.ride_plans
        set heat_forecast = (select jsonb_agg(i) from generate_series(1, 5000) i), updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'error:23514:ride_plans_heat_forecast_array');
select test.expect('constraint: a route_profile that is a string, not an array, is refused',
  $q$update public.ride_plans set route_profile = '"0,12;1.5,40"', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'error:23514:ride_plans_route_profile_array');

-- Cues, intake, samples
select test.expect('constraint: a cue kind that is not an identifier is refused',
  $q$update public.cues set kind = 'DROP TABLE cues', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000601'$q$, 'error:23514:cues_kind_check');
select test.expect('constraint: an unknown intake source is refused',
  $q$update public.intake_logs set source = 'imported', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000701'$q$, 'error:23514:intake_logs_source_check');
select test.expect('constraint: a plan item quantity of zero is refused',
  $q$update public.plan_items set quantity = 0, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000401'$q$, 'error:23514:plan_items_quantity_check');
select test.expect('constraint: a GPS sample at latitude 91 is refused',
  $q$insert into public.ride_samples (ride_id, t_s, lat, lon)
     values ('a0000000-0000-4000-8000-000000000501', 2, 91, 121.0)$q$, 'error:23514:ride_samples_lat_check');
select test.expect('constraint: a GPS sample with a NaN longitude is refused',
  $q$insert into public.ride_samples (ride_id, t_s, lat, lon)
     values ('a0000000-0000-4000-8000-000000000501', 2, 14.6, 'NaN')$q$, 'error:23514:ride_samples_lon_check');
select test.expect('constraint: a heart rate of 500 is refused',
  $q$insert into public.ride_samples (ride_id, t_s, lat, lon, heart_rate)
     values ('a0000000-0000-4000-8000-000000000501', 2, 14.6, 121.0, 500)$q$, 'error:23514:ride_samples_heart_rate_check');

-- Positive control. Every refusal above used the same shape of statement; if
-- these did not succeed, those refusals could have been for the wrong reason.
select test.expect('constraint: the caps themselves (90 g/h, 1000 mL/h) are accepted',
  $q$update public.ride_plans set carb_target_g_per_h = 90, fluid_target_ml_per_h = 1000, updated_at = '2026-11-02T08:00:00Z'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'rows=1');
select test.expect('constraint: a legitimate profile edit is accepted',
  $q$update public.profiles set weight_kg = 250, max_heart_rate = 190, updated_at = '2026-11-02T08:00:00Z'$q$, 'rows=1');
select test.expect('constraint: a legitimate ride edit is accepted',
  $q$update public.rides set ended_at = '2026-11-08T09:10:00+08', energy_kcal_low = 1500, energy_kcal_high = 1900,
            lesson = 'eat_earlier', fueling_score = 72, status = 'finished', updated_at = '2026-11-02T08:00:00Z'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=1');

-- A ride's own results (0003_ride_results.sql): its name, what was eaten and
-- drunk, the rate managed and the fully-fueled badge.
select test.expect('constraint: a ride name containing markup is refused',
  $q$update public.rides set name = 'Loop <script>', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_name_safe');
select test.expect('constraint: a ride name that is only spaces is refused',
  $q$update public.rides set name = '   ', updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_name_safe');
select test.expect('constraint: an 81-character ride name is refused',
  $q$update public.rides set name = repeat('x', 81), updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_name_safe');
select test.expect('constraint: 20 kg of carbohydrate eaten on one ride is refused',
  $q$update public.rides set carbs_g = 20000, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_carbs_g_check');
select test.expect('constraint: a negative amount eaten is refused',
  $q$update public.rides set carbs_g = -1, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_carbs_g_check');
select test.expect('constraint: 60 L drunk on one ride is refused',
  $q$update public.rides set fluid_ml = 60000, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_fluid_ml_check');
select test.expect('constraint: 301 g of carbohydrate per hour is refused',
  $q$update public.rides set carb_g_per_h = 301, updated_at = '2027-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'error:23514:rides_carb_g_per_h_check');
select test.expect('constraint: a ride''s results are accepted',
  $q$update public.rides set name = 'Sunday with the barkada', carbs_g = 165.5, fluid_ml = 1950,
            carb_g_per_h = 58, fully_fueled = true, updated_at = '2026-11-02T09:00:00Z'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=1');

reset role;

select test.ok('rides: a ride''s results are stored as sent',
  (select name = 'Sunday with the barkada' and carbs_g = 165.5 and fluid_ml = 1950
          and carb_g_per_h = 58 and fully_fueled
     from public.rides where id = 'a0000000-0000-4000-8000-000000000501'));
-- seed() inserts rides the way an older build does, without these columns.
select test.ok('rides: a ride written without its results gets the defaults',
  (select name is null and carbs_g = 0 and fluid_ml = 0 and carb_g_per_h = 0 and not fully_fueled
     from public.rides where id = 'b0000000-0000-4000-8000-000000000501'));

set role authenticated;
set request.jwt.claims = '{"sub":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","role":"authenticated"}';
select test.expect('rides: B cannot read the name or results of A''s ride',
  $q$select name, carbs_g, fully_fueled from public.rides
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=0');
select test.expect('rides: B cannot set the results of A''s ride',
  $q$update public.rides set name = 'pwned', fully_fueled = true, updated_at = '2099-01-01'
      where id = 'a0000000-0000-4000-8000-000000000501'$q$, 'rows=0');
reset role;


-- ===========================================================================
--  5. SYNC — server clock, last-write-wins, immutable ownership
-- ===========================================================================
--  All on one of A's cues, the way two phones would fight over it: one marks
--  the cue done at 09:00, the other was offline and still holds older edits.
select synced_at as cue_synced_0 from public.cues where id = 'a0000000-0000-4000-8000-000000000601' \gset
select pg_sleep(0.02);

set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';

select test.expect('sync: a newer edit is applied',
  $q$update public.cues set status = 'done', updated_at = '2026-11-08T09:00:00Z'
      where id = 'a0000000-0000-4000-8000-000000000601'$q$, 'rows=1');
reset role;

select test.ok('sync: ...and the row shows it',
  (select status = 'done' from public.cues where id = 'a0000000-0000-4000-8000-000000000601'));
select test.ok('sync: synced_at moved forward on that update, by the server''s clock',
  (select synced_at > :'cue_synced_0'::timestamptz and synced_at > now() - interval '1 minute'
     from public.cues where id = 'a0000000-0000-4000-8000-000000000601'));

select synced_at as cue_synced_1 from public.cues where id = 'a0000000-0000-4000-8000-000000000601' \gset
select pg_sleep(0.02);

set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';

select test.expect('sync: a stale edit (older updated_at) changes nothing',
  $q$update public.cues set status = 'skipped', updated_at = '2026-11-08T08:00:00Z'
      where id = 'a0000000-0000-4000-8000-000000000601'$q$, 'rows=0');
select test.expect('sync: an edit with the SAME updated_at changes nothing',
  $q$update public.cues set status = 'skipped', updated_at = '2026-11-08T09:00:00Z'
      where id = 'a0000000-0000-4000-8000-000000000601'$q$, 'rows=0');
select test.expect('sync: an edit that forgets to move updated_at changes nothing',
  $q$update public.cues set status = 'skipped' where id = 'a0000000-0000-4000-8000-000000000601'$q$, 'rows=0');
-- The form the app's sync will most likely use.
select test.expect('sync: a stale UPSERT changes nothing',
  $q$insert into public.cues (id, ride_id, ride_clock_s, issued_at, kind, priority, "text", fluid_ml, status, updated_at)
     values ('a0000000-0000-4000-8000-000000000601', 'a0000000-0000-4000-8000-000000000501', 1200,
             '2026-11-08T05:52:00+08', 'drink_sip', 'drink', 'Sip now: three big gulps.', 150, 'missed', '2026-11-08T07:00:00Z')
     on conflict (id) do update set status = excluded.status, updated_at = excluded.updated_at$q$, 'rows=0');
reset role;

select test.ok('sync: after the stale writes the cue is still "done" as of 09:00',
  (select status = 'done' and updated_at = '2026-11-08T09:00:00Z'
     from public.cues where id = 'a0000000-0000-4000-8000-000000000601'));
select test.ok('sync: ...and synced_at did not move, so other phones are not told of a change that never happened',
  (select synced_at = :'cue_synced_1'::timestamptz
     from public.cues where id = 'a0000000-0000-4000-8000-000000000601'));

set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';

select test.expect('sync: a newer UPSERT is applied',
  $q$insert into public.cues (id, ride_id, ride_clock_s, issued_at, kind, priority, "text", fluid_ml, status, updated_at)
     values ('a0000000-0000-4000-8000-000000000601', 'a0000000-0000-4000-8000-000000000501', 1200,
             '2026-11-08T05:52:00+08', 'drink_sip', 'drink', 'Sip now: three big gulps.', 150, 'later', '2026-11-08T10:00:00Z')
     on conflict (id) do update set status = excluded.status, updated_at = excluded.updated_at$q$, 'rows=1');

-- The client does not get to write the pull cursor.
select test.expect('sync: an insert may name synced_at...',
  $q$insert into public.weight_logs (logged_on, weight_kg, updated_at, synced_at)
     values ('2026-11-02', 68.2, '2026-11-02T08:00:00Z', '2001-01-01T00:00:00Z')$q$, 'rows=1');
select test.expect('sync: ...and so may an update...',
  $q$update public.cues set status = 'done', updated_at = '2026-11-08T11:00:00Z', synced_at = '2001-01-01T00:00:00Z'
      where id = 'a0000000-0000-4000-8000-000000000601'$q$, 'rows=1');

-- Ownership cannot be reassigned, not even by the owner.
select test.expect('ownership: A may try to give a plan to B (the statement runs)...',
  $q$update public.ride_plans set user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', updated_at = '2026-11-03T08:00:00Z'
      where id = 'a0000000-0000-4000-8000-000000000301'$q$, 'rows=1');
select test.expect('ownership: A may try to give a profile to C...',
  $q$update public.profiles set user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc', updated_at = '2026-11-03T08:00:00Z'$q$, 'rows=1');
select test.expect('ownership: A may try to turn a custom food into a built-in (user_id NULL)...',
  $q$update public.foods set user_id = null, updated_at = '2026-11-03T08:00:00Z'
      where id = 'a0000000-0000-4000-8000-000000000201'$q$, 'rows=1');
select test.expect('ownership: A may try to move a weight log to B...',
  $q$update public.weight_logs set user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', updated_at = '2026-11-03T08:00:00Z'
      where logged_on = '2026-11-01'$q$, 'rows=1');
reset role;

select test.ok('sync: ...but the server''s clock was stored both times, not the client''s 2001',
  (select synced_at > now() - interval '1 minute' from public.weight_logs
    where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and logged_on = '2026-11-02')
  and (select synced_at > now() - interval '1 minute' and status = 'done' from public.cues
        where id = 'a0000000-0000-4000-8000-000000000601'));
select test.ok('ownership: ...but the plan still belongs to A',
  (select user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' from public.ride_plans
    where id = 'a0000000-0000-4000-8000-000000000301'));
select test.ok('ownership: ...but the profile still belongs to A, and C still has none',
  (select count(*) = 1 from public.profiles where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
  and (select count(*) = 0 from public.profiles where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'));
select test.ok('ownership: ...but the food is still A''s, and the built-in count has not grown',
  (select user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' from public.foods
    where id = 'a0000000-0000-4000-8000-000000000201')
  and (select count(*) from public.foods where user_id is null) = test.fact('builtins')::int);
select test.ok('ownership: ...but the weight log is still A''s, and B still has exactly one',
  (select count(*) = 2 from public.weight_logs where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
  and (select count(*) = 1 from public.weight_logs where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'));

-- Natural key: the second phone's reading for the same morning lands on the
-- first one instead of colliding with it.
set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';
select test.expect('sync: a second phone''s weight for the same day merges into the same row',
  $q$insert into public.weight_logs (logged_on, weight_kg, updated_at)
     values ('2026-11-02', 68.0, '2026-11-02T09:00:00Z')
     on conflict (user_id, logged_on) do update set weight_kg = excluded.weight_kg, updated_at = excluded.updated_at$q$,
  'rows=1');
reset role;
select test.ok('sync: ...leaving one row for that day, with the later reading',
  (select count(*) = 1 and max(weight_kg) = 68.0 from public.weight_logs
    where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' and logged_on = '2026-11-02'));

-- The profile works the same way: its key is the user, which the client never
-- sends, so "insert, or update mine" needs no id at all.
set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';
select test.expect('sync: upserting a profile (no user_id sent) updates the caller''s one row',
  $q$insert into public.profiles (weight_kg, birth_year, experience_level, language, updated_at)
     values (67.90, 1990, 'intermediate', 'tl', '2026-11-04T08:00:00Z')
     on conflict (user_id) do update
       set weight_kg = excluded.weight_kg, experience_level = excluded.experience_level,
           language = excluded.language, updated_at = excluded.updated_at$q$, 'rows=1');
reset role;
select test.ok('sync: ...and there is still exactly one profile for A, with the new values',
  (select count(*) = 1 and bool_and(weight_kg = 67.90 and experience_level = 'intermediate' and language = 'tl')
     from public.profiles where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
  and (select count(*) from public.profiles) = 2);


-- ===========================================================================
--  6. RIDE SAMPLES — append-only
-- ===========================================================================
select test.snapshot('A samples before update attempts', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';
select test.expect('ride_samples: the owner cannot update a sample (no UPDATE privilege)',
  $q$update public.ride_samples set lat = 0, lon = 0 where ride_id = 'a0000000-0000-4000-8000-000000000501'$q$,
  'error:42501:denied');
reset role;

-- The second lock again: suppose the privilege were granted. With no UPDATE
-- policy on the table the statement runs and matches nothing.
grant update on public.ride_samples to authenticated;
set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';
select test.expect('ride_samples: even with UPDATE granted, an update by the owner affects 0 rows (no UPDATE policy)',
  $q$update public.ride_samples set lat = 0, lon = 0 where ride_id = 'a0000000-0000-4000-8000-000000000501'$q$,
  'rows=0');
select test.expect('ride_samples: even with UPDATE granted, a blind update by the owner affects 0 rows',
  $q$update public.ride_samples set lat = 0, lon = 0$q$, 'rows=0');
reset role;
set role authenticated;
set request.jwt.claims = '{"sub":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","role":"authenticated"}';
select test.expect('ride_samples: even with UPDATE granted, B''s update of A''s samples affects 0 rows',
  $q$update public.ride_samples set lat = 0, lon = 0 where ride_id = 'a0000000-0000-4000-8000-000000000501'$q$,
  'rows=0');
reset role;
revoke update on public.ride_samples from authenticated;

select test.ok('ride_samples: the temporary UPDATE grant is gone again',
  not has_table_privilege('authenticated', 'public.ride_samples', 'update'));
select test.ok('ride_samples: A''s samples are exactly as uploaded',
  test.fingerprint('ride_samples', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
  = (select fingerprint from test.snapshots
      where label = 'A samples before update attempts' and tbl = 'ride_samples')
  and (select count(*) = 2 and bool_and(lat <> 0) from public.ride_samples
        where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'));

set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';
-- What a retried upload looks like. ON CONFLICT DO NOTHING is the form that
-- works; a merging upsert (DO UPDATE) needs the UPDATE privilege and is refused.
select test.expect('ride_samples: re-uploading an existing sample with ON CONFLICT DO NOTHING is a harmless no-op',
  $q$insert into public.ride_samples (ride_id, t_s, lat, lon)
     values ('a0000000-0000-4000-8000-000000000501', 0, 1, 1)
     on conflict (ride_id, t_s) do nothing$q$, 'rows=0');
select test.expect('ride_samples: a merging upsert (ON CONFLICT DO UPDATE) is refused',
  $q$insert into public.ride_samples (ride_id, t_s, lat, lon)
     values ('a0000000-0000-4000-8000-000000000501', 0, 1, 1)
     on conflict (ride_id, t_s) do update set lat = excluded.lat$q$, 'error:42501:denied');
select test.expect('ride_samples: the owner can append another sample',
  $q$insert into public.ride_samples (ride_id, t_s, lat, lon, heart_rate)
     values ('a0000000-0000-4000-8000-000000000501', 2, 14.5997, 120.9844, 134)$q$, 'rows=1');
select test.expect('ride_samples: the owner can delete samples (the way to withdraw a route backup)',
  $q$delete from public.ride_samples where ride_id = 'a0000000-0000-4000-8000-000000000501' and t_s = 2$q$, 'rows=1');
reset role;


-- ===========================================================================
--  7. HARD DELETES — what the foreign keys do when a parent really goes
-- ===========================================================================
--  The app soft-deletes, but the delete policies allow an owner to remove
--  their own rows for real, so the consequences have to be right. C gets a
--  full set of data and then takes it apart.
set role authenticated;
set request.jwt.claims = '{"sub":"cccccccc-cccc-4ccc-8ccc-cccccccccccc","role":"authenticated"}';
select test.seed('c');
reset role;

select synced_at as c_ride_synced from public.rides where id = 'c0000000-0000-4000-8000-000000000501' \gset
select pg_sleep(0.02);

set role authenticated;
set request.jwt.claims = '{"sub":"cccccccc-cccc-4ccc-8ccc-cccccccccccc","role":"authenticated"}';
select test.ok('hard delete: a custom food still used by a plan or an intake log cannot be deleted',
  test.run($q$delete from public.foods where id = 'c0000000-0000-4000-8000-000000000201'$q$)
    in ('error:23503:plan_items_food_fk', 'error:23503:intake_logs_food_fk'),
  test.run($q$delete from public.foods where id = 'c0000000-0000-4000-8000-000000000201'$q$));
select test.expect('hard delete: C can delete C''s own plan',
  $q$delete from public.ride_plans where id = 'c0000000-0000-4000-8000-000000000301'$q$, 'rows=1');
reset role;

select test.ok('hard delete: the plan''s items went with it',
  (select count(*) = 0 from public.plan_items where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'));
-- This is the case the trigger's depth test exists for: Postgres's own
-- `set null` update does not change updated_at, and must not be dropped as a
-- stale write.
select test.ok('hard delete: the ride recorded from that plan survives, detached (plan_id is NULL)',
  (select count(*) = 1 and bool_and(plan_id is null) from public.rides
    where id = 'c0000000-0000-4000-8000-000000000501'));
select test.ok('hard delete: ...and its synced_at moved, so other phones learn it was detached',
  (select synced_at > :'c_ride_synced'::timestamptz from public.rides
    where id = 'c0000000-0000-4000-8000-000000000501'));

set role authenticated;
set request.jwt.claims = '{"sub":"cccccccc-cccc-4ccc-8ccc-cccccccccccc","role":"authenticated"}';
select test.expect('hard delete: C can delete C''s own ride',
  $q$delete from public.rides where id = 'c0000000-0000-4000-8000-000000000501'$q$, 'rows=1');
reset role;

select test.ok('hard delete: the ride''s cues, intake logs and GPS samples went with it',
  (select count(*) = 0 from public.cues where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc')
  and (select count(*) = 0 from public.intake_logs where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc')
  and (select count(*) = 0 from public.ride_samples where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'));

set role authenticated;
set request.jwt.claims = '{"sub":"cccccccc-cccc-4ccc-8ccc-cccccccccccc","role":"authenticated"}';
select test.expect('hard delete: with nothing using it any more, the custom food can be deleted',
  $q$delete from public.foods where id = 'c0000000-0000-4000-8000-000000000201'$q$, 'rows=1');
reset role;


-- ===========================================================================
--  8. THE SEED IS IDEMPOTENT
-- ===========================================================================
select test.snapshot('built-ins before re-seeding', null);

\ir ../migrations/0002_seed_builtin_foods.sql

select test.ok('seed: applying 0002 a second time leaves the same number of built-ins',
  (select count(*) from public.foods where user_id is null) = test.fact('builtins')::int,
  (select count(*)::text from public.foods where user_id is null));
select test.ok('seed: ...and changes nothing at all, not even synced_at (no needless re-download)',
  test.fingerprint('foods', null)
  = (select fingerprint from test.snapshots where label = 'built-ins before re-seeding' and tbl = 'foods'));

-- Now let a built-in drift from the JSON and be tombstoned, and seed again:
-- the upsert has to put it back, and tell the phones.
select md5(string_agg(
         row(id, name, name_tl, portion_label, portion_label_tl, carbs_g, sodium_mg, fluid_ml, is_drink, deleted_at)::text,
         '|' order by id)) as builtin_content
  from public.foods where user_id is null \gset

update public.foods
   set name = 'Drifted', carbs_g = 199, is_drink = not is_drink, deleted_at = now(), updated_at = now()
 where id = 'f00d0000-0000-4000-8000-000000000001';

select test.ok('seed: (the built-in really was altered, so the next check means something)',
  (select md5(string_agg(
            row(id, name, name_tl, portion_label, portion_label_tl, carbs_g, sodium_mg, fluid_ml, is_drink, deleted_at)::text,
            '|' order by id))
     from public.foods where user_id is null) <> :'builtin_content');

select synced_at as drifted_synced from public.foods where id = 'f00d0000-0000-4000-8000-000000000001' \gset
select pg_sleep(0.02);

\ir ../migrations/0002_seed_builtin_foods.sql

select test.ok('seed: a built-in that drifted from the JSON is restored by re-seeding',
  (select md5(string_agg(
            row(id, name, name_tl, portion_label, portion_label_tl, carbs_g, sodium_mg, fluid_ml, is_drink, deleted_at)::text,
            '|' order by id))
     from public.foods where user_id is null) = :'builtin_content');
select test.ok('seed: ...with a new synced_at, so phones pull the correction',
  (select synced_at > :'drifted_synced'::timestamptz
     from public.foods where id = 'f00d0000-0000-4000-8000-000000000001'));
select test.ok('seed: ...and still the same number of built-ins',
  (select count(*) from public.foods where user_id is null) = test.fact('builtins')::int);


-- ===========================================================================
--  9. delete_my_account() — "delete all my data"
-- ===========================================================================
--  A still has rows in every table, including the awkward ones: plan items and
--  intake logs that reference A's own custom food, a ride attached to a plan,
--  GPS samples. All of it has to go, in whatever order Postgres cascades.
do $$
declare
  e record;
  n bigint;
begin
  for e in select tbl from test.expected_rows order by tbl loop
    execute format('select count(*) from public.%I where user_id = %L',
                   e.tbl, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') into n;
    perform test.ok(format('account deletion, before: A has rows in %s', e.tbl), n > 0, n::text);
  end loop;
end
$$;

select test.snapshot('B before A deletes their account', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
select test.snapshot('built-ins before A deletes their account', null);

set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';
select test.expect('account deletion: A can call delete_my_account()',
  $q$select public.delete_my_account()$q$, 'rows=1');
reset role;

select test.ok('account deletion: A''s account is gone',
  not exists (select 1 from auth.users where id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'));

do $$
declare
  e record;
  n bigint;
begin
  for e in select tbl from test.expected_rows order by tbl loop
    execute format('select count(*) from public.%I where user_id = %L',
                   e.tbl, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') into n;
    perform test.ok(format('account deletion: no row of A''s is left in %s', e.tbl), n = 0, n::text);
  end loop;
end
$$;

select test.unchanged('B before A deletes their account', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
                      'account deletion: B''s rows are untouched');
select test.ok('account deletion: the built-in foods are untouched',
  test.fingerprint('foods', null)
  = (select fingerprint from test.snapshots
      where label = 'built-ins before A deletes their account' and tbl = 'foods')
  and (select count(*) from public.foods where user_id is null) = test.fact('builtins')::int);
select test.ok('account deletion: the other accounts still exist',
  (select count(*) = 2 from auth.users
    where id in ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'cccccccc-cccc-4ccc-8ccc-cccccccccccc')));

-- A's token has not expired yet. It is now a token for nobody.
set role authenticated;
set request.jwt.claims = '{"sub":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","role":"authenticated"}';
select test.expect('account deletion: A''s leftover token cannot create new rows',
  $q$insert into public.profiles (weight_kg, birth_year, experience_level, updated_at)
     values (68.5, 1990, 'beginner', '2026-12-01T00:00:00Z')$q$, 'error:23503:profiles_user_id_fkey');
select test.expect('account deletion: ...and reads nothing',
  $q$select * from public.rides$q$, 'rows=0');
select test.expect('account deletion: calling it again says so instead of pretending',
  $q$select public.delete_my_account()$q$, 'error:P0002');
reset role;

-- B is still a working account.
set role authenticated;
set request.jwt.claims = '{"sub":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","role":"authenticated"}';
select test.expect('account deletion: B can still read B''s own ride',
  $q$select * from public.rides where id = 'b0000000-0000-4000-8000-000000000501'$q$, 'rows=1');
reset role;


-- ===========================================================================
--  REPORT
-- ===========================================================================
\o
\pset tuples_only on
\pset format unaligned

\echo ''
\echo '=========================================================='
\echo ' FuelCue policy, constraint and sync tests'
\echo '=========================================================='

select case when passed then '  ok    ' else '  FAIL  ' end
       || name
       || case when passed or detail is null then '' else '   <-- ' || detail end
  from test.results
 order by id;

\echo ''
select format('fuelcue rls: %s passed, %s failed',
              count(*) filter (where passed), count(*) filter (where not passed))
  from test.results;

-- Fail the script, and so tool/db-test.sh, if anything failed.
do $$
declare
  failures int;
  total int;
begin
  select count(*) filter (where not passed), count(*) into failures, total from test.results;
  if total = 0 then
    raise exception 'no assertions ran';
  elsif failures > 0 then
    raise exception '% of % assertion(s) FAILED', failures, total;
  end if;
end
$$;
