import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ride_doctor/core/database/app_database.dart';

import '../../generated_migrations/schema.dart';

/// Checks that upgrading an old database gives exactly the schema a fresh
/// install has, and keeps the rider's data.
///
/// Every released schema is frozen in drift_schemas/ as JSON. To add a
/// version: change the tables, bump `schemaVersion`, write the upgrade step,
/// then run
///   dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/
///   dart run drift_dev schema generate drift_schemas/ test/generated_migrations/
/// and extend the tests below. Riders' phones already hold the old schema;
/// a wrong migration loses real data, so this is not optional.
void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('the frozen snapshots cover every version up to the current one', () {
    final database = AppDatabase(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(database.close);
    expect(GeneratedHelper.versions.last, database.schemaVersion);
  });

  // The app only ever upgrades to its own version, so that is the target
  // from every older one. (An upgrade "to version 2" run by today's code is
  // not something any phone does, and stopped being checkable when version
  // 4 added a column to a version 3 table: `createTable` builds today's
  // shape.)
  final current = GeneratedHelper.versions.last;
  for (final from in GeneratedHelper.versions.where((v) => v < current)) {
    test(
      'upgrading v$from to v$current matches a fresh v$current install',
      () async {
        final connection = await verifier.startAt(from);
        final database = AppDatabase(connection);
        addTearDown(database.close);

        await verifier.migrateAndValidate(database, current);
      },
    );
  }

  test(
    'upgrading from v1 keeps the rider and adds empty race tables',
    () async {
      final schema = await verifier.schemaAt(1);

      // A version 1 database with a rider in it, written with raw SQL exactly
      // as the version 1 app would have left it.
      schema.rawDatabase.execute('''
      INSERT INTO rider_profiles (
        id, created_at, updated_at, display_name, birth_year, height_cm,
        weight_kg, years_riding, rides_per_week, typical_ride_minutes,
        hours_per_week, goal
      ) VALUES (
        'r1', '2026-11-23T08:00:00.000Z', '2026-11-23T08:00:00.000Z',
        'France', 2004, 165, 58.5, 1.5, 4, 90, 8, 'raceFaster'
      )
    ''');

      final database = AppDatabase(schema.newConnection());
      addTearDown(database.close);
      await verifier.migrateAndValidate(database, current);

      final rider = await database.select(database.riderProfiles).getSingle();
      expect(rider.displayName, 'France');
      expect(rider.weightKg, 58.5);
      expect(await database.select(database.raceEvents).get(), isEmpty);
      expect(await database.select(database.raceDebriefs).get(), isEmpty);
    },
  );

  test('upgrading from v2 keeps races and adds empty plan tables', () async {
    final schema = await verifier.schemaAt(2);
    schema.rawDatabase.execute('''
      INSERT INTO race_events (
        id, created_at, updated_at, name, race_type, starts_at_local,
        travel_minutes, recon_allowed
      ) VALUES (
        'race-1', '2026-11-23T08:00:00.000Z', '2026-11-23T08:00:00.000Z',
        'Cavite Crit', 'criterium', '2027-03-14T06:30:00.000', 45, 1
      )
    ''');

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, current);

    final race = await database.select(database.raceEvents).getSingle();
    expect(race.name, 'Cavite Crit');
    expect(await database.select(database.completedRides).get(), isEmpty);
    expect(await database.select(database.dailyCheckIns).get(), isEmpty);
    expect(await database.select(database.weatherPlaces).get(), isEmpty);
    expect(await database.select(database.forecastCaches).get(), isEmpty);
  });

  test('upgrading from v3 keeps a check-in and its warning sign', () async {
    final schema = await verifier.schemaAt(3);
    schema.rawDatabase.execute('''
      INSERT INTO daily_check_ins (
        id, created_at, updated_at, day, sleep, pain, pain_changes_movement,
        warning_signs
      ) VALUES (
        'c1', '2026-11-28T08:00:00.000Z', '2026-11-28T08:00:00.000Z',
        '2026-11-28', 'poor', 'mild', 0, 'chestPain'
      )
    ''');

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, current);

    final row = await database.select(database.dailyCheckIns).getSingle();
    expect(row.day, '2026-11-28');
    expect(row.sleep, 'poor');
    expect(row.warningSigns, 'chestPain');
    // No time was kept in version 3: the sign counts as reported first.
    expect(row.warningAt, isNull);
  });
}
