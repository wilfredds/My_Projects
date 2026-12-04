import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/data/server_rules.dart';

import '../support/server_schema.dart';

// Every value the app can save must be one the server accepts. These walk
// every CHECK constraint in supabase/migrations/*.sql (parsed in
// test/support/server_schema.dart) and compare it with the app's copy
// (ServerRules) and with the limits the forms validate against (Limits).

final schema = serverSchemaFile;

Map<String, Map<String, T>> byTable<C extends ServerCheck, T>(
  T Function(C check) value,
  String Function(C check) column,
) {
  final out = <String, Map<String, T>>{};
  for (final check in schema.checks.whereType<C>()) {
    final columns = out[check.table] ??= {};
    expect(
      columns.containsKey(column(check)),
      isFalse,
      reason: 'two CHECKs of one kind on ${check.table}.${column(check)}',
    );
    columns[column(check)] = value(check);
  }
  return out;
}

void main() {
  group('the app knows every CHECK the server has', () {
    test('ranges and stored precision', () {
      final server = byTable<RangeCheck, NumberRule>(
        (c) => NumberRule(
          c.min,
          c.max,
          minExclusive: c.minExclusive,
          scale: schema.columns[c.table]![c.column]!.scale,
        ),
        (c) => c.column,
      );
      expect(ServerRules.numbers, server);
    });

    test('free-text lengths and the no-markup rule', () {
      expect(
        ServerRules.texts,
        byTable<TextCheck, int>((c) => c.max, (c) => c.column),
      );
    });

    test('allowed words, identifier patterns and JSON sizes', () {
      expect(
        ServerRules.choices,
        byTable<ChoiceCheck, Set<String>>((c) => c.allowed, (c) => c.column),
      );
      expect(
        ServerRules.patterns,
        byTable<PatternCheck, String>((c) => c.pattern, (c) => c.column),
      );
      expect(
        ServerRules.jsonArrays,
        byTable<JsonArrayCheck, int>((c) => c.maxChars, (c) => c.column),
      );
    });

    test('the free-text columns that may be empty are the nullable ones', () {
      final nullable = <String, Set<String>>{};
      for (final check in schema.checks.whereType<TextCheck>()) {
        if (!schema.columns[check.table]![check.column]!.notNull) {
          (nullable[check.table] ??= {}).add(check.column);
        }
      }
      expect(ServerRules.optionalTexts, nullable);
      // Blank, they go up as NULL; a required one gets a placeholder.
      expect(ServerRules.serverSafe('rides', {'name': ' <> '})['name'], isNull);
      expect(
        ServerRules.serverSafe('ride_plans', {'name': ' <> '})['name'],
        ServerRules.blankText,
      );
    });

    test('checks across columns', () {
      expect(ServerRules.acrossColumns, {
        for (final check in schema.checks.whereType<AcrossColumnsCheck>())
          check.name,
      });
    });

    test('the parser found the CHECKs it should have', () {
      // A guard on the guard: if the parser silently stopped matching, the
      // comparisons above could pass on two empty maps.
      expect(schema.checks.length, greaterThanOrEqualTo(70));
      expect(
        schema.checks.whereType<TextCheck>().map((c) => c.column),
        containsAll(['name', 'portion_label', 'text']),
      );
    });
  });

  group('the forms never accept more than the server', () {
    // (limit, table, column, how it relates). "equal" limits are the
    // server's own; "inside" ones are stricter on purpose, for the rider.
    final pairs = <(String, num, String, String, String)>[
      ('weightKgMin', Limits.weightKgMin, 'profiles', 'weight_kg', 'min'),
      ('weightKgMax', Limits.weightKgMax, 'profiles', 'weight_kg', 'max'),
      (
        'weightKgMin',
        Limits.weightKgMin,
        'sweat_tests',
        'weight_before_kg',
        'min',
      ),
      (
        'weightKgMax',
        Limits.weightKgMax,
        'sweat_tests',
        'weight_after_kg',
        'max',
      ),
      ('weightKgMin', Limits.weightKgMin, 'weight_logs', 'weight_kg', 'min'),
      ('weightKgMax', Limits.weightKgMax, 'weight_logs', 'weight_kg', 'max'),
      ('birthYearMin', Limits.birthYearMin, 'profiles', 'birth_year', 'min'),
      (
        'maxHeartRateMin',
        Limits.maxHeartRateMin,
        'profiles',
        'max_heart_rate',
        'min',
      ),
      (
        'maxHeartRateMax',
        Limits.maxHeartRateMax,
        'profiles',
        'max_heart_rate',
        'max',
      ),
      (
        'planDistanceKmMax',
        Limits.planDistanceKmMax,
        'ride_plans',
        'distance_km',
        'max',
      ),
      (
        'rideDistanceKmMax',
        Limits.rideDistanceKmMax,
        'rides',
        'distance_km',
        'max',
      ),
      ('climbMMax', Limits.climbMMax, 'ride_plans', 'climb_m', 'max'),
      ('bottleMlMin', Limits.bottleMlMin, 'ride_plans', 'bottle_ml', 'min'),
      ('bottleMlMax', Limits.bottleMlMax, 'ride_plans', 'bottle_ml', 'max'),
      ('foodCarbsMax', Limits.foodCarbsMax, 'foods', 'carbs_g', 'max'),
      ('foodSodiumMax', Limits.foodSodiumMax, 'foods', 'sodium_mg', 'max'),
      ('foodFluidMax', Limits.foodFluidMax, 'foods', 'fluid_ml', 'max'),
      (
        'sweatDurationMinMax',
        Limits.sweatDurationMinMax,
        'sweat_tests',
        'duration_min',
        'max',
      ),
      (
        'sweatFluidMlMax',
        Limits.sweatFluidMlMax,
        'sweat_tests',
        'fluid_drunk_ml',
        'max',
      ),
      (
        'sweatUrineMlMax',
        Limits.sweatUrineMlMax,
        'sweat_tests',
        'urine_ml',
        'max',
      ),
    ];
    final stricter = <(String, num, String, String, String, String)>[
      (
        'durationMinMin',
        Limits.durationMinMin,
        'ride_plans',
        'planned_duration_min',
        'min',
        'the engine plans at least 15 minutes',
      ),
      (
        'durationMinMax',
        Limits.durationMinMax,
        'ride_plans',
        'planned_duration_min',
        'max',
        'the planner offers up to 12 hours',
      ),
      (
        'bottlesMax',
        Limits.bottlesMax,
        'ride_plans',
        'bottles',
        'max',
        'six bottles is already a lot to carry',
      ),
      (
        'heatIndexMin',
        Limits.heatIndexMin,
        'ride_plans',
        'heat_index_c',
        'min',
        'a heat index below 10 degrees C is not heat',
      ),
      (
        'heatIndexMax',
        Limits.heatIndexMax,
        'sweat_tests',
        'heat_index_c',
        'max',
        'above 60 degrees C nobody rides',
      ),
      (
        'sweatDurationMinMin',
        Limits.sweatDurationMinMin,
        'sweat_tests',
        'duration_min',
        'min',
        'shorter tests are too noisy (SweatTest.isUsable)',
      ),
      (
        'packedQuantityMax',
        Limits.packedQuantityMax,
        'plan_items',
        'quantity',
        'max',
        'the stepper stops at 20',
      ),
    ];

    num bound(String table, String column, String end) {
      final rule = ServerRules.numbers[table]![column]!;
      return end == 'min' ? rule.min : rule.max;
    }

    for (final (name, value, table, column, end) in pairs) {
      test('Limits.$name is $table.$column\'s $end', () {
        expect(value, bound(table, column, end));
      });
    }
    for (final (name, value, table, column, end, why) in stricter) {
      test('Limits.$name is inside $table.$column ($why)', () {
        final rule = ServerRules.numbers[table]![column]!;
        expect(rule.allows(value), isTrue);
        expect(end == 'min' ? value >= rule.min : value <= rule.max, isTrue);
      });
    }

    test('text limits are the server\'s', () {
      expect(Limits.foodNameMax, ServerRules.texts['foods']!['name']);
      expect(
        Limits.portionLabelMax,
        ServerRules.texts['foods']!['portion_label'],
      );
      expect(Limits.planNameMax, ServerRules.texts['ride_plans']!['name']);
    });

    test('decimal places are the server\'s', () {
      int? scale(String table, String column) =>
          ServerRules.numbers[table]![column]!.scale;
      expect(Limits.weightDecimals, scale('profiles', 'weight_kg'));
      expect(Limits.weightDecimals, scale('sweat_tests', 'weight_before_kg'));
      expect(Limits.weightDecimals, scale('weight_logs', 'weight_kg'));
      expect(Limits.carbsDecimals, scale('foods', 'carbs_g'));
      expect(Limits.distanceDecimals, scale('ride_plans', 'distance_km'));
      expect(Limits.heatDecimals, scale('ride_plans', 'heat_index_c'));
    });

    test('every word the app writes is one the server allows', () {
      Set<String> allowed(String table, String column) =>
          ServerRules.choices[table]![column]!;
      expect(allowed('ride_plans', 'intensity'), {
        for (final i in Intensity.values) i.wire,
      });
      expect(allowed('rides', 'heat_band'), {
        for (final b in HeatBand.values) b.wire,
      });
      expect(allowed('cues', 'priority'), {
        for (final p in CuePriority.values) p.name,
      });
      expect(allowed('cues', 'status'), {
        for (final s in CueStatus.values) s.name,
      });
      expect(allowed('intake_logs', 'source'), {
        for (final s in IntakeSource.values) s.wire,
      });
      expect(allowed('profiles', 'cue_confirmation'), {
        for (final c in CueConfirmation.values) c.wire,
      });
      for (final kind in CueKind.values) {
        expect(
          RegExp(ServerRules.patterns['cues']!['kind']!).hasMatch(kind.wire),
          isTrue,
          reason: kind.wire,
        );
      }
      for (final lesson in Lesson.values) {
        expect(
          RegExp(ServerRules.patterns['rides']!['lesson']!)
              .hasMatch(lesson.wire),
          isTrue,
          reason: lesson.wire,
        );
      }
    });
  });

  group('serverSafe', () {
    test(
      'brings every out-of-range number inside, as the server stores it',
      () {
        for (final check in schema.checks.whereType<RangeCheck>()) {
          final scale = schema.columns[check.table]![check.column]!.scale;
          final type = schema.columns[check.table]![check.column]!.type;
          final whole = type == PgType.integer;
          final tooSmall = whole ? check.min.floor() - 7 : check.min - 0.004;
          final tooBig = whole ? check.max.ceil() + 7 : check.max + 0.006;
          for (final value in [tooSmall, tooBig, check.max, check.min]) {
            final safe = ServerRules.serverSafe(check.table, {
              check.column: value,
            });
            var stored = safe[check.column]! as num;
            if (scale != null) stored = pgNumeric(stored, scale);
            if (whole) expect(stored, isA<int>(), reason: check.column);
            expect(
              brokenChecks(schema, check.table, {check.column: stored}),
              isEmpty,
              reason: '${check.table}.${check.column} = $value -> $stored',
            );
          }
        }
      },
    );

    test('cleans and cuts every free-text column', () {
      for (final check in schema.checks.whereType<TextCheck>()) {
        for (final value in [
          '<b>${'Lola\'s suman ' * 30}</b>',
          'tab\there\u0085 and \u2028 line',
          '<>',
          '\u{1F34C}' * 200,
        ]) {
          final safe = ServerRules.serverSafe(check.table, {
            check.column: value,
          });
          expect(
            brokenChecks(schema, check.table, safe),
            isEmpty,
            reason: '${check.table}.${check.column}: ${safe[check.column]}',
          );
        }
      }
    });

    test('a row already inside the rules comes back unchanged', () {
      final row = {
        'id': 'x',
        'name': "Lola's suman",
        'portion_label': '1 piece',
        'name_tl': null,
        'carbs_g': 31.5,
        'sodium_mg': 60,
        'fluid_ml': 0,
      };
      expect(ServerRules.serverSafe('foods', row), row);
    });

    test('a sweat test weighed to three decimals agrees with the server', () {
      final row = {
        'weight_before_kg': 70.255,
        'weight_after_kg': 69.004,
        'fluid_drunk_ml': 500,
        'urine_ml': 0,
        'duration_min': 30,
        'sweat_rate_l_per_h': 3.5,
      };
      expect(brokenChecks(schema, 'sweat_tests', _stored('sweat_tests', row)), [
        'sweat_tests_rate_matches_inputs',
      ]);
      final safe = ServerRules.serverSafe('sweat_tests', row);
      expect(safe['weight_before_kg'], 70.26);
      expect(safe['weight_after_kg'], 69.0);
      expect(safe['sweat_rate_l_per_h'], 3.52);
      expect(brokenChecks(schema, 'sweat_tests', safe), isEmpty);
    });

    test('a ride that ends before it starts, or with its energy range '
        'upside down, is put in order', () {
      final safe = ServerRules.serverSafe('rides', {
        'started_at': '2026-05-10T06:30:00.000Z',
        'ended_at': '2026-05-10T06:00:00.000Z',
        'energy_kcal_low': 1900,
        'energy_kcal_high': 1500,
      });
      expect(brokenChecks(schema, 'rides', safe), isEmpty);
      expect(safe['ended_at'], '2026-05-10T06:30:00.000Z');
      expect(safe['energy_kcal_high'], 1900);
    });
  });

  group('cleanText', () {
    test('replaces markup and control characters, and cuts', () {
      expect(cleanText('  a <b>\u0085c\u200Bd  ', max: 80), 'a b c d');
      expect(cleanText('x' * 70, max: 60), 'x' * 60);
    });

    test('never cuts an emoji in half', () {
      final cut = cleanText('a${'\u{1F34C}' * 10}', max: 4);
      expect(cut, 'a\u{1F34C}');
      expect(cut.runes.every((r) => r < 0xD800 || r > 0xDFFF), isTrue);
    });
  });

  group('what the repository saves', () {
    late AppDatabase db;
    late Repository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = Repository(db, now: () => DateTime.utc(2026, 5, 10, 6, 30));
      addTearDown(db.close);
    });

    Future<Map<String, Object?>> row(String table) async =>
        (await db.customSelect('SELECT * FROM "$table"').getSingle()).data;

    test(
      'a long food name with markup is stored as the server stores it',
      () async {
        await repo.saveFood(
          name: 'Homemade rice cake with peanut butter and honey, wrapped x <2 pcs>',
          portionLabel: 'one wrapped square slice, about a palm in size',
          carbsG: 31.56,
          sodiumMg: 10,
          fluidMl: 0,
          isDrink: false,
        );
        final food = await row('foods');
        expect((food['name']! as String).length, lessThanOrEqualTo(60));
        expect(food['name'], isNot(contains(RegExp('[<>]'))));
        expect(
          (food['portion_label']! as String).length,
          lessThanOrEqualTo(40),
        );
        expect(food['carbs_g'], 31.6);
        expect(
          brokenChecks(schema, 'foods', {...food, 'user_id': 'me'}),
          isEmpty,
        );
      },
    );

    test('a sweat test weighed to three decimals is stored so the server '
        'accepts it', () async {
      await repo.addSweatTest(
        const SweatTest(
          weightBeforeKg: 70.255,
          weightAfterKg: 69.004,
          fluidDrunkMl: 500,
          duration: Duration(minutes: 30),
        ),
      );
      final test = await row('sweat_tests');
      expect(test['weight_before_kg'], 70.26);
      expect(test['weight_after_kg'], 69.0);
      expect(test['sweat_rate_l_per_h'], 3.52);
      expect(brokenChecks(schema, 'sweat_tests', test), isEmpty);
    });

    test('a weight is stored to 0.01 kg', () async {
      await repo.logWeight(DateTime.utc(2026, 5, 10), 70.255);
      expect((await row('weight_logs'))['weight_kg'], 70.26);
    });
  });
}

/// [row] as the server would store it: numerics rounded to their scale.
Map<String, Object?> _stored(String table, Map<String, Object?> row) => {
  for (final MapEntry(:key, :value) in row.entries)
    key: switch ((value, schema.columns[table]![key]!.scale)) {
      (final num v, final int scale) => pgNumeric(v, scale),
      _ => value,
    },
};
