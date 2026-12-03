-- ============================================================================
--  Supabase shim — FOR LOCAL AND CI TESTING ONLY. Never run this on Supabase.
-- ============================================================================
--  Supabase ships an `auth` schema, an `auth.uid()` function, the roles
--  `anon` / `authenticated` / `service_role`, and a set of default privileges
--  out of the box. A plain Postgres has none of them, so the migrations cannot
--  even parse without this file.
--
--  It recreates just enough of that surface to run the real migrations and the
--  policy tests (supabase/tests/rls_test.sql) against a throwaway database.
--  tool/db-test.sh applies it; nothing else should.
--
--  WHAT IS FAITHFUL
--
--  * auth.uid() is the same expression Supabase uses: it reads the `sub` claim
--    of `request.jwt.claims`. A policy only ever sees the uuid that comes back,
--    so to RLS a hand-set claim and a verified JWT are indistinguishable.
--  * The default privileges at the bottom. On Supabase every new table and
--    function in `public` is born with ALL granted to anon and authenticated.
--    Reproducing that here is what makes the migration's REVOKEs testable: a
--    shim without it would hide a forgotten revoke, because locally the grant
--    would never have existed in the first place.
--  * `authenticated` is NOT given SELECT on auth.users, as on Supabase. The
--    schema must work without it (foreign-key checks run as the table owner).
--
--  WHAT IS NOT
--
--  * JWT verification, token expiry, the auth server and its rate limits do
--    not exist here. The tests set the claim by hand.
--  * The real auth.users has dozens of columns and its own cascades into
--    auth.identities, auth.sessions and so on. Only `id` matters to us.
--  * The roles are cluster-wide, so they outlive the throwaway database. They
--    cannot log in and own nothing.
-- ============================================================================

create schema if not exists auth;

-- Only the column our foreign keys reference, plus an email so test rows are
-- readable. Everything else in the real table belongs to Supabase Auth.
create table if not exists auth.users (
  id uuid primary key,
  email text unique,
  created_at timestamptz not null default now()
);

-- Same body as Supabase's own auth.uid(). The nullif(..., '') wrappers matter:
-- a request with no JWT leaves the setting either absent or an empty string,
-- and ''::jsonb is a hard error rather than a null. Logged out must mean NULL.
create or replace function auth.uid()
returns uuid
language sql
stable
as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim.sub', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')
  )::uuid;
$$;

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon nologin noinherit;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin noinherit;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    -- The service role bypasses RLS entirely. That is exactly why its key must
    -- never be shipped inside the app.
    create role service_role nologin noinherit bypassrls;
  end if;
end
$$;

grant usage on schema public to anon, authenticated, service_role;
grant usage on schema auth to anon, authenticated, service_role;

-- Supabase's defaults for objects created in `public` by the migration role.
-- Deliberately generous, because that is what the real platform does and the
-- migration has to be proven safe starting from there.
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
