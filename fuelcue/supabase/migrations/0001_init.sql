-- ============================================================================
--  FuelCue — migration 0001: schema, constraints, sync triggers, RLS, grants
-- ============================================================================
--  FuelCue keeps a rider's data in SQLite on the phone and syncs it here when
--  there is a connection. What it stores — body weight, heart rate, sweat
--  rate, and optionally GPS traces — is sensitive personal information under
--  the Philippine Data Privacy Act, so this file is written on one assumption:
--
--      THE CLIENT IS NOT TRUSTED.
--
--  The app ships the public anon key. Anyone can pull it out of the APK and
--  talk to this database directly with a valid login of their own. So every
--  rule that matters is enforced here, not in Dart:
--
--    * WHO may touch a row     -> Row Level Security, `user_id = auth.uid()`,
--                                 enabled AND forced on every table.
--    * WHOSE parent a row hangs -> composite foreign keys (parent_id, user_id),
--      under                      so a row can never be attached to somebody
--                                 else's ride or plan.
--    * WHAT a row may contain  -> CHECK constraints: ranges, enums, safety
--                                 caps, and "no markup, no control characters"
--                                 on anything a person can type.
--    * WHEN a row was last     -> `synced_at`, written by a trigger and never
--      changed                    by the client.
--
--  Requires Postgres 15+ (`on delete set null (column)`). Runs on Supabase as
--  is, and on plain Postgres after supabase/local/00-supabase-shim.sql.
--  supabase/tests/rls_test.sql proves the rules below with a second account;
--  run it with tool/db-test.sh before trusting any change to this file.
--
--  COLUMNS EVERY SYNCED TABLE SHARES
--
--    id          Generated on the phone, offline. The default only exists so
--                rows can be created by hand.
--    user_id     `default auth.uid()`: the client never sends it. RLS refuses
--                any other value and the trigger refuses to change it.
--    updated_at  CLIENT time of the last edit. Used for last-write-wins.
--    deleted_at  Soft-delete tombstone. The app does not hard-delete, because
--                a row that simply vanished cannot be synced to other phones.
--    synced_at   SERVER time of the last accepted write. This is the pull
--                cursor ("give me everything since X"), and it has to come
--                from the server: a phone with a wrong clock would otherwise
--                hide its own changes from every other device.
-- ============================================================================


-- ---------------------------------------------------------------------------
--  Sync trigger
-- ---------------------------------------------------------------------------
--  One function for every table that has `updated_at`. It runs BEFORE the RLS
--  WITH CHECK and the constraints, so the row they judge is the row that will
--  actually be stored.
--
--  search_path is pinned to nothing so that no object a caller might create
--  can be picked up by name from inside the function.
create or replace function public.stamp_synced_row()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    -- Ownership is immutable. RLS would already reject a row re-labelled to
    -- another user, but pinning it here means there is no value of user_id an
    -- UPDATE can write at all — including NULL, which would otherwise turn a
    -- custom food into a "built-in" visible to everyone.
    new.user_id := old.user_id;

    -- Last write wins, judged by the client's edit time. A phone that was
    -- offline for a week must not clobber an edit made yesterday on another
    -- device, so a write that is not strictly newer is dropped: RETURN NULL
    -- skips the row without raising, and the caller sees "0 rows updated".
    --
    -- The depth test exempts updates issued by Postgres itself. The only one
    -- in this schema is `on delete set null (plan_id)` on rides: it changes
    -- plan_id and nothing else, so updated_at is equal and the rule above
    -- would cancel it — leaving a ride pointing at a plan that no longer
    -- exists. Client statements arrive at depth 1; referential actions run
    -- from inside a system trigger, at depth 2 or more.
    if pg_trigger_depth() = 1 and new.updated_at <= old.updated_at then
      return null;
    end if;
  end if;

  -- Always the server's clock, whatever the client put in the column.
  new.synced_at := now();
  return new;
end;
$$;

--  ride_samples has no updated_at (it is append-only), so it gets the same
--  stamping without the last-write-wins rule.
create or replace function public.stamp_synced_sample()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    new.user_id := old.user_id;
  end if;
  new.synced_at := now();
  return new;
end;
$$;


-- ---------------------------------------------------------------------------
--  profiles — one row per rider: body weight, birth year, settings, consent
-- ---------------------------------------------------------------------------
--  The primary key IS the user id, so "one profile per account" is a property
--  of the table rather than something the app has to remember. Weight and
--  birth year are personal data; the policy is the plain owner-only rule.
create table public.profiles (
  user_id uuid primary key default auth.uid()
    references auth.users (id) on delete cascade,
  weight_kg numeric(5,2) not null check (weight_kg between 30 and 250),
  birth_year smallint not null check (birth_year between 1900 and 2100),
  experience_level text not null check (experience_level in ('beginner', 'intermediate')),
  max_heart_rate smallint check (max_heart_rate between 100 and 230),
  units text not null default 'metric' check (units in ('metric', 'imperial')),
  language text not null default 'en' check (language in ('en', 'tl')),
  high_carb_enabled boolean not null default false,
  cue_confirmation text not null default 'assume_done'
    check (cue_confirmation in ('assume_done', 'tap_required')),
  -- Opt-in for uploading raw GPS (ride_samples). Off unless the rider asks.
  route_backup boolean not null default false,
  -- Which version of the privacy notice was accepted, and when: the record
  -- that consent was given, kept beside the data it covers.
  consent_version smallint,
  consented_at timestamptz,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default now()
);

create index profiles_user_synced_idx on public.profiles (user_id, synced_at);

create trigger profiles_sync
  before insert or update on public.profiles
  for each row execute function public.stamp_synced_row();


-- ---------------------------------------------------------------------------
--  sweat_tests — weigh-before / weigh-after tests that personalise fluid needs
-- ---------------------------------------------------------------------------
--  Body-weight data, so owner-only. The stored rate drives how much the app
--  tells someone to drink, which is why the database re-derives it instead of
--  believing the number it was handed.
create table public.sweat_tests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  tested_at timestamptz not null,
  weight_before_kg numeric(5,2) not null check (weight_before_kg between 30 and 250),
  weight_after_kg numeric(5,2) not null check (weight_after_kg between 30 and 250),
  fluid_drunk_ml integer not null check (fluid_drunk_ml between 0 and 5000),
  urine_ml integer not null default 0 check (urine_ml between 0 and 3000),
  duration_min integer not null check (duration_min between 20 and 360),
  heat_index_c numeric(4,1) check (heat_index_c between -10 and 70),
  sweat_rate_l_per_h numeric(4,2) not null check (sweat_rate_l_per_h between 0 and 5),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  -- A tampered client could send honest-looking inputs with an inflated rate
  -- and so push its own fluid targets up. The rate has to agree with the
  -- inputs it claims to come from, to within rounding (0.01 L/h).
  -- nullif() only keeps a zero duration from raising "division by zero"
  -- before the range check above gets to reject it properly.
  constraint sweat_tests_rate_matches_inputs check (
    abs(
      sweat_rate_l_per_h
      - ((weight_before_kg - weight_after_kg) + (fluid_drunk_ml - urine_ml) / 1000.0)
        / (nullif(duration_min, 0) / 60.0)
    ) <= 0.01
  )
);

create index sweat_tests_user_synced_idx on public.sweat_tests (user_id, synced_at);

create trigger sweat_tests_sync
  before insert or update on public.sweat_tests
  for each row execute function public.stamp_synced_row();


-- ---------------------------------------------------------------------------
--  foods — the "baon" library: built-in foods plus each rider's own
-- ---------------------------------------------------------------------------
--  The one table that is not purely private. A row with user_id NULL is a
--  built-in: every signed-in rider may read it and nobody may write it. The
--  policies get that from SQL's own rules — `user_id = auth.uid()` is never
--  true for a NULL user_id, so the write policies cannot match a built-in and
--  cannot admit a new one. Built-ins are inserted only by migration 0002,
--  which runs as the database owner and bypasses RLS.
--
--  These are the only free-text columns shared in any sense, and the names end
--  up rendered on a phone, hence the "no markup, no control characters" rule.
--  A NULL in an optional column leaves its check unknown, which Postgres
--  treats as satisfied.
create table public.foods (
  id uuid primary key default gen_random_uuid(),
  -- Nullable on purpose: NULL means built-in. See above.
  user_id uuid default auth.uid()
    references auth.users (id) on delete cascade,
  name text not null,
  name_tl text,
  portion_label text not null,
  portion_label_tl text,
  carbs_g numeric(5,1) not null check (carbs_g between 0 and 200),
  sodium_mg integer not null default 0 check (sodium_mg between 0 and 5000),
  fluid_ml integer not null default 0 check (fluid_ml between 0 and 2000),
  is_drink boolean not null default false,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  -- The cap is on the stored length, not the trimmed one: capping only
  -- btrim(name) would let a name carry megabytes of trailing spaces.
  constraint foods_name_safe check (
    char_length(name) <= 60
    and char_length(btrim(name)) >= 1
    and name !~ '[<>[:cntrl:]]'
  ),
  constraint foods_name_tl_safe check (
    char_length(name_tl) <= 60
    and char_length(btrim(name_tl)) >= 1
    and name_tl !~ '[<>[:cntrl:]]'
  ),
  constraint foods_portion_label_safe check (
    char_length(portion_label) <= 40
    and char_length(btrim(portion_label)) >= 1
    and portion_label !~ '[<>[:cntrl:]]'
  ),
  constraint foods_portion_label_tl_safe check (
    char_length(portion_label_tl) <= 40
    and char_length(btrim(portion_label_tl)) >= 1
    and portion_label_tl !~ '[<>[:cntrl:]]'
  ),
  -- Built-in ids are fixed and predictable (f00d0000-…). Without this, any
  -- rider could create a custom food on the id of a built-in that a future
  -- seed is about to add, and that built-in would then be missing for
  -- everyone. Random client ids never start with this prefix.
  constraint foods_builtin_id_reserved check (
    user_id is null or id::text not like 'f00d0000-%'
  )
);

create index foods_user_synced_idx on public.foods (user_id, synced_at);

create trigger foods_sync
  before insert or update on public.foods
  for each row execute function public.stamp_synced_row();


-- ---------------------------------------------------------------------------
--  ride_plans — a planned ride and the fuelling targets worked out for it
-- ---------------------------------------------------------------------------
--  Owner-only. `unique (id, user_id)` looks redundant next to the primary key;
--  it exists so child tables can point at (id, user_id) together. That
--  composite reference is what makes it impossible to attach a row to another
--  rider's plan — see plan_items and rides.
create table public.ride_plans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  name text not null,
  distance_km numeric(6,2) not null check (distance_km > 0 and distance_km <= 600),
  climb_m integer not null default 0 check (climb_m between 0 and 15000),
  planned_duration_min integer not null check (planned_duration_min between 10 and 1440),
  start_time timestamptz not null,
  intensity text not null check (intensity in ('easy', 'moderate', 'hard')),
  bottles smallint not null check (bottles between 0 and 10),
  bottle_ml integer not null check (bottle_ml between 250 and 1500),
  heat_index_c numeric(4,1) check (heat_index_c between -10 and 70),
  heat_band text check (
    heat_band in ('none', 'caution', 'extreme_caution', 'danger', 'extreme_danger')
  ),
  carb_target_g_per_h smallint not null,
  fluid_target_ml_per_h integer not null,
  -- One decimal place on purpose: about 11 km. Enough to fetch a forecast,
  -- not enough to locate a home. The column type does the rounding, so a
  -- precise coordinate is coarsened here even if a client sends one.
  weather_lat numeric(4,1) check (weather_lat between -90 and 90),
  weather_lon numeric(5,1) check (weather_lon between -180 and 180),
  heat_forecast jsonb,
  route_profile jsonb,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  constraint ride_plans_id_user_key unique (id, user_id),
  constraint ride_plans_name_safe check (
    char_length(name) <= 80
    and char_length(btrim(name)) >= 1
    and name !~ '[<>[:cntrl:]]'
  ),
  -- HARD SAFETY CAPS, mirrored from the engine. 90 g of carbohydrate and
  -- 1000 mL of fluid per hour are the most the app will ever advise; above
  -- that the advice itself becomes the hazard (gut distress, and with fluid,
  -- hyponatraemia). They are repeated here so that a modified client, or a
  -- bug in the engine, still cannot store a plan telling someone to drink
  -- three litres an hour. Do not raise them here without raising them there.
  constraint ride_plans_carb_target_cap check (carb_target_g_per_h between 0 and 90),
  constraint ride_plans_fluid_target_cap check (fluid_target_ml_per_h between 0 and 1000),
  -- Both are lists by contract, and both are size-capped: jsonb would
  -- otherwise accept a document of any shape up to a gigabyte.
  constraint ride_plans_heat_forecast_array check (
    jsonb_typeof(heat_forecast) = 'array' and char_length(heat_forecast::text) < 20000
  ),
  constraint ride_plans_route_profile_array check (
    jsonb_typeof(route_profile) = 'array' and char_length(route_profile::text) < 200000
  )
);

create index ride_plans_user_synced_idx on public.ride_plans (user_id, synced_at);

create trigger ride_plans_sync
  before insert or update on public.ride_plans
  for each row execute function public.stamp_synced_row();


-- ---------------------------------------------------------------------------
--  plan_items — what the rider intends to carry on a planned ride
-- ---------------------------------------------------------------------------
--  Two references, guarded two different ways.
--
--  plan_id: a composite foreign key. RLS alone only checks that the new row
--  carries the caller's own user_id; it says nothing about whose plan the row
--  points at. Including user_id in the key means the plan must belong to the
--  same user as the item, enforced by the database rather than by a policy.
--
--  food_id: cannot use the same trick, because a built-in food has user_id
--  NULL and would never match. The policy does that half instead (see below).
--  The plain foreign key still stops a food being hard-deleted while a plan
--  uses it.
create table public.plan_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  plan_id uuid not null,
  food_id uuid not null,
  quantity numeric(4,1) not null check (quantity > 0 and quantity <= 50),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  constraint plan_items_plan_fk foreign key (plan_id, user_id)
    references public.ride_plans (id, user_id) on delete cascade,
  constraint plan_items_food_fk foreign key (food_id)
    references public.foods (id)
);

create index plan_items_user_synced_idx on public.plan_items (user_id, synced_at);
-- Foreign-key columns are indexed so that deleting a plan, a food or a whole
-- account does not scan the table once per deleted parent row.
create index plan_items_plan_idx on public.plan_items (plan_id);
create index plan_items_food_idx on public.plan_items (food_id);

create trigger plan_items_sync
  before insert or update on public.plan_items
  for each row execute function public.stamp_synced_row();


-- ---------------------------------------------------------------------------
--  rides — a recorded ride: totals, targets, and how the fuelling went
-- ---------------------------------------------------------------------------
--  Owner-only. A ride may have been started from a plan; the composite key
--  again guarantees it is the rider's own plan. Deleting the plan detaches the
--  ride (plan_id -> NULL) rather than deleting the ride: the record of what
--  happened outlives the plan for it. Only plan_id is nulled — user_id is the
--  other half of the key and must never be.
create table public.rides (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  plan_id uuid,
  started_at timestamptz not null,
  ended_at timestamptz,
  moving_seconds integer not null default 0 check (moving_seconds between 0 and 172800),
  distance_km numeric(6,2) not null default 0 check (distance_km between 0 and 1000),
  climb_m integer not null default 0 check (climb_m between 0 and 20000),
  energy_kcal_low integer check (energy_kcal_low between 0 and 30000),
  energy_kcal_high integer check (energy_kcal_high between 0 and 40000),
  carb_target_g integer not null default 0 check (carb_target_g between 0 and 2200),
  fluid_target_ml integer not null default 0 check (fluid_target_ml between 0 and 24000),
  fueling_score smallint check (fueling_score between 0 and 100),
  heat_band text check (
    heat_band in ('none', 'caution', 'extreme_caution', 'danger', 'extreme_danger')
  ),
  ran_out_of_energy boolean,
  stomach_trouble boolean,
  -- A key into the app's own lesson texts, never prose from the user, so it is
  -- held to an identifier shape rather than the free-text rule.
  lesson text check (lesson ~ '^[a-z_]{1,40}$'),
  status text not null default 'active' check (status in ('active', 'finished', 'discarded')),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  constraint rides_id_user_key unique (id, user_id),
  constraint rides_plan_fk foreign key (plan_id, user_id)
    references public.ride_plans (id, user_id) on delete set null (plan_id),
  constraint rides_ended_after_started check (ended_at >= started_at),
  constraint rides_energy_range_ordered check (energy_kcal_high >= energy_kcal_low)
);

create index rides_user_synced_idx on public.rides (user_id, synced_at);
create index rides_plan_idx on public.rides (plan_id);

create trigger rides_sync
  before insert or update on public.rides
  for each row execute function public.stamp_synced_row();


-- ---------------------------------------------------------------------------
--  cues — every prompt the app gave during a ride, and what became of it
-- ---------------------------------------------------------------------------
--  Owner-only, and tied to the rider's own ride by the composite key. The
--  per-cue amounts carry the same hard caps as the hourly targets: a single
--  cue can never ask for more than the most the app may advise in an hour.
create table public.cues (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  ride_id uuid not null,
  ride_clock_s integer not null check (ride_clock_s between 0 and 172800),
  issued_at timestamptz not null,
  kind text not null check (kind ~ '^[a-z_]{1,32}$'),
  priority text not null check (priority in ('heat', 'drink', 'eat', 'info')),
  "text" text not null,
  carbs_g numeric(4,1) not null default 0,
  fluid_ml integer not null default 0,
  status text not null check (status in ('pending', 'done', 'later', 'skipped', 'missed')),
  -- True when the app assumed the cue was followed because the rider did not
  -- say otherwise (profiles.cue_confirmation = 'assume_done').
  assumed boolean not null default false,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  constraint cues_ride_fk foreign key (ride_id, user_id)
    references public.rides (id, user_id) on delete cascade,
  constraint cues_text_safe check (
    char_length("text") <= 300
    and char_length(btrim("text")) >= 1
    and "text" !~ '[<>[:cntrl:]]'
  ),
  -- HARD SAFETY CAPS, mirrored from the engine. See ride_plans.
  constraint cues_carb_cap check (carbs_g between 0 and 90),
  constraint cues_fluid_cap check (fluid_ml between 0 and 1000)
);

create index cues_user_synced_idx on public.cues (user_id, synced_at);
create index cues_ride_idx on public.cues (ride_id);

create trigger cues_sync
  before insert or update on public.cues
  for each row execute function public.stamp_synced_row();


-- ---------------------------------------------------------------------------
--  intake_logs — what the rider actually ate and drank during a ride
-- ---------------------------------------------------------------------------
--  Owner-only; composite key to the rider's own ride. food_id is optional (a
--  quick "250 mL of water" has no food row) and follows the same rule as
--  plan_items when present. The bounds are looser than the cue caps because
--  this records what a person really did, not what the app advised.
create table public.intake_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  ride_id uuid not null,
  at timestamptz not null,
  ride_clock_s integer not null check (ride_clock_s between 0 and 172800),
  food_id uuid,
  carbs_g numeric(5,1) not null default 0 check (carbs_g between 0 and 300),
  fluid_ml integer not null default 0 check (fluid_ml between 0 and 3000),
  sodium_mg integer not null default 0 check (sodium_mg between 0 and 10000),
  source text not null check (source in ('cue', 'manual', 'catch_up')),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  constraint intake_logs_ride_fk foreign key (ride_id, user_id)
    references public.rides (id, user_id) on delete cascade,
  constraint intake_logs_food_fk foreign key (food_id)
    references public.foods (id)
);

create index intake_logs_user_synced_idx on public.intake_logs (user_id, synced_at);
create index intake_logs_ride_idx on public.intake_logs (ride_id);
create index intake_logs_food_idx on public.intake_logs (food_id);

create trigger intake_logs_sync
  before insert or update on public.intake_logs
  for each row execute function public.stamp_synced_row();


-- ---------------------------------------------------------------------------
--  weight_logs — one body-weight reading per rider per day
-- ---------------------------------------------------------------------------
--  Owner-only. The key is the natural one, (user, day), instead of a client
--  uuid: two phones that each log this morning's weight while offline would
--  otherwise create two rows for the same day. With this key the second
--  upload lands on the first and last-write-wins settles it.
create table public.weight_logs (
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  logged_on date not null,
  weight_kg numeric(5,2) not null check (weight_kg between 30 and 250),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default now(),
  primary key (user_id, logged_on)
);

create index weight_logs_user_synced_idx on public.weight_logs (user_id, synced_at);

create trigger weight_logs_sync
  before insert or update on public.weight_logs
  for each row execute function public.stamp_synced_row();


-- ---------------------------------------------------------------------------
--  ride_samples — raw GPS and heart-rate samples, one per second of a ride
-- ---------------------------------------------------------------------------
--  The most sensitive table here: a precise track of where a person was.
--  Nothing is uploaded unless the rider opts in (profiles.route_backup).
--
--  Append-only. A sample is a measurement and has no later version, so there
--  is no updated_at, no tombstone, and no way to change one: no UPDATE policy
--  and no UPDATE privilege. Rows can be inserted, read back, and deleted —
--  deleting being the control the rider needs if they change their mind.
create table public.ride_samples (
  ride_id uuid not null,
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  t_s integer not null check (t_s between 0 and 172800),
  lat double precision not null check (lat between -90 and 90),
  lon double precision not null check (lon between -180 and 180),
  altitude_m real,
  speed_mps real check (speed_mps between 0 and 40),
  heart_rate smallint check (heart_rate between 30 and 240),
  synced_at timestamptz not null default now(),
  primary key (ride_id, t_s),
  constraint ride_samples_ride_fk foreign key (ride_id, user_id)
    references public.rides (id, user_id) on delete cascade
);

create index ride_samples_user_synced_idx on public.ride_samples (user_id, synced_at);

create trigger ride_samples_sync
  before insert or update on public.ride_samples
  for each row execute function public.stamp_synced_sample();


-- ===========================================================================
--  ROW LEVEL SECURITY
-- ===========================================================================
--  ENABLE turns policies on. FORCE applies them to the table owner as well,
--  so a function or view that runs with the owner's rights does not quietly
--  step around them. (A superuser, or a role with BYPASSRLS such as Supabase's
--  `postgres` and `service_role`, still bypasses RLS; that is how migrations
--  and the dashboard work.)
--
--  Every policy is `to authenticated`. With RLS on and no policy for a role,
--  the answer is "no rows", so `anon` — a request with no login — gets nothing
--  from any table even if a privilege were granted to it by mistake.
--
--  `(select auth.uid())` rather than a bare `auth.uid()`: the subselect is
--  evaluated once per statement instead of once per row. Same result.
--
--  USING decides which existing rows a statement may see or touch.
--  WITH CHECK decides which rows it may leave behind. UPDATE needs both, or a
--  user could take a row they own and hand it to someone else.

alter table public.profiles     enable row level security;
alter table public.profiles     force  row level security;
alter table public.sweat_tests  enable row level security;
alter table public.sweat_tests  force  row level security;
alter table public.foods        enable row level security;
alter table public.foods        force  row level security;
alter table public.ride_plans   enable row level security;
alter table public.ride_plans   force  row level security;
alter table public.plan_items   enable row level security;
alter table public.plan_items   force  row level security;
alter table public.rides        enable row level security;
alter table public.rides        force  row level security;
alter table public.cues         enable row level security;
alter table public.cues         force  row level security;
alter table public.intake_logs  enable row level security;
alter table public.intake_logs  force  row level security;
alter table public.weight_logs  enable row level security;
alter table public.weight_logs  force  row level security;
alter table public.ride_samples enable row level security;
alter table public.ride_samples force  row level security;

-- profiles ------------------------------------------------------------------
create policy profiles_select_own on public.profiles
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy profiles_insert_own on public.profiles
  for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy profiles_delete_own on public.profiles
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- sweat_tests ---------------------------------------------------------------
create policy sweat_tests_select_own on public.sweat_tests
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy sweat_tests_insert_own on public.sweat_tests
  for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy sweat_tests_update_own on public.sweat_tests
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy sweat_tests_delete_own on public.sweat_tests
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- foods ---------------------------------------------------------------------
--  Reading is the only place a NULL user_id is admitted. The three write
--  policies use the plain owner rule, which a built-in can never satisfy:
--  nobody can create one (WITH CHECK fails on NULL), edit one or delete one
--  (USING fails on NULL).
create policy foods_select_builtin_or_own on public.foods
  for select to authenticated
  using (user_id is null or user_id = (select auth.uid()));
create policy foods_insert_own on public.foods
  for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy foods_update_own on public.foods
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy foods_delete_own on public.foods
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- ride_plans ----------------------------------------------------------------
create policy ride_plans_select_own on public.ride_plans
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy ride_plans_insert_own on public.ride_plans
  for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy ride_plans_update_own on public.ride_plans
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy ride_plans_delete_own on public.ride_plans
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- plan_items ----------------------------------------------------------------
--  The extra EXISTS is the food half of the ownership rule. The foreign key
--  on food_id is checked with the table owner's rights, so on its own it
--  would accept ANY food id — including another rider's private food, which
--  would confirm that the id exists and tie the two accounts together. A row
--  may only reference a food its author is allowed to read: a built-in, or
--  their own.
create policy plan_items_select_own on public.plan_items
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy plan_items_insert_own on public.plan_items
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.foods f
      where f.id = plan_items.food_id
        and (f.user_id is null or f.user_id = (select auth.uid()))
    )
  );
create policy plan_items_update_own on public.plan_items
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.foods f
      where f.id = plan_items.food_id
        and (f.user_id is null or f.user_id = (select auth.uid()))
    )
  );
create policy plan_items_delete_own on public.plan_items
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- rides ---------------------------------------------------------------------
create policy rides_select_own on public.rides
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy rides_insert_own on public.rides
  for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy rides_update_own on public.rides
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy rides_delete_own on public.rides
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- cues ----------------------------------------------------------------------
create policy cues_select_own on public.cues
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy cues_insert_own on public.cues
  for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy cues_update_own on public.cues
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy cues_delete_own on public.cues
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- intake_logs ---------------------------------------------------------------
--  Same food rule as plan_items, applied only when a food is named.
create policy intake_logs_select_own on public.intake_logs
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy intake_logs_insert_own on public.intake_logs
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and (
      food_id is null
      or exists (
        select 1 from public.foods f
        where f.id = intake_logs.food_id
          and (f.user_id is null or f.user_id = (select auth.uid()))
      )
    )
  );
create policy intake_logs_update_own on public.intake_logs
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and (
      food_id is null
      or exists (
        select 1 from public.foods f
        where f.id = intake_logs.food_id
          and (f.user_id is null or f.user_id = (select auth.uid()))
      )
    )
  );
create policy intake_logs_delete_own on public.intake_logs
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- weight_logs ---------------------------------------------------------------
create policy weight_logs_select_own on public.weight_logs
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy weight_logs_insert_own on public.weight_logs
  for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy weight_logs_update_own on public.weight_logs
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy weight_logs_delete_own on public.weight_logs
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- ride_samples --------------------------------------------------------------
--  Three policies, not four. The missing UPDATE policy is the point: with RLS
--  on, an action with no policy matches no rows.
create policy ride_samples_select_own on public.ride_samples
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy ride_samples_insert_own on public.ride_samples
  for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy ride_samples_delete_own on public.ride_samples
  for delete to authenticated
  using (user_id = (select auth.uid()));


-- ===========================================================================
--  PRIVILEGES
-- ===========================================================================
--  RLS decides which ROWS; privileges decide which TABLES and which actions.
--  They are separate locks and both are set, so that a mistake in one is not
--  a breach.
--
--  Supabase grants ALL on every new table in `public` to anon and
--  authenticated by default — including TRUNCATE, which RLS does not govern.
--  So: take everything away first, then hand back exactly what the app uses.
--  `anon` gets nothing at all. Before sign-in the app only talks to the auth
--  endpoints, never to these tables.
--
--  service_role is left as Supabase sets it. It bypasses RLS by design and is
--  for trusted server-side code only; FuelCue's app never holds its key.

revoke all on table
  public.profiles, public.sweat_tests, public.foods, public.ride_plans,
  public.plan_items, public.rides, public.cues, public.intake_logs,
  public.weight_logs, public.ride_samples
from public, anon, authenticated;

grant select, insert, update, delete on table
  public.profiles, public.sweat_tests, public.foods, public.ride_plans,
  public.plan_items, public.rides, public.cues, public.intake_logs,
  public.weight_logs
to authenticated;

-- No UPDATE: append-only. See the table.
grant select, insert, delete on table public.ride_samples to authenticated;

-- Trigger functions are run by the trigger machinery, which does not consult
-- EXECUTE. Nobody needs to call them, so nobody may.
revoke all on function public.stamp_synced_row() from public, anon, authenticated;
revoke all on function public.stamp_synced_sample() from public, anon, authenticated;

-- And the same for whatever a later migration adds: nothing is exposed to the
-- API roles until a migration says so explicitly. (The built-in EXECUTE that
-- PUBLIC gets on every new function cannot be removed per schema; each
-- function has to revoke it itself, as above and below.)
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke all on functions from anon, authenticated;


-- ===========================================================================
--  delete_my_account() — "delete all my data"
-- ===========================================================================
--  The control the privacy notice promises: one call removes the account and
--  everything attached to it. Every table above references auth.users with
--  ON DELETE CASCADE, so deleting that one row empties all ten.
--
--  Why SECURITY DEFINER: an app user has no rights on auth.users, and should
--  not. The function borrows its owner's rights for exactly one statement.
--
--  Why that is safe:
--    * It takes no arguments. The only id it can delete is auth.uid(), which
--      comes from the caller's verified token. There is no input through which
--      one user could name another.
--    * search_path is empty and every name is schema-qualified, so nothing a
--      caller creates can be substituted for auth.users or auth.uid().
--    * EXECUTE is revoked from PUBLIC and anon. If it is reached without an
--      identity anyway (say, by service_role), it raises instead of running a
--      delete whose WHERE clause compares against NULL.
--
--  The caller's token stays valid until it expires, but it is then a token for
--  a user that no longer exists: every table's foreign key to auth.users
--  refuses new rows for it. The app should sign out right after calling this.
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'delete_my_account: not signed in'
      using errcode = '28000';
  end if;

  delete from auth.users where id = me;

  -- A privacy control must never report success when nothing was deleted.
  -- If the row is already gone, or the owner of this function has somehow
  -- lost the right to see it, say so rather than return quietly.
  if not found then
    raise exception 'delete_my_account: no account was deleted'
      using errcode = 'P0002';
  end if;
end;
$$;

comment on function public.delete_my_account() is
  'Deletes the calling user''s account and, by ON DELETE CASCADE, every row they own. '
  'Takes no arguments and can only ever act on auth.uid(). '
  'This is the "delete all my data" control described in the privacy notice.';

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
