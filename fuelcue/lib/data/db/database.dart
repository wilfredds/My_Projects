import 'package:drift/drift.dart';

part 'database.g.dart';

/// Columns every synced table shares. They mirror the server (see
/// supabase/migrations/0001_init.sql) and add one local flag, [dirty].
mixin Synced on Table {
  /// When the row was last edited on a phone. The newest edit wins.
  DateTimeColumn get updatedAt => dateTime()();

  /// Soft delete: the row stays so the deletion itself can sync.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// The server's stamp from the last time this row was pulled or pushed.
  DateTimeColumn get syncedAt => dateTime().nullable()();

  /// Local only: true while the row has an edit the server has not seen.
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();
}

/// The rider. One row per installation; its key is always [Profiles.me].
@DataClassName('ProfileRow')
class Profiles extends Table with Synced {
  static const me = 'me';

  TextColumn get id => text().withDefault(const Constant('me'))();
  RealColumn get weightKg => real()();
  IntColumn get birthYear => integer()();
  TextColumn get experienceLevel =>
      text().withDefault(const Constant('beginner'))();
  IntColumn get maxHeartRate => integer().nullable()();
  TextColumn get units => text().withDefault(const Constant('metric'))();
  TextColumn get language => text().withDefault(const Constant('en'))();
  BoolColumn get highCarbEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get cueConfirmation =>
      text().withDefault(const Constant('assume_done'))();

  /// Whether raw GPS tracks may leave the phone. Off unless the rider
  /// turns it on.
  BoolColumn get routeBackup => boolean().withDefault(const Constant(false))();
  IntColumn get consentVersion => integer().nullable()();
  DateTimeColumn get consentedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SweatTestRow')
class SweatTests extends Table with Synced {
  TextColumn get id => text()();
  DateTimeColumn get testedAt => dateTime()();
  RealColumn get weightBeforeKg => real()();
  RealColumn get weightAfterKg => real()();
  IntColumn get fluidDrunkMl => integer()();
  IntColumn get urineMl => integer().withDefault(const Constant(0))();
  IntColumn get durationMin => integer()();
  RealColumn get heatIndexC => real().nullable()();
  RealColumn get sweatRateLPerH => real()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The Baon library: built-in foods (shared, read-only) and the rider's own.
@DataClassName('FoodRow')
class Foods extends Table with Synced {
  TextColumn get id => text()();
  BoolColumn get builtIn => boolean().withDefault(const Constant(false))();
  TextColumn get name => text()();
  TextColumn get nameTl => text().nullable()();
  TextColumn get portionLabel => text()();
  TextColumn get portionLabelTl => text().nullable()();
  RealColumn get carbsG => real()();
  IntColumn get sodiumMg => integer().withDefault(const Constant(0))();
  IntColumn get fluidMl => integer().withDefault(const Constant(0))();
  BoolColumn get isDrink => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RidePlanRow')
class RidePlans extends Table with Synced {
  TextColumn get id => text()();
  TextColumn get name => text()();
  RealColumn get distanceKm => real()();
  IntColumn get climbM => integer()();
  IntColumn get plannedDurationMin => integer()();
  DateTimeColumn get startTime => dateTime()();
  TextColumn get intensity => text()();
  IntColumn get bottles => integer()();
  IntColumn get bottleMl => integer()();
  RealColumn get heatIndexC => real().nullable()();
  TextColumn get heatBand => text().nullable()();
  IntColumn get carbTargetGPerH => integer()();
  IntColumn get fluidTargetMlPerH => integer()();

  /// Where the forecast was asked for, to one decimal place (about 11 km).
  RealColumn get weatherLat => real().nullable()();
  RealColumn get weatherLon => real().nullable()();

  /// JSON: the hourly heat-index forecast as offsets from [startTime].
  TextColumn get heatForecast => text().nullable()();

  /// JSON: distance and elevation only. Never coordinates.
  TextColumn get routeProfile => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PlanItemRow')
class PlanItems extends Table with Synced {
  TextColumn get id => text()();
  TextColumn get planId => text()();
  TextColumn get foodId => text()();
  RealColumn get quantity => real()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RideRow')
class Rides extends Table with Synced {
  TextColumn get id => text()();
  TextColumn get planId => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get movingSeconds => integer().withDefault(const Constant(0))();
  RealColumn get distanceKm => real().withDefault(const Constant(0))();
  IntColumn get climbM => integer().withDefault(const Constant(0))();
  IntColumn get energyKcalLow => integer().nullable()();
  IntColumn get energyKcalHigh => integer().nullable()();
  IntColumn get carbTargetG => integer().withDefault(const Constant(0))();
  IntColumn get fluidTargetMl => integer().withDefault(const Constant(0))();
  IntColumn get fuelingScore => integer().nullable()();
  TextColumn get heatBand => text().nullable()();
  BoolColumn get ranOutOfEnergy => boolean().nullable()();
  BoolColumn get stomachTrouble => boolean().nullable()();
  TextColumn get lesson => text().nullable()();

  /// active, finished or discarded.
  TextColumn get status => text().withDefault(const Constant('active'))();

  // -- Added later. name, carbsG, fluidMl, carbGPerH and fullyFueled sync
  // (0003_ride_results.sql); setupJson and engineJson never leave the phone.

  /// What the ride was called, kept so history reads well offline.
  TextColumn get name => text().withDefault(const Constant(''))();

  /// The engine's [RideSetup], as JSON.
  TextColumn get setupJson => text().nullable()();

  /// The engine's last snapshot, as JSON. This is what lets a ride carry on
  /// after the phone kills the app.
  TextColumn get engineJson => text().nullable()();
  RealColumn get carbsG => real().withDefault(const Constant(0))();
  RealColumn get fluidMl => real().withDefault(const Constant(0))();
  IntColumn get carbGPerH => integer().withDefault(const Constant(0))();
  BoolColumn get fullyFueled => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CueRow')
class Cues extends Table with Synced {
  TextColumn get id => text()();
  TextColumn get rideId => text()();
  IntColumn get rideClockS => integer()();
  DateTimeColumn get issuedAt => dateTime()();
  TextColumn get kind => text()();
  TextColumn get priority => text()();

  /// The cue's wording, as the rider saw it.
  TextColumn get cueText => text().named('text')();
  RealColumn get carbsG => real().withDefault(const Constant(0))();
  IntColumn get fluidMl => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  BoolColumn get assumed => boolean().withDefault(const Constant(false))();

  /// Local only: the engine's own name for the cue ("c12").
  TextColumn get engineId => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('IntakeLogRow')
class IntakeLogs extends Table with Synced {
  TextColumn get id => text()();
  TextColumn get rideId => text()();
  DateTimeColumn get at => dateTime()();
  IntColumn get rideClockS => integer()();
  TextColumn get foodId => text().nullable()();
  RealColumn get carbsG => real().withDefault(const Constant(0))();
  IntColumn get fluidMl => integer().withDefault(const Constant(0))();
  IntColumn get sodiumMg => integer().withDefault(const Constant(0))();

  /// cue, manual or catch_up.
  TextColumn get source => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// One morning weigh-in per day. [loggedOn] is a calendar date, yyyy-mm-dd.
@DataClassName('WeightLogRow')
class WeightLogs extends Table with Synced {
  TextColumn get loggedOn => text()();
  RealColumn get weightKg => real()();

  @override
  Set<Column> get primaryKey => {loggedOn};
}

/// The GPS track. Stays on the phone unless the rider turns on route backup.
@DataClassName('RideSampleRow')
class RideSamples extends Table {
  TextColumn get rideId => text()();
  IntColumn get tS => integer()();
  RealColumn get lat => real()();
  RealColumn get lon => real()();
  RealColumn get altitudeM => real().nullable()();
  RealColumn get speedMps => real().nullable()();
  IntColumn get heartRate => integer().nullable()();
  BoolColumn get uploaded => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {rideId, tS};
}

/// Device settings and sync bookkeeping. Never leaves the phone.
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Profiles,
    SweatTests,
    Foods,
    RidePlans,
    PlanItems,
    Rides,
    Cues,
    IntakeLogs,
    WeightLogs,
    RideSamples,
    Settings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX cues_ride ON cues (ride_id, ride_clock_s)',
      );
      await customStatement(
        'CREATE INDEX intake_ride ON intake_logs (ride_id, ride_clock_s)',
      );
      await customStatement(
        'CREATE INDEX plan_items_plan ON plan_items (plan_id)',
      );
      await customStatement('CREATE INDEX rides_started ON rides (started_at)');
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Every table that syncs, parents before children.
  static const syncedTables = [
    'profiles',
    'sweat_tests',
    'foods',
    'ride_plans',
    'plan_items',
    'rides',
    'cues',
    'intake_logs',
    'weight_logs',
  ];

  /// Removes everything the rider ever entered, and every setting (sync
  /// bookkeeping included). Used by "Delete my data" and by removing this
  /// phone's data at sign-out. The built-in food library is not the rider's
  /// and stays, so the Baon is not empty until the app restarts.
  Future<void> wipe() => transaction(() async {
    for (final table in allTables) {
      if (table == foods) {
        await (delete(foods)..where((f) => f.builtIn.equals(false))).go();
      } else {
        await delete(table).go();
      }
    }
  });
}
