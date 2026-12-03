-- ============================================================================
--  FuelCue — migration 0002: built-in foods
-- ============================================================================
--  GENERATED FILE. DO NOT EDIT BY HAND.
--
--    source     assets/baon/builtin_foods.json (version 1, 23 foods)
--    generator  tool/gen_food_seed.py
--
--  To change a food, edit the JSON and run `python3 tool/gen_food_seed.py`.
--  CI runs the same script with --check and fails if this file is stale.
--
--  Built-in foods are the rows of public.foods with user_id NULL: readable by
--  every signed-in rider, writable by nobody (see the policies in 0001). They
--  can only be created here, by the role that runs migrations, which bypasses
--  row level security.
--
--  Safe to run again. A food that is already present and unchanged is left
--  completely alone — not even synced_at moves, so phones do not re-download
--  it. A food whose values differ is updated with a fresh updated_at, which
--  is what lets it past the last-write-wins trigger and out to every phone.
--  A food removed from the JSON is NOT removed here; retire it with a
--  tombstone (deleted_at) in a migration of its own.
-- ============================================================================

insert into public.foods as f
  (id, user_id, name, name_tl, portion_label, portion_label_tl, carbs_g, sodium_mg, fluid_ml, is_drink, updated_at)
values
  ('f00d0000-0000-4000-8000-000000000001', null, 'Banana (lakatan or latundan)', 'Saging (lakatan o latundan)', '1 medium', '1 katamtaman', 23, 1, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000002', null, 'Boiled saba banana', 'Nilagang saging na saba', '1 piece', '1 piraso', 30, 2, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000003', null, 'Suman (sticky rice roll)', 'Suman', '1 piece', '1 piraso', 35, 5, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000004', null, 'Pandesal', 'Pandesal', '1 piece', '1 piraso', 18, 100, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000005', null, 'Boiled kamote (sweet potato)', 'Nilagang kamote', '1 medium', '1 katamtaman', 26, 40, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000006', null, 'Puto (steamed rice cake)', 'Puto', '2 small pieces', '2 maliit na piraso', 24, 60, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000007', null, 'Biko (sweet sticky rice)', 'Biko', '1 slice', '1 hiwa', 40, 10, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000008', null, 'Turon (banana roll)', 'Turon', '1 piece', '1 piraso', 30, 20, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000009', null, 'Banana cue', 'Banana cue', '1 stick (2 pieces)', '1 tuhog (2 piraso)', 55, 5, 0, false, now()),
  ('f00d0000-0000-4000-8000-00000000000a', null, 'Hopia', 'Hopia', '1 piece', '1 piraso', 22, 40, 0, false, now()),
  ('f00d0000-0000-4000-8000-00000000000b', null, 'Plain crackers', 'Crackers', '1 pack (3 crackers)', '1 pakete (3 piraso)', 17, 130, 0, false, now()),
  ('f00d0000-0000-4000-8000-00000000000c', null, 'Dried mango', 'Pinatuyong mangga', '1 small pack (30 g)', '1 maliit na pakete (30 g)', 24, 20, 0, false, now()),
  ('f00d0000-0000-4000-8000-00000000000d', null, 'Cooked rice', 'Kanin', '1 cup', '1 tasa', 45, 2, 0, false, now()),
  ('f00d0000-0000-4000-8000-00000000000e', null, 'Peanut butter sandwich', 'Peanut butter sandwich', '1 sandwich', '1 sandwich', 30, 300, 0, false, now()),
  ('f00d0000-0000-4000-8000-00000000000f', null, 'Energy gel', 'Energy gel', '1 sachet', '1 sachet', 22, 50, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000010', null, 'Cereal bar', 'Cereal bar', '1 bar', '1 bar', 20, 70, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000011', null, 'Gummy candies', 'Gummy candy', '1 small handful (30 g)', '1 dakot (30 g)', 23, 10, 0, false, now()),
  ('f00d0000-0000-4000-8000-000000000101', null, 'Water', 'Tubig', '1 bottle (500 mL)', '1 bote (500 mL)', 0, 0, 500, true, now()),
  ('f00d0000-0000-4000-8000-000000000102', null, 'Sports drink', 'Sports drink', '1 bottle (500 mL)', '1 bote (500 mL)', 30, 230, 500, true, now()),
  ('f00d0000-0000-4000-8000-000000000103', null, 'Buko juice (coconut water)', 'Buko juice', '1 cup (250 mL)', '1 baso (250 mL)', 9, 260, 250, true, now()),
  ('f00d0000-0000-4000-8000-000000000104', null, 'Regular soft drink', 'Softdrinks', '1 can (330 mL)', '1 lata (330 mL)', 35, 15, 330, true, now()),
  ('f00d0000-0000-4000-8000-000000000105', null, 'Sweetened juice or iced tea', 'Matamis na juice o iced tea', '1 bottle (350 mL)', '1 bote (350 mL)', 30, 20, 350, true, now()),
  ('f00d0000-0000-4000-8000-000000000106', null, 'Electrolyte sachet or tablet', 'Electrolyte sachet o tablet', '1 sachet (in one bottle)', '1 sachet (sa isang bote)', 0, 300, 0, true, now())
on conflict (id) do update set
  name = excluded.name,
  name_tl = excluded.name_tl,
  portion_label = excluded.portion_label,
  portion_label_tl = excluded.portion_label_tl,
  carbs_g = excluded.carbs_g,
  sodium_mg = excluded.sodium_mg,
  fluid_ml = excluded.fluid_ml,
  is_drink = excluded.is_drink,
  deleted_at = null,
  updated_at = excluded.updated_at
where f.user_id is null
  and (f.name, f.name_tl, f.portion_label, f.portion_label_tl, f.carbs_g, f.sodium_mg, f.fluid_ml, f.is_drink, f.deleted_at)
      is distinct from
      (excluded.name, excluded.name_tl, excluded.portion_label, excluded.portion_label_tl, excluded.carbs_g, excluded.sodium_mg, excluded.fluid_ml, excluded.is_drink, null::timestamptz);

-- Refuse to finish if the library is not exactly what the JSON says.
do $$
declare
  expected constant integer := 23;
  present integer;
begin
  select count(*) into present
  from public.foods
  where user_id is null
    and deleted_at is null
    and id in (
      'f00d0000-0000-4000-8000-000000000001',
      'f00d0000-0000-4000-8000-000000000002',
      'f00d0000-0000-4000-8000-000000000003',
      'f00d0000-0000-4000-8000-000000000004',
      'f00d0000-0000-4000-8000-000000000005',
      'f00d0000-0000-4000-8000-000000000006',
      'f00d0000-0000-4000-8000-000000000007',
      'f00d0000-0000-4000-8000-000000000008',
      'f00d0000-0000-4000-8000-000000000009',
      'f00d0000-0000-4000-8000-00000000000a',
      'f00d0000-0000-4000-8000-00000000000b',
      'f00d0000-0000-4000-8000-00000000000c',
      'f00d0000-0000-4000-8000-00000000000d',
      'f00d0000-0000-4000-8000-00000000000e',
      'f00d0000-0000-4000-8000-00000000000f',
      'f00d0000-0000-4000-8000-000000000010',
      'f00d0000-0000-4000-8000-000000000011',
      'f00d0000-0000-4000-8000-000000000101',
      'f00d0000-0000-4000-8000-000000000102',
      'f00d0000-0000-4000-8000-000000000103',
      'f00d0000-0000-4000-8000-000000000104',
      'f00d0000-0000-4000-8000-000000000105',
      'f00d0000-0000-4000-8000-000000000106'
    );
  if present <> expected then
    raise exception 'built-in foods: expected % rows, found %', expected, present;
  end if;
end
$$;
