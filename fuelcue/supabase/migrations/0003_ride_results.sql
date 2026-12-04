-- ============================================================================
--  FuelCue — migration 0003: a ride's own results travel with it
-- ============================================================================
--  0001 kept a ride's name and what the rider actually ate and drank on the
--  phone only, as if they were the engine's working state. They are the
--  ride's review, though: a ride restored on a new phone showed "0 g of
--  180 g" eaten, lost its name and its fully-fueled badge, and broke the
--  streak and the 90 g/h unlock, which are worked out from these columns.
--
--  The columns get defaults, so a phone on an older build, which does not send
--  them, still writes valid rows, and an UPDATE from it leaves them as they
--  are (PostgREST only sets the columns a request names).
--
--  Every CHECK here is mirrored in lib/data/server_rules.dart, and
--  test/data/server_rules_test.dart reads this file too.
-- ============================================================================

alter table public.rides
  -- What the rider called the ride. Typed text, held to the same rule as a
  -- plan's name. NULL when the ride has no name of its own.
  add column name text,
  -- Carbohydrate eaten, in grams, and fluid drunk, in mL, over the whole ride.
  -- Measurements, not advice, so they are bounded by what a 48-hour ride (the
  -- longest moving_seconds allows) could hold rather than by the hourly caps.
  add column carbs_g numeric(6,1) not null default 0 check (carbs_g between 0 and 10000),
  add column fluid_ml numeric(7,1) not null default 0 check (fluid_ml between 0 and 50000),
  -- The rate the rider actually managed, g/h. The unlock for 90 g/h reads it.
  add column carb_g_per_h smallint not null default 0 check (carb_g_per_h between 0 and 300),
  add column fully_fueled boolean not null default false,
  add constraint rides_name_safe check (
    char_length(name) <= 80
    and char_length(btrim(name)) >= 1
    and name !~ '[<>[:cntrl:]]'
  );
