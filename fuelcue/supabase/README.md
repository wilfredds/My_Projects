# FuelCue — database

The Supabase (Postgres) side of FuelCue. The phone keeps its own SQLite
database and syncs here when it is online. What is stored — body weight, heart
rate, sweat rate and, only if the rider opts in, GPS traces — is sensitive
personal information under the Philippine Data Privacy Act, so the schema is
written on the assumption that **the client is not trusted**: every rule that
matters is enforced in the database and proven by a test.

## What is here

| File | What it is |
|---|---|
| `migrations/0001_init.sql` | Ten tables, their CHECK constraints, the sync triggers, Row Level Security, grants, and `delete_my_account()`. |
| `migrations/0002_seed_builtin_foods.sql` | The built-in food library. **Generated** — do not edit; see [Changing the built-in foods](#changing-the-built-in-foods). |
| `migrations/0003_ride_results.sql` | A ride's name, carbohydrate eaten, fluid drunk, rate managed and fully-fueled badge, so a restored phone has them. Apply it **before** shipping a build that syncs them: that build sends these columns with every ride and reads them back on every pull. |
| `tests/rls_test.sql` | The policy, constraint and sync tests. Plain SQL run by `psql`. Not pgTAP — do not run it with `supabase test db`. |
| `local/00-supabase-shim.sql` | Stands in for Supabase's `auth` schema, `auth.uid()`, roles and default privileges on a plain Postgres. **Testing only. Never run it on Supabase.** |
| `../tool/db-test.sh` | Creates a throwaway database, applies shim → migrations → tests, drops it. |
| `../tool/gen_food_seed.py` | Writes `0002` from `../assets/baon/builtin_foods.json`. |

## What the schema guarantees

- **Row Level Security on every table, enabled and forced.** Every policy is
  `to authenticated` with `user_id = auth.uid()`. `anon` has no policy and no
  privilege on anything.
- **`user_id` is never taken from the client.** The column default stamps it
  from the token, RLS refuses any other value, and a trigger refuses to change
  it afterwards.
- **A row cannot be attached to someone else's ride or plan.** Children
  reference `(parent_id, user_id)` together.
- **Built-in foods** (`foods.user_id IS NULL`) are readable by every signed-in
  rider and writable by nobody. A row may only reference a food its author can
  see.
- **Bad input is refused even from the owner**: ranges, enums, "no `<`, `>` or
  control characters" on typed text, and the engine's hard caps (90 g
  carbohydrate and 1000 mL fluid per hour) repeated as constraints.
  The app mirrors every one of these CHECKs in `lib/data/server_rules.dart`
  and `test/data/server_rules_test.dart` reads every migration and fails if
  the two differ, so **changing a CHECK means changing that file too** (and the
  form limits in `Limits`, `lib/data/repository.dart`, if they would then
  accept more than the server).
- **`delete_my_account()`** removes the caller's account and every row they
  own. It is the "delete all my data" control in the privacy notice.

### What the app's sync code can rely on

- `synced_at` is always the server's clock; whatever the client sends is
  overwritten. Pull with `synced_at > <last cursor>`.
- An UPDATE (or upsert) whose `updated_at` is **not strictly newer** than the
  stored one is skipped silently: no error, zero rows returned. Every edit
  must move `updated_at` forward.
- `profiles` upserts on `user_id`, `weight_logs` on `(user_id, logged_on)`;
  neither needs `user_id` in the payload.
- `ride_samples` is append-only: insert, or upsert with *ignore duplicates*
  (`ON CONFLICT DO NOTHING`). A merging upsert is refused, because
  `authenticated` has no UPDATE privilege on that table.
- Typed text must fit its cap **as sent** (trim it first); the cap is on the
  stored length, not the trimmed one.
- A sweat test whose stored rate is not `((before − after) + (drunk − urine)/1000) / (minutes/60)`
  to within 0.01 L/h is refused — including one whose honest result is
  negative or above 5.
- After `delete_my_account()` the session token still exists until it expires
  but can no longer write anything. Sign out straight away.

## Applying to a real Supabase project

Apply every file in `migrations/`, in filename order: `0001_init.sql`,
`0002_seed_builtin_foods.sql`, then `0003_ride_results.sql` (and any later
one). **Not** the shim. `0003` must be on the project **before** this version
of the app ships: every ride it syncs carries `0003`'s columns, and without
them the server refuses the rides, and every sync stops there: nothing after
the rides is sent and nothing is fetched until `0003` is applied.

- **SQL editor:** paste and run each file, in order.
- **CLI:** from `fuelcue/`, `supabase link --project-ref <ref>` and then
  `supabase db push`. (This needs a `supabase/config.toml`, which `supabase init`
  creates; it is not part of this change.)

They all run as Supabase's `postgres` role, which must bypass RLS for the seed to
be able to insert built-in rows. If it could not, `0002` fails loudly with
`new row violates row-level security policy for table "foods"` rather than
half-applying.

Two things the migration changes that outlive it:

- It revokes Supabase's default grants on **future** tables, sequences and
  functions in `public` from `anon` and `authenticated`. A table added later —
  by a migration or in the dashboard — is invisible to the app until it is
  granted explicitly. That is intended.
- It leaves `service_role` alone. That role bypasses RLS by design.

After applying, this should return **no rows** (run it in the SQL editor):

```sql
select c.relname, c.relrowsecurity as rls, c.relforcerowsecurity as forced,
       has_table_privilege('anon', c.oid, 'select, insert, update, delete, truncate') as anon_can
  from pg_class c
 where c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
   and (not c.relrowsecurity or not c.relforcerowsecurity
        or has_table_privilege('anon', c.oid, 'select, insert, update, delete, truncate'));
```

Then sign in on two test accounts from the app and confirm by hand that
neither can see the other's rides. The automated tests below cannot run
against a hosted project.

## Running the tests

```bash
fuelcue/tool/db-test.sh
```

It needs `psql` and a **local or CI** Postgres 15+ on which it can create a
database as a superuser. It does not need a Supabase project. The server comes
from `TEST_DATABASE_URL`, else `DATABASE_URL` (only the host, port and
credentials are used; the database it names is never touched), else the usual
`PGHOST` / `PGPORT` / `PGUSER` / `PGPASSWORD`. The last line is either

```
PASS  fuelcue rls: <n> passed, 0 failed
```

or `FAIL …` with a non-zero exit status. The script refuses any host other
than localhost unless `FUELCUE_TEST_ALLOW_REMOTE=1`, and the shim leaves the
roles `anon`, `authenticated` and `service_role` behind on the server (roles
are cluster-wide; these cannot log in).

In GitHub Actions, with a `postgres:16` service published on port 5432:

```yaml
- name: Food seed is in sync with the JSON
  run: python3 fuelcue/tool/gen_food_seed.py --check
- name: Database policy and constraint tests
  run: fuelcue/tool/db-test.sh
  env:
    PGHOST: localhost
    PGPORT: 5432
    PGUSER: postgres
    PGPASSWORD: postgres
```

When you add a table, the suite fails until the table has RLS enabled and
forced, a policy, no `anon` privilege, and an entry in the test's table list —
which is the point.

## Changing the built-in foods

Edit `assets/baon/builtin_foods.json`, then:

```bash
python3 fuelcue/tool/gen_food_seed.py          # rewrites 0002
python3 fuelcue/tool/gen_food_seed.py --check  # what CI runs; exit 1 if stale
```

Ids must stay in the reserved `f00d0000-…` range; the database stops users
creating foods there so that a new built-in can always be added. The seed is
idempotent, so on a project where `0002` has already been applied, run the
regenerated file again (or copy it into a new numbered migration). A food
removed from the JSON is *not* removed from the database; retire it with a
`deleted_at` tombstone in its own migration.

## Auth settings to set in the dashboard

None of this lives in SQL, and none of it is tested here. Menu names move;
check each one in your project.

- **Email OTP, no passwords.** Enable the Email provider and keep *Confirm
  email* on. The app only ever calls `signInWithOtp` and `verifyOTP`. Put
  `{{ .Token }}` in the Magic Link email template (and in Confirm signup,
  which a brand-new address may be sent instead) so the mail carries a
  6-digit code a phone can type, not a link. Keep the OTP expiry short (10
  minutes is plenty). The Email provider also accepts password sign-ups on the
  API whether or not the app uses them; *Confirm email* is what keeps such an
  account from being used without access to the mailbox.
- **Turn off what is not used:** phone sign-in, every social provider, and
  above all **anonymous sign-ins** — an anonymous user is `authenticated` as
  far as these policies are concerned.
- **Conservative rate limits** (Authentication → Rate Limits): emails sent per
  hour, OTP/token verifications, and sign-ups and sign-ins per IP. Start low
  and raise only when real users hit them. Keep the minimum interval between
  OTP emails to the same address at 60 seconds or more. Consider CAPTCHA on
  sign-in if the OTP endpoint is abused. Production needs your own SMTP; the
  built-in sender is for testing.
- **Sessions:** keep refresh-token rotation and reuse detection on; keep the
  access-token lifetime at the default hour or shorter.
- **Keys.** Only the **anon (publishable) key** ships in the app. It is not a
  secret: everything above assumes an attacker has it. The **service-role
  key bypasses every policy in this directory** and must never leave a server
  — not in the app, not in the repository, not in CI logs. FuelCue's client
  needs it for nothing.
- **Data API:** expose only the `public` schema.

## What is NOT covered

Tested here means: run against local PostgreSQL 16 with the shim, by
`tool/db-test.sh`. Everything below is outside that.

- **Nothing has been run against a real Supabase project.** Not verified:
  real JWT verification and expiry; that `postgres` there bypasses RLS and may
  delete from `auth.users` (both are relied on, both are standard); that
  deleting a real `auth.users` row cascades cleanly through Supabase's own
  auth tables; that `supabase db push` accepts these file names.
- **The API layer.** The tests speak SQL as the `authenticated` role. The
  exact statements PostgREST generates for the app's upserts are not
  exercised.
- **Auth:** OTP delivery, rate limits, CAPTCHA, whether password sign-up can
  be fully disabled, account-recovery flows.
- **Abuse by a legitimate user against their own quota.** There is no
  per-user row limit; a signed-in account can fill its own tables.
- **A phone with its clock set in the future** can give its own rows an
  `updated_at` that later, correct edits will never beat. Only that user's
  data is affected.
- **Pull-cursor race.** `synced_at` is the start time of the writing
  transaction, so two overlapping writes can commit out of order. Pull with a
  few seconds of overlap rather than strictly after the cursor.
- **Text rule.** `[<>[:cntrl:]]` blocks markup and ASCII control characters.
  It does not block invisible or bidirectional Unicode characters. Render user
  text as text, never as HTML.
- **`ride_samples.altitude_m`** has no bound in the spec, so `NaN` and
  `Infinity` are storable (by the owner, in their own data).
- **JSON columns** are checked for "is an array" and size only, not for the
  shape of the elements.
- **Consent** (`consent_version`, `consented_at`) is recorded but not
  enforced: the database does not refuse data from a profile without it.
- **Backups.** `delete_my_account()` deletes live rows. Copies in Supabase's
  backups persist until those expire; the privacy notice should say so.
- **`service_role`** bypasses all of this. Server-side code using it must do
  its own checks — in particular it must never point one user's row at
  another user's custom food, which would also block that user's account
  deletion.
- Realtime, Storage and Edge Functions are not used and not configured.
