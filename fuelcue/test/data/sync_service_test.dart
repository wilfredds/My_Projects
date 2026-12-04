import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/data/sync/remote_store.dart';
import 'package:fuelcue/data/sync/sync_service.dart';

import '../support/server_schema.dart';

// The sync logic is tested here against [FakeRemoteStore], a stand-in for the
// server whose column list, types, NOT NULL rules and CHECK constraints are
// read from the real migration (supabase/migrations/0001_init.sql). Nothing in this file talks to
// Supabase: SupabaseRemoteStore is not exercised at all.

// ---------------------------------------------------------------------------
//  The server's schema and CHECKs, read from the migration
// ---------------------------------------------------------------------------

// Parsed in test/support/server_schema.dart.
final Map<String, Map<String, ServerColumn>> serverSchema =
    serverSchemaFile.columns;

/// Columns the server writes itself. A client must never send them.
const serverOwned = {'user_id', 'synced_at'};

/// Columns that exist only in the phone's database, written out here
/// independently of the sync code so the two can be checked against each
/// other. (`dirty` and `synced_at` are local bookkeeping on every table.)
const localOnly = <String, Set<String>>{
  'profiles': {'id'},
  'foods': {'built_in'},
  'rides': {'setup_json', 'engine_json'},
  'cues': {'engine_id'},
};

// ---------------------------------------------------------------------------
//  The fake server
// ---------------------------------------------------------------------------

class RemoteCall {
  RemoteCall(
    this.op,
    this.table, {
    this.rows = const [],
    this.onConflict,
    this.after,
    this.limit,
  });

  /// upsert, insert, changedSince or deleteAccount.
  final String op;
  final String table;
  final List<Map<String, Object?>> rows;
  final String? onConflict;
  final String? after;
  final int? limit;

  /// For changedSince: how many rows went back.
  int returned = 0;
}

/// Behaves like the server does for one signed-in rider ([userId]). [as]
/// gives a view of the same server signed in as someone else, and row-level
/// security keeps them apart as the migration does: each sees and writes only
/// their own rows (and the built-in foods), an upsert onto another rider's
/// id is refused (42501), a child must point at its own rider's parent
/// (23503), and a food reference must be to a food the rider can see
/// (42501).
///
///  * Rows are kept per table under the table's primary key, which is the only
///    conflict target it accepts.
///  * An upsert whose `updated_at` is not strictly newer than the stored row's
///    is skipped without an error and is absent from the result.
///  * `synced_at` comes from [clock], which moves forward after every write
///    statement. As in Postgres, every row written by one statement gets the
///    same stamp (`now()` is the transaction's start time).
///  * A payload containing `user_id`, `synced_at`, `dirty`, a phone-only
///    column, or anything else the migration does not define is refused, and
///    so is a value of the wrong JSON type, a null in a NOT NULL column, a
///    row that breaks one of the migration's CHECKs (23514), or a row whose
///    parent is missing (the foreign keys).
///  * What comes back is in the server's form: `…+00:00` timestamps, rounded
///    numerics, real booleans, decoded jsonb.
class FakeRemoteStore implements RemoteStore {
  FakeRemoteStore() : _shared = _SharedServer(), user = riderId;
  FakeRemoteStore._view(this._shared, this.user);

  /// The same server, signed in as [someone] (null: signed out).
  FakeRemoteStore as(String? someone) =>
      FakeRemoteStore._view(_shared, someone);

  static const riderId = '11111111-1111-4111-8111-111111111111';
  static const otherRiderId = '22222222-2222-4222-8222-222222222222';

  final _SharedServer _shared;

  /// Who this view is signed in as. Change it to sign out, or in as someone
  /// else, mid-test.
  String? user;

  @override
  String? get userId => user;

  static const _primaryKeys = {
    'profiles': ['user_id'],
    'weight_logs': ['user_id', 'logged_on'],
    'ride_samples': ['ride_id', 't_s'],
  };

  static const _foreignKeys = <String, Map<String, String>>{
    'plan_items': {'plan_id': 'ride_plans', 'food_id': 'foods'},
    'rides': {'plan_id': 'ride_plans'},
    'cues': {'ride_id': 'rides'},
    'intake_logs': {'ride_id': 'rides', 'food_id': 'foods'},
    'ride_samples': {'ride_id': 'rides'},
  };

  DateTime get clock => _shared.clock;
  set clock(DateTime value) => _shared.clock = value;
  Duration get step => _shared.step;
  set step(Duration value) => _shared.step = value;

  /// Return an error from here to make that request fail before it has any
  /// effect.
  Object? Function(RemoteCall call)? failWith;

  /// Return an error from here to make an upsert fail after the server has
  /// stored it: the answer is lost on the way back.
  Object? Function(RemoteCall call)? failAfterStoring;

  /// Runs while an upsert is "in flight": after the phone has sent it, before
  /// the server has stored anything.
  Future<void> Function(String table)? onUpsert;

  /// Runs while a pull is "in flight": after the server has read the page,
  /// before the phone has it.
  Future<void> Function(String table)? onRead;

  /// When set, integers come back as doubles (70.0) and whole numerics as
  /// integers (70), as a JSON decoder is free to hand them over.
  bool awkwardNumbers = false;

  final calls = <RemoteCall>[];

  /// Why requests were refused, for a failing test's output.
  final rejections = <String>[];

  Map<String, Map<String, Map<String, Object?>>> get _tables => _shared.tables;

  // -- Inspection -------------------------------------------------------------

  Iterable<RemoteCall> callsTo(String op, [String? table]) => calls.where(
    (call) => call.op == op && (table == null || call.table == table),
  );

  List<Map<String, Object?>> sent(String table) => [
    for (final call in callsTo('upsert', table)) ...call.rows,
  ];

  List<Map<String, Object?>> rows(String table) => [
    for (final row in [...?_tables[table]?.values]) {...row},
  ];

  Map<String, Object?>? row(String table, String key) =>
      rows(table).where((row) => _keyOf(table, row).endsWith(key)).firstOrNull;

  // -- Writing as "somebody else" ----------------------------------------------

  /// Stores [rows] as one statement by another device (or a migration) would:
  /// no last-write-wins check, one shared stamp. Rows are given in the form
  /// the server would return them; `user_id` defaults to this view's rider.
  void put(String table, List<Map<String, Object?>> rows, {DateTime? stamp}) {
    final at = pgTimestamp(stamp ?? _tick());
    for (final row in rows) {
      final stored = {'user_id': user, ...row, 'synced_at': at};
      (_tables[table] ??= {})[_keyOf(table, stored)] = stored;
    }
  }

  // -- RemoteStore --------------------------------------------------------------

  @override
  Future<List<Map<String, Object?>>> upsert(
    String table,
    List<Map<String, Object?>> rows, {
    required String onConflict,
  }) async {
    final call = RemoteCall(
      'upsert',
      table,
      rows: _copy(rows),
      onConflict: onConflict,
    );
    calls.add(call);
    await onUpsert?.call(table);
    _maybeFail(call);
    if (table == 'ride_samples') {
      _refuse('42501', 'ride_samples has no UPDATE privilege');
    }
    final accepted = _validate(table, call.rows, onConflict);

    final stamp = pgTimestamp(_tick());
    final stored = <Map<String, Object?>>[];
    for (final row in accepted) {
      final existing = _tables[table]?[_keyOf(table, row)];
      if (existing != null) {
        if (existing['user_id'] != user) {
          _refuse('42501', 'row-level security: not the owner');
        }
        final mine = DateTime.parse(existing['updated_at'] as String);
        final theirs = DateTime.parse(row['updated_at'] as String);
        if (!theirs.isAfter(mine)) continue; // stale: skipped, no error
      }
      row['synced_at'] = stamp;
      (_tables[table] ??= {})[_keyOf(table, row)] = row;
      stored.add(row);
    }
    final lost = failAfterStoring?.call(call);
    if (lost != null) throw lost;
    return _emit(table, stored);
  }

  @override
  Future<void> insertIgnoringDuplicates(
    String table,
    List<Map<String, Object?>> rows, {
    required String onConflict,
  }) async {
    final call = RemoteCall(
      'insert',
      table,
      rows: _copy(rows),
      onConflict: onConflict,
    );
    calls.add(call);
    _maybeFail(call);
    final accepted = _validate(table, call.rows, onConflict);
    final stamp = pgTimestamp(_tick());
    for (final row in accepted) {
      (_tables[table] ??= {}).putIfAbsent(
        _keyOf(table, row),
        () => row..['synced_at'] = stamp,
      );
    }
  }

  @override
  Future<List<Map<String, Object?>>> changedSince(
    String table, {
    String? after,
    required int limit,
  }) async {
    final call = RemoteCall('changedSince', table, after: after, limit: limit);
    calls.add(call);
    _maybeFail(call);
    final since = after == null ? null : DateTime.parse(after);
    DateTime stampOf(Map<String, Object?> row) =>
        DateTime.parse(row['synced_at'] as String);

    final matching = [
      for (final row in [...?_tables[table]?.values])
        if (_visible(row) && (since == null || stampOf(row).isAfter(since)))
          row,
    ];
    // "Ordered by synced_at" says nothing about rows that share a stamp, so
    // their order changes from one request to the next.
    final byStamp = <DateTime, List<Map<String, Object?>>>{};
    for (final row in matching) {
      byStamp.putIfAbsent(stampOf(row), () => []).add(row);
    }
    final reversed = (_shared.reads++).isOdd;
    final ordered = [
      for (final stamp in byStamp.keys.toList()..sort())
        ...(reversed ? byStamp[stamp]!.reversed : byStamp[stamp]!),
    ];
    final page = ordered.take(limit).toList();
    call.returned = page.length;
    final answer = _emit(table, page);
    await onRead?.call(table);
    return answer;
  }

  @override
  Future<void> deleteAccount() async {
    final call = RemoteCall('deleteAccount', '');
    calls.add(call);
    _maybeFail(call);
    if (user == null) _refuse('28000', 'not signed in');
    if (!_shared.deleted.add(user!)) {
      // Already deleted: delete_my_account() finds no auth.users row.
      _refuse('P0002', 'no account was deleted');
    }
    for (final table in _tables.values) {
      table.removeWhere((_, row) => row['user_id'] == user);
    }
  }

  // -- Internals ----------------------------------------------------------------

  DateTime _tick() {
    assert(step > Duration.zero);
    final now = clock;
    clock = clock.add(step);
    return now;
  }

  void _maybeFail(RemoteCall call) {
    final error = failWith?.call(call);
    if (error != null) throw error;
  }

  bool _visible(Map<String, Object?> row) =>
      row['user_id'] == null || row['user_id'] == user;

  Never _refuse(String code, String why) {
    rejections.add('$code $why');
    throw RemoteStoreException(code);
  }

  String _keyOf(String table, Map<String, Object?> row) =>
      (_primaryKeys[table] ?? const ['id'])
          .map((column) => '${row[column]}')
          .join('|');

  /// Checks a whole statement the way PostgREST and Postgres would, and
  /// returns its rows in stored form. Nothing is stored if any row is refused.
  List<Map<String, Object?>> _validate(
    String table,
    List<Map<String, Object?>> rows,
    String onConflict,
  ) {
    final columns = serverSchema[table];
    if (columns == null) _refuse('PGRST205', 'no table $table');
    final target = onConflict.split(',').map((column) => column.trim()).toSet();
    if (!_setEquals(target, (_primaryKeys[table] ?? const ['id']).toSet())) {
      _refuse(
        '42P10',
        '$table: no unique constraint matches ON CONFLICT ($onConflict)',
      );
    }
    final forbidden = {...serverOwned, 'dirty', ...?localOnly[table]};
    final accepted = <Map<String, Object?>>[];
    for (final row in rows) {
      if (!_setEquals(row.keys.toSet(), rows.first.keys.toSet())) {
        _refuse('PGRST102', '$table: rows of one batch have different keys');
      }
      if (user == null) _refuse('42501', 'permission denied: signed out');
      if (_shared.deleted.contains(user)) {
        _refuse('23503', 'the account no longer exists');
      }
      final stored = <String, Object?>{'user_id': user};
      for (final MapEntry(key: name, :value) in row.entries) {
        if (forbidden.contains(name)) {
          _refuse('42501', '$table.$name must not be sent');
        }
        final column = columns[name];
        if (column == null) {
          _refuse('PGRST204', '$table.$name is not a server column');
        }
        stored[name] = _accept(table, column, value);
      }
      // Every CHECK in the migration, as Postgres would apply it to the
      // stored (rounded) row.
      final broken = brokenChecks(serverSchemaFile, table, stored);
      if (broken.isNotEmpty) {
        _refuse('23514', '$table violates ${broken.join(', ')}');
      }
      for (final MapEntry(key: column, value: parent)
          in (_foreignKeys[table] ?? const {}).entries) {
        final id = stored[column];
        if (id == null) continue;
        final found = _tables[parent]?[id];
        if (parent == 'foods') {
          // The policy: only a food its author can see. A missing one is
          // refused the same way, so as not to reveal whose an id is.
          if (found == null || !_visible(found)) {
            _refuse('42501', '$table.$column: not a food this rider can see');
          }
        } else if (found == null || found['user_id'] != user) {
          // (parent_id, user_id) composite keys.
          _refuse('23503', '$table.$column points at a missing row of $parent');
        }
      }
      accepted.add(stored);
    }
    return accepted;
  }

  Object? _accept(String table, ServerColumn column, Object? value) {
    Never bad(String why) => _refuse('22P02', '$table.${column.name}: $why');
    if (value == null) {
      if (column.notNull) _refuse('23502', '$table.${column.name} is NOT NULL');
      return null;
    }
    switch (column.type) {
      case PgType.uuid:
        final uuid = RegExp(
          r'^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$',
        );
        if (value is! String || !uuid.hasMatch(value)) bad('not a uuid');
        return value.toLowerCase();
      case PgType.text:
        if (value is! String) bad('not a string');
        return value;
      case PgType.date:
        if (value is! String ||
            !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
          bad('not a date');
        }
        return value;
      case PgType.timestamptz:
        if (value is! String ||
            !RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(value)) {
          bad('not a timestamp with a zone');
        }
        final parsed = DateTime.tryParse(value);
        if (parsed == null) bad('not a timestamp');
        return pgTimestamp(parsed);
      case PgType.numeric:
        if (value is! num) bad('not a number');
        return pgNumeric(value, column.scale!);
      case PgType.integer:
        if (value is! int) bad('not an integer');
        return value;
      case PgType.float:
        if (value is! num) bad('not a number');
        return value.toDouble();
      case PgType.boolean:
        if (value is! bool) bad('not a boolean');
        return value;
      case PgType.jsonb:
        // Both jsonb columns carry an "is an array" CHECK.
        if (value is! List) bad('not a JSON array');
        return value;
    }
  }

  List<Map<String, Object?>> _emit(
    String table,
    List<Map<String, Object?>> rows,
  ) {
    final columns = serverSchema[table]!;
    return [
      for (final row in _copy(rows))
        {
          for (final MapEntry(key: name, :value) in row.entries)
            name: switch (columns[name]?.type) {
              PgType.integer when awkwardNumbers && value is int =>
                value.toDouble(),
              PgType.numeric
                  when awkwardNumbers &&
                      value is double &&
                      value == value.roundToDouble() =>
                value.toInt(),
              _ => value,
            },
        },
    ];
  }

  /// Through JSON and back, as a real request and response would go. This
  /// also proves a payload can be encoded at all.
  static List<Map<String, Object?>> _copy(List<Map<String, Object?>> rows) => [
    for (final row in rows)
      (jsonDecode(jsonEncode(row)) as Map).cast<String, Object?>(),
  ];

  static bool _setEquals(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);
}

/// What every view of one [FakeRemoteStore] shares.
class _SharedServer {
  final tables = <String, Map<String, Map<String, Object?>>>{};
  DateTime clock = DateTime.utc(2026, 12, 3, 15, 26, 37, 223, 456);
  Duration step = const Duration(seconds: 1);
  var reads = 0;

  /// Accounts deleted with delete_my_account().
  final deleted = <String>{};
}

/// A timestamp the way PostgREST prints a timestamptz: `+00:00`, and no more
/// fraction digits than needed.
String pgTimestamp(DateTime time) {
  final iso = time.toUtc().toIso8601String();
  var body = iso.substring(0, iso.length - 1);
  body = body.replaceFirst(RegExp(r'\.?0+$'), '');
  return '$body+00:00';
}

// ---------------------------------------------------------------------------
//  A phone, and things to put on it
// ---------------------------------------------------------------------------

class Phone {
  Phone(this.server, {DateTime Function()? now})
    : db = AppDatabase(NativeDatabase.memory()) {
    service = SyncService(db, server, now: now);
    addTearDown(db.close);
  }

  final FakeRemoteStore server;
  final AppDatabase db;
  late final SyncService service;

  /// Syncs and expects it to have run to the end.
  Future<SyncReport> sync() async {
    final report = await service.sync();
    expect(report.error, isNull, reason: server.rejections.join('\n'));
    expect(report.ok, isTrue);
    return report;
  }

  Future<List<Map<String, Object?>>> select(
    String sql, [
    List<Object> arguments = const [],
  ]) async {
    final rows = await db
        .customSelect(
          sql,
          variables: [for (final argument in arguments) Variable(argument)],
        )
        .get();
    return [for (final row in rows) row.data];
  }

  Future<Map<String, Object?>> one(
    String table,
    String key, {
    String keyColumn = 'id',
  }) async {
    return (await select('SELECT * FROM "$table" WHERE "$keyColumn" = ?', [
      key,
    ])).single;
  }

  Future<int> count(String table, [String where = '1 = 1']) async {
    return (await select('SELECT COUNT(*) AS n FROM "$table" WHERE $where'))
            .single['n']!
        as int;
  }

  Future<String?> setting(String key) async {
    final rows = await select(
      'SELECT "value" FROM "settings" WHERE "key" = ?',
      [key],
    );
    return rows.firstOrNull?['value'] as String?;
  }

  /// An edit the way the app makes one: new values, a later `updated_at`, and
  /// the dirty flag.
  Future<void> edit(
    String table,
    String key,
    Map<String, Object?> values,
    DateTime at, {
    String keyColumn = 'id',
  }) {
    final sets = [
      for (final column in values.keys) '"$column" = ?',
      '"updated_at" = ?',
      '"dirty" = 1',
    ].join(', ');
    return db.customStatement(
      'UPDATE "$table" SET $sets WHERE "$keyColumn" = ?',
      [...values.values, at.toUtc().toIso8601String(), key],
    );
  }

  Future<void> addProfile({
    DateTime? at,
    double weightKg = 70,
    bool routeBackup = false,
  }) {
    return db
        .into(db.profiles)
        .insert(
          ProfilesCompanion.insert(
            weightKg: weightKg,
            birthYear: 2003,
            maxHeartRate: const Value(188),
            highCarbEnabled: const Value(true),
            routeBackup: Value(routeBackup),
            consentVersion: const Value(1),
            consentedAt: Value(t0.subtract(const Duration(days: 1))),
            updatedAt: at ?? t0,
          ),
        );
  }

  Future<void> addFood(
    String id, {
    String name = 'Kakanin',
    bool builtIn = false,
    DateTime? at,
  }) {
    return db
        .into(db.foods)
        .insert(
          FoodsCompanion.insert(
            id: id,
            builtIn: Value(builtIn),
            name: name,
            nameTl: const Value('Kakanin'),
            portionLabel: '1 piece',
            carbsG: 24.5,
            sodiumMg: const Value(60),
            isDrink: const Value(false),
            updatedAt: at ?? t0,
          ),
        );
  }

  Future<void> addPlan(
    String id, {
    String name = 'Antipolo loop',
    String? heatForecast,
    DateTime? at,
  }) {
    return db
        .into(db.ridePlans)
        .insert(
          RidePlansCompanion.insert(
            id: id,
            name: name,
            distanceKm: 62.5,
            climbM: 840,
            plannedDurationMin: 210,
            startTime: t0.add(const Duration(days: 1)),
            intensity: 'moderate',
            bottles: 2,
            bottleMl: 750,
            heatIndexC: const Value(36.5),
            heatBand: const Value('extreme_caution'),
            carbTargetGPerH: 60,
            fluidTargetMlPerH: 700,
            weatherLat: const Value(14.6),
            weatherLon: const Value(121.2),
            heatForecast: Value(heatForecast),
            updatedAt: at ?? t0,
          ),
        );
  }

  Future<void> addPlanItem(String id, String planId, String foodId) {
    return db
        .into(db.planItems)
        .insert(
          PlanItemsCompanion.insert(
            id: id,
            planId: planId,
            foodId: foodId,
            quantity: 2,
            updatedAt: t0,
          ),
        );
  }

  Future<void> addRide(
    String id, {
    String status = 'finished',
    String? planId,
    DateTime? at,
  }) {
    return db
        .into(db.rides)
        .insert(
          RidesCompanion.insert(
            id: id,
            planId: Value(planId),
            startedAt: t0,
            endedAt: Value(
              status == 'active' ? null : t0.add(const Duration(hours: 3)),
            ),
            movingSeconds: const Value(10200),
            distanceKm: const Value(61.8),
            climbM: const Value(835),
            energyKcalLow: const Value(1500),
            energyKcalHigh: const Value(1900),
            carbTargetG: const Value(180),
            fluidTargetMl: const Value(2100),
            fuelingScore: Value(status == 'active' ? null : 82),
            heatBand: const Value('caution'),
            ranOutOfEnergy: Value(status == 'active' ? null : false),
            stomachTrouble: const Value(null),
            status: Value(status),
            // The engine's working state: must never leave the phone.
            name: const Value('Sunday with the barkada'),
            setupJson: const Value('{"riderKg":70}'),
            engineJson: const Value('{"clock":10200}'),
            carbsG: const Value(165.5),
            fluidMl: const Value(1950),
            carbGPerH: const Value(58),
            fullyFueled: const Value(true),
            updatedAt: at ?? t0,
          ),
        );
  }

  Future<void> addCue(String id, String rideId, {DateTime? at}) {
    return db
        .into(db.cues)
        .insert(
          CuesCompanion.insert(
            id: id,
            rideId: rideId,
            rideClockS: 1200,
            issuedAt: t0.add(const Duration(minutes: 20)),
            kind: 'drink_sip',
            priority: 'drink',
            cueText: 'Sip now: three big gulps.',
            fluidMl: const Value(150),
            status: const Value('done'),
            assumed: const Value(true),
            engineId: const Value('c12'),
            updatedAt: at ?? t0,
          ),
        );
  }

  Future<void> addIntake(String id, String rideId, {String? foodId}) {
    return db
        .into(db.intakeLogs)
        .insert(
          IntakeLogsCompanion.insert(
            id: id,
            rideId: rideId,
            at: t0.add(const Duration(minutes: 40)),
            rideClockS: 2400,
            foodId: Value(foodId),
            carbsG: const Value(24.5),
            sodiumMg: const Value(60),
            source: 'cue',
            updatedAt: t0,
          ),
        );
  }

  Future<void> addWeight(String day, double kg, {DateTime? at}) {
    return db
        .into(db.weightLogs)
        .insert(
          WeightLogsCompanion.insert(
            loggedOn: day,
            weightKg: kg,
            updatedAt: at ?? t0,
          ),
        );
  }

  Future<void> addSweatTest(String id) {
    return db
        .into(db.sweatTests)
        .insert(
          SweatTestsCompanion.insert(
            id: id,
            testedAt: t0,
            weightBeforeKg: 70.2,
            weightAfterKg: 69.4,
            fluidDrunkMl: 500,
            durationMin: 60,
            heatIndexC: const Value(34),
            sweatRateLPerH: 1.3,
            updatedAt: t0,
          ),
        );
  }

  Future<void> addSamples(String rideId, int count) {
    return db.batch((batch) {
      batch.insertAll(db.rideSamples, [
        for (var second = 0; second < count; second++)
          RideSamplesCompanion.insert(
            rideId: rideId,
            tS: second,
            lat: 14.5995 + second / 100000,
            lon: 120.9842,
            altitudeM: const Value(41.5),
            speedMps: Value(second.isEven ? 6.9 : null),
            heartRate: const Value(142),
          ),
      ]);
    });
  }

  /// One row at least in every synced table, as a phone that has been used
  /// offline would have them: all dirty. The built-in food must already be on
  /// the server ([putBuiltInFood]), as the seed migration guarantees.
  Future<void> addEverything() async {
    await addProfile(weightKg: 70.456);
    await addSweatTest(sweat1);
    await addFood(food1);
    await addFood(builtInFood, name: 'Banana', builtIn: true);
    await addPlan(
      plan1,
      heatForecast: '[ {"h": 0, "hi": 31.5}, {"h": 1, "hi": 33} ]',
    );
    await addPlanItem(item1, plan1, food1);
    await addPlanItem(item2, plan1, builtInFood);
    await addRide(ride1, planId: plan1);
    await addCue(cue1, ride1);
    await addCue(cue2, ride1);
    await addIntake(intake1, ride1, foodId: food1);
    await addIntake(intake2, ride1);
    await addWeight('2026-05-09', 70.4);
    await addWeight('2026-05-10', 70.1);
  }

  /// How many rows of [addEverything] the server should accept: all of them
  /// but the built-in food.
  static const everythingPushed = 13;
}

/// The moment the test data was "edited".
final t0 = DateTime.utc(2026, 5, 10, 6, 30);

String uuid(int n) =>
    '00000000-0000-4000-8000-${n.toRadixString(16).padLeft(12, '0')}';

final food1 = uuid(0x101);
final food2 = uuid(0x102);
final plan1 = uuid(0x201);
final item1 = uuid(0x301);
final item2 = uuid(0x302);
final ride1 = uuid(0x401);
final ride2 = uuid(0x402);
final cue1 = uuid(0x501);
final cue2 = uuid(0x502);
final intake1 = uuid(0x601);
final intake2 = uuid(0x602);
final sweat1 = uuid(0x701);
const builtInFood = 'f00d0000-0000-4000-8000-000000000001';

void putBuiltInFood(FakeRemoteStore server) {
  server.put('foods', [
    {
      'id': builtInFood,
      'user_id': null,
      'name': 'Banana (lakatan or latundan)',
      'name_tl': 'Saging (lakatan o latundan)',
      'portion_label': '1 medium',
      'portion_label_tl': '1 katamtaman',
      'carbs_g': 23.0,
      'sodium_mg': 1,
      'fluid_ml': 0,
      'is_drink': false,
      'updated_at': '2026-01-01T00:00:00+00:00',
      'deleted_at': null,
    },
  ]);
}

Map<String, Object?> serverCue(String id, String rideId) => {
  'id': id,
  'ride_id': rideId,
  'ride_clock_s': 1200,
  'issued_at': '2026-05-10T06:50:00+00:00',
  'kind': 'drink_sip',
  'priority': 'drink',
  'text': 'Sip now: three big gulps.',
  'carbs_g': 0.0,
  'fluid_ml': 150,
  'status': 'done',
  'assumed': false,
  'updated_at': '2026-05-10T06:50:00+00:00',
  'deleted_at': null,
};

Map<String, Object?> serverWeight(String day, num kg, String updatedAt) => {
  'logged_on': day,
  'weight_kg': kg,
  'updated_at': updatedAt,
  'deleted_at': null,
};

void main() {
  // Every phone in these tests has a database, and an executor, of its own.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late FakeRemoteStore server;

  setUp(() => server = FakeRemoteStore());

  // -------------------------------------------------------------------------
  group('the sync rules agree with both schemas', () {
    test(
      'every table in AppDatabase.syncedTables has rules, in the same order',
      () {
        expect([
          for (final table in syncTables) table.name,
        ], AppDatabase.syncedTables);
      },
    );

    test('what is sent is exactly what the server defines, minus what the server writes', () {
      for (final table in syncTables) {
        final onServer = serverSchema[table.name]!;
        final sent = {
          for (final column in table.columns) column.name: column.type,
        };
        expect(
          sent.keys.toSet(),
          onServer.keys.toSet().difference(serverOwned),
          reason: '${table.name}: sent columns',
        );
        expect(
          sent.keys,
          hasLength(table.columns.length),
          reason: '${table.name}: a column twice',
        );
        for (final MapEntry(key: name, value: type) in sent.entries) {
          final allowed = switch (onServer[name]!.type) {
            PgType.uuid || PgType.text || PgType.date => SyncType.text,
            PgType.integer => SyncType.integer,
            PgType.numeric || PgType.float => SyncType.real,
            PgType.boolean => SyncType.boolean,
            PgType.timestamptz => SyncType.dateTime,
            PgType.jsonb => SyncType.json,
          };
          expect(type, allowed, reason: '${table.name}.$name');
        }
        for (final column in table.onConflict.split(',')) {
          expect(
            onServer,
            contains(column),
            reason: '${table.name}: conflict target',
          );
        }
      }
    });

    test('every synced column exists on the phone with the matching type, and what is left '
        'over is exactly the known phone-only columns', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      for (final table in syncTables) {
        final local = {
          for (final column
              in db.allTables
                  .singleWhere((t) => t.actualTableName == table.name)
                  .$columns)
            column.name: column.type,
        };
        for (final column in table.columns) {
          final expected = switch (column.type) {
            SyncType.text || SyncType.json => DriftSqlType.string,
            SyncType.integer => DriftSqlType.int,
            SyncType.real => DriftSqlType.double,
            SyncType.boolean => DriftSqlType.bool,
            SyncType.dateTime => DriftSqlType.dateTime,
          };
          expect(
            local[column.name],
            expected,
            reason: '${table.name}.${column.name}',
          );
        }
        expect(
          local.keys.toSet().difference({
            for (final column in table.columns) column.name,
          }),
          {'dirty', 'synced_at', ...?localOnly[table.name]},
          reason: '${table.name}: columns that stay on the phone',
        );
        expect(local, contains(table.key));
        expect(local, contains('updated_at'));
      }
    });

    test('the fake refuses what the server would refuse', () async {
      putBuiltInFood(server);
      final good = <String, Object?>{
        'logged_on': '2026-05-10',
        'weight_kg': 70.126,
        'updated_at': '2026-05-10T06:30:00.000Z',
        'deleted_at': null,
      };
      Future<void> refused(
        Map<String, Object?> row, {
        String onConflict = 'user_id,logged_on',
      }) {
        return expectLater(
          server.upsert('weight_logs', [row], onConflict: onConflict),
          throwsA(isA<RemoteStoreException>()),
        );
      }

      await refused({...good, 'user_id': FakeRemoteStore.riderId});
      await refused({...good, 'synced_at': '2026-05-10T06:30:00.000Z'});
      await refused({...good, 'dirty': 1});
      await refused({...good, 'weight_kg': null});
      await refused({...good, 'weight_kg': '70'});
      await refused({...good, 'updated_at': '2026-05-10T06:30:00.000'});
      await refused(good, onConflict: 'logged_on');
      expect(server.rows('weight_logs'), isEmpty);

      // Accepted, rounded, stamped; then the same edit again is stale.
      final stored = await server.upsert('weight_logs', [
        good,
      ], onConflict: 'user_id,logged_on');
      expect(stored.single['weight_kg'], 70.13);
      expect(stored.single['updated_at'], '2026-05-10T06:30:00+00:00');
      expect(stored.single['synced_at'], '2026-12-03T15:26:38.223456+00:00');
      expect(
        await server.upsert('weight_logs', [
          good,
        ], onConflict: 'user_id,logged_on'),
        isEmpty,
      );

      // Phone-only columns, a missing parent, an upsert onto a built-in, a
      // merging upsert of samples.
      for (final column in localOnly['rides']!) {
        await expectLater(
          server.upsert('rides', [
            {'id': ride1, column: null},
          ], onConflict: 'id'),
          throwsA(isA<RemoteStoreException>()),
          reason: 'rides.$column',
        );
      }
      await expectLater(
        server.upsert('cues', [
          {...serverCue(cue1, ride1), 'engine_id': 'c12'},
        ], onConflict: 'id'),
        throwsA(isA<RemoteStoreException>()),
      );
      await expectLater(
        server.upsert('cues', [serverCue(cue1, ride1)], onConflict: 'id'),
        throwsA(isA<RemoteStoreException>()),
        reason: 'the ride is not on the server',
      );
      final builtIn = server.row('foods', builtInFood)!
        ..remove('user_id')
        ..remove('synced_at')
        ..['updated_at'] = '2027-01-01T00:00:00Z';
      await expectLater(
        server.upsert('foods', [builtIn], onConflict: 'id'),
        throwsA(isA<RemoteStoreException>()),
        reason: 'a built-in is not the rider\'s to change',
      );
      await expectLater(
        server.upsert('ride_samples', [
          {'ride_id': ride1, 't_s': 0, 'lat': 14.6, 'lon': 121.0},
        ], onConflict: 'ride_id,t_s'),
        throwsA(isA<RemoteStoreException>()),
      );

      // The migration's CHECKs, with Postgres's rounding before them.
      Future<void> breaks(String table, Map<String, Object?> row) {
        return expectLater(
          server.upsert(table, [row], onConflict: 'id'),
          throwsA(
            isA<RemoteStoreException>().having((e) => e.code, 'code', '23514'),
          ),
          reason: '$row',
        );
      }

      final food = {
        'id': food2,
        'name': 'Turon',
        'name_tl': null,
        'portion_label': '1 piece',
        'portion_label_tl': null,
        'carbs_g': 30.0,
        'sodium_mg': 0,
        'fluid_ml': 0,
        'is_drink': false,
        'updated_at': '2026-05-10T06:30:00.000Z',
        'deleted_at': null,
      };
      await breaks('foods', {...food, 'name': 'x' * 61});
      await breaks('foods', {...food, 'name': 'a <b> c'});
      await breaks('foods', {...food, 'name': 'tab\u0085'});
      await breaks('foods', {...food, 'name': '   '});
      await breaks('foods', {...food, 'portion_label': 'y' * 41});
      await breaks('foods', {...food, 'carbs_g': 200.06});
      await breaks('foods', {
        ...food,
        'id': 'f00d0000-0000-4000-8000-000000000099',
      });
      await server.upsert('foods', [
        {...food, 'name': 'x' * 60, 'carbs_g': 200.04},
      ], onConflict: 'id');

      final sweat = {
        'id': sweat1,
        'tested_at': '2026-05-10T06:30:00.000Z',
        'weight_before_kg': 70.255,
        'weight_after_kg': 69.004,
        'fluid_drunk_ml': 500,
        'urine_ml': 0,
        'duration_min': 30,
        'heat_index_c': null,
        'sweat_rate_l_per_h': 3.5,
        'updated_at': '2026-05-10T06:30:00.000Z',
        'deleted_at': null,
      };
      // Stored as 70.26 and 69.00, which make 3.52 L/h, not 3.50.
      await breaks('sweat_tests', sweat);
      await server.upsert('sweat_tests', [
        {...sweat, 'sweat_rate_l_per_h': 3.52},
      ], onConflict: 'id');
    });
  });

  // -------------------------------------------------------------------------
  group('push', () {
    test('dirty rows go up parents first and come back clean; a second sync sends nothing', () async {
      putBuiltInFood(server);
      final phone = Phone(server);
      await phone.addEverything();

      final report = await phone.sync();
      expect(report.pushed, Phone.everythingPushed);

      // Parents before children: the order of AppDatabase.syncedTables.
      expect([
        for (final call in server.callsTo('upsert')) call.table,
      ], AppDatabase.syncedTables);
      for (final call in server.callsTo('upsert')) {
        final rules = syncTables.singleWhere(
          (table) => table.name == call.table,
        );
        expect(call.onConflict, rules.onConflict);
      }

      for (final table in AppDatabase.syncedTables) {
        expect(await phone.count(table), greaterThan(0), reason: table);
        expect(
          await phone.count(table, '"dirty" <> 0'),
          0,
          reason: '$table: still dirty',
        );
        final stamps = await phone.select('SELECT "synced_at" FROM "$table"');
        for (final row in stamps) {
          expect(
            row['synced_at'],
            matches(r'^2026-12-03T15:\d\d:\d\d\.\d+Z$'),
            reason: table,
          );
        }
      }
      expect(
        server.rows('profiles').single['user_id'],
        FakeRemoteStore.riderId,
      );
      expect(server.rows('cues'), hasLength(2));
      expect(server.rows('weight_logs'), hasLength(2));
      // The stamp stored locally is the server's, to the microsecond.
      final cue = await phone.one('cues', cue1);
      expect(
        DateTime.parse(cue['synced_at']! as String),
        DateTime.parse(server.row('cues', cue1)!['synced_at']! as String),
      );

      server.calls.clear();
      final again = await phone.sync();
      expect(again.pushed, 0);
      expect(again.pulled, 0);
      expect(server.callsTo('upsert'), isEmpty);
      expect(server.callsTo('insert'), isEmpty);
    });

    test('nothing the server must not see leaves the phone', () async {
      putBuiltInFood(server);
      final phone = Phone(server);
      await phone.addEverything();
      await phone.addSamples(ride1, 3);
      await phone.edit('profiles', 'me', {
        'route_backup': 1,
      }, t0.add(const Duration(minutes: 1)));
      await phone.sync();

      for (final table in AppDatabase.syncedTables) {
        final expected = serverSchema[table]!.keys.toSet().difference(
          serverOwned,
        );
        final sent = server.sent(table);
        expect(sent, isNotEmpty, reason: table);
        for (final row in sent) {
          expect(
            row.keys.toSet(),
            expected,
            reason: '$table: every row carries every column',
          );
          expect(row.keys, isNot(contains('user_id')));
          expect(row.keys, isNot(contains('synced_at')));
          expect(row.keys, isNot(contains('dirty')));
        }
      }
      expect(server.sent('profiles').single.keys, isNot(contains('id')));
      expect(server.sent('foods').single.keys, isNot(contains('built_in')));
      expect(server.sent('cues').first.keys, isNot(contains('engine_id')));
      for (final column in localOnly['rides']!) {
        expect(server.sent('rides').single.keys, isNot(contains(column)));
      }
      final samples = server.callsTo('insert', 'ride_samples').single;
      for (final row in samples.rows) {
        expect(row.keys.toSet(), {
          'ride_id',
          't_s',
          'lat',
          'lon',
          'altitude_m',
          'speed_mps',
          'heart_rate',
        });
      }
      // And none of the engine's working state is in anything that was sent.
      // (The ride's name is not working state: it is part of the ride's
      // results, and goes up with them since 0003_ride_results.sql.)
      final everything = jsonEncode([
        for (final call in server.calls) call.rows,
      ]);
      expect(server.sent('rides').single['name'], 'Sunday with the barkada');
      expect(everything, isNot(contains('riderKg')));
      expect(everything, isNot(contains('c12')));
    });

    test('values go up in the server\'s types', () async {
      putBuiltInFood(server);
      final phone = Phone(server);
      await phone.addEverything();
      await phone.sync();

      final profile = server.sent('profiles').single;
      expect(profile['high_carb_enabled'], isTrue);
      expect(profile['route_backup'], isFalse);
      expect(profile['birth_year'], 2003);
      // Rounded to the server's numeric(5,2) before it goes, so what is sent
      // is what is stored.
      expect(profile['weight_kg'], 70.46);
      expect(profile['updated_at'], '2026-05-10T06:30:00.000Z');
      expect(profile['consented_at'], '2026-05-09T06:30:00.000Z');
      expect(profile['deleted_at'], isNull);

      final plan = server.sent('ride_plans').single;
      expect(plan['heat_forecast'], [
        {'h': 0, 'hi': 31.5},
        {'h': 1, 'hi': 33},
      ]);
      expect(plan.containsKey('route_profile'), isTrue);
      expect(plan['route_profile'], isNull);

      final ride = server.sent('rides').single;
      expect(ride['ran_out_of_energy'], isFalse);
      expect(ride['stomach_trouble'], isNull);
      expect(server.sent('weight_logs').first['logged_on'], '2026-05-09');
      expect(server.sent('cues').first['text'], 'Sip now: three big gulps.');
    });

    test('a local JSON value that does not decode is sent as null', () async {
      final phone = Phone(server);
      await phone.addPlan(plan1, heatForecast: '[{"h": 0, ');
      await phone.sync();
      expect(server.sent('ride_plans').single['heat_forecast'], isNull);
    });

    test('rows go up in batches of at most 200', () async {
      final phone = Phone(server);
      for (var day = 0; day < 450; day++) {
        final date = DateTime.utc(2025, 1, 1).add(Duration(days: day));
        await phone.addWeight(date.toIso8601String().substring(0, 10), 70);
      }
      final report = await phone.sync();
      expect(report.pushed, 450);
      expect(
        [
          for (final call in server.callsTo('upsert', 'weight_logs'))
            call.rows.length,
        ],
        [200, 200, 50],
      );
      expect(await phone.count('weight_logs', '"dirty" <> 0'), 0);
    });

    test(
      'rows the server skips are offered once per sync, not for ever',
      () async {
        // 201 days the server already has, in a newer version.
        final days = [
          for (var day = 0; day < 201; day++)
            DateTime.utc(
              2025,
              1,
              1,
            ).add(Duration(days: day)).toIso8601String().substring(0, 10),
        ];
        server.put('weight_logs', [
          for (final day in days)
            serverWeight(day, 68.5, '2026-06-01T00:00:00+00:00'),
        ]);
        final phone = Phone(server);
        for (final day in days) {
          await phone.addWeight(day, 70);
        }

        final report = await phone.sync();
        expect(report.pushed, 0);
        expect(
          [
            for (final call in server.callsTo('upsert', 'weight_logs'))
              call.rows.length,
          ],
          [200, 1],
        );
        // The pull that followed settled every one of them.
        expect(report.pulled, 201);
        expect(
          await phone.count(
            'weight_logs',
            '"dirty" <> 0 OR "weight_kg" <> 68.5',
          ),
          0,
        );
      },
    );
  });

  // -------------------------------------------------------------------------
  group('pull', () {
    test('onto an empty phone: rows land in the phone\'s own form', () async {
      server.awkwardNumbers = true;
      putBuiltInFood(server);
      server.put('profiles', [
        {
          'weight_kg': 70, // a numeric that happens to be whole
          'birth_year': 2003.0, // an integer that arrives as a double
          'experience_level': 'intermediate',
          'max_heart_rate': 188.0,
          'units': 'metric',
          'language': 'tl',
          'high_carb_enabled': true,
          'cue_confirmation': 'tap_required',
          'route_backup': false,
          'consent_version': 1,
          'consented_at': '2026-05-09T14:30:00+08:00',
          'updated_at': '2026-05-10T06:30:00.5+00:00',
          'deleted_at': null,
        },
      ]);
      server.put('foods', [
        {
          'id': food1,
          'name': 'Suman sa lihiya',
          'name_tl': null,
          'portion_label': '1 piece',
          'portion_label_tl': null,
          'carbs_g': 35,
          'sodium_mg': 5.0,
          'fluid_ml': 0,
          'is_drink': false,
          'updated_at': '2026-05-10T06:30:00+00:00',
          'deleted_at': null,
        },
      ]);
      server.put('ride_plans', [
        {
          'id': plan1,
          'name': 'Antipolo loop',
          'distance_km': 62.5,
          'climb_m': 840,
          'planned_duration_min': 210,
          'start_time': '2026-05-11T06:30:00+00:00',
          'intensity': 'moderate',
          'bottles': 2,
          'bottle_ml': 750,
          'heat_index_c': 36.5,
          'heat_band': 'extreme_caution',
          'carb_target_g_per_h': 60,
          'fluid_target_ml_per_h': 700,
          'weather_lat': 14.6,
          'weather_lon': 121.2,
          'heat_forecast': [
            {'h': 0, 'hi': 31.5},
          ],
          'route_profile': null,
          'updated_at': '2026-05-10T06:30:00+00:00',
          'deleted_at': null,
        },
      ]);
      server.put('rides', [
        {
          'id': ride1,
          'plan_id': plan1,
          'started_at': '2026-05-10T06:30:00+00:00',
          'ended_at': '2026-05-10T09:30:00.123456+00:00',
          'moving_seconds': 10200,
          'distance_km': 61.8,
          'climb_m': 835,
          'energy_kcal_low': 1500,
          'energy_kcal_high': 1900,
          'carb_target_g': 180,
          'fluid_target_ml': 2100,
          'fueling_score': 82,
          'heat_band': 'caution',
          'ran_out_of_energy': true,
          'stomach_trouble': null,
          'lesson': 'drink_earlier',
          'status': 'finished',
          'name': null,
          'carbs_g': 165.5,
          'fluid_ml': 1950, // a numeric that happens to be whole
          'carb_g_per_h': 58.0, // an integer that arrives as a double
          'fully_fueled': true,
          'updated_at': '2026-05-10T09:31:00+00:00',
          'deleted_at': null,
        },
      ]);
      server.put('cues', [serverCue(cue1, ride1)]);
      server.put('weight_logs', [
        serverWeight('2026-05-10', 70, '2026-05-10T06:30:00+00:00'),
      ]);

      final phone = Phone(server);
      final report = await phone.sync();
      expect(report.pushed, 0);
      expect(report.pulled, 7);

      final profile = (await phone.select(
        'SELECT *, typeof("weight_kg") AS t_weight, typeof("birth_year") AS t_year, '
        'typeof("max_heart_rate") AS t_hr, typeof("high_carb_enabled") AS t_flag FROM "profiles"',
      )).single;
      expect(profile['id'], 'me');
      expect(profile['weight_kg'], 70.0);
      expect(profile['t_weight'], 'real');
      expect(profile['birth_year'], 2003);
      expect(profile['t_year'], 'integer');
      expect(profile['t_hr'], 'integer');
      expect(profile['high_carb_enabled'], 1);
      expect(profile['t_flag'], 'integer');
      expect(profile['route_backup'], 0);
      expect(profile['language'], 'tl');
      expect(profile['consented_at'], '2026-05-09T06:30:00.000Z');
      expect(profile['updated_at'], '2026-05-10T06:30:00.500Z');
      expect(profile['deleted_at'], isNull);
      expect(profile['dirty'], 0);
      expect(profile['synced_at'], '2026-12-03T15:26:38.223456Z');

      // The same rows through the app's own typed API.
      final typedProfile = await phone.db.select(phone.db.profiles).getSingle();
      expect(typedProfile.id, Profiles.me);
      expect(typedProfile.birthYear, 2003);
      expect(typedProfile.highCarbEnabled, isTrue);
      expect(typedProfile.dirty, isFalse);
      expect(typedProfile.updatedAt, DateTime.utc(2026, 5, 10, 6, 30, 0, 500));
      expect(typedProfile.updatedAt.isUtc, isTrue);

      final foods = await phone.select(
        'SELECT "id", "built_in", "carbs_g", typeof("carbs_g") AS t_carbs, "sodium_mg", '
        'typeof("sodium_mg") AS t_sodium, "is_drink", "dirty" FROM "foods" ORDER BY "id"',
      );
      expect(foods, hasLength(2));
      expect(foods[0]['id'], food1);
      expect(foods[0]['built_in'], 0, reason: 'the rider\'s own food');
      expect(foods[0]['t_carbs'], 'real');
      expect(foods[0]['t_sodium'], 'integer');
      expect(foods[0]['sodium_mg'], 5);
      expect(foods[1]['id'], builtInFood);
      expect(foods[1]['built_in'], 1, reason: 'no owner on the server');
      expect(foods.map((food) => food['dirty']), everyElement(0));

      final plan = await phone.one('ride_plans', plan1);
      expect(plan['heat_forecast'], '[{"h":0,"hi":31.5}]');
      expect(plan['route_profile'], isNull);
      expect(plan['start_time'], '2026-05-11T06:30:00.000Z');

      final ride = await phone.one('rides', ride1);
      expect(ride['ran_out_of_energy'], 1);
      expect(ride['stomach_trouble'], isNull);
      expect(ride['ended_at'], '2026-05-10T09:30:00.123456Z');
      expect(ride['status'], 'finished');
      // The ride's results come with it; a ride with no name of its own has
      // the phone's "no name", ''.
      expect(ride['name'], '');
      expect(ride['carbs_g'], 165.5);
      expect(ride['fluid_ml'], 1950.0);
      expect(ride['carb_g_per_h'], 58);
      expect(ride['fully_fueled'], 1);
      // New to this phone: the phone-only columns take their defaults.
      expect(ride['setup_json'], isNull);
      expect(ride['engine_json'], isNull);
      expect(
        (await phone.db.select(phone.db.rides).getSingle()).ranOutOfEnergy,
        isTrue,
      );

      final cue = await phone.one('cues', cue1);
      expect(cue['engine_id'], '');
      expect(cue['assumed'], 0);
      expect(cue['text'], 'Sip now: three big gulps.');

      final weight = await phone.one(
        'weight_logs',
        '2026-05-10',
        keyColumn: 'logged_on',
      );
      expect(weight['logged_on'], '2026-05-10');
      expect(weight['weight_kg'], 70.0);

      // Every timestamp on the phone is in the phone's form.
      for (final table in syncTables) {
        final stamps = [
          for (final column in table.columns)
            if (column.type == SyncType.dateTime) column.name,
          'synced_at',
        ];
        for (final row in await phone.select('SELECT * FROM "${table.name}"')) {
          for (final column in stamps) {
            expect(
              row[column],
              anyOf(isNull, endsWith('Z')),
              reason: '${table.name}.$column',
            );
          }
        }
      }
      expect(server.callsTo('changedSince', 'ride_samples'), isEmpty);
    });

    test('a quiet sync writes nothing, although the overlap reads the latest rows again', () async {
      putBuiltInFood(server);
      server.put('weight_logs', [
        serverWeight('2026-05-10', 70.1, '2026-05-10T06:30:00+00:00'),
      ]);
      final phone = Phone(server);
      expect((await phone.sync()).pulled, 2);

      final cursor = await phone.setting(SyncService.cursorKey('weight_logs'));
      expect(cursor, '2026-12-03T15:26:38.223456Z');

      server.calls.clear();
      final again = await phone.sync();
      expect(again.pulled, 0);
      final read = server.callsTo('changedSince', 'weight_logs').single;
      expect(
        read.after,
        '2026-12-03T15:26:28.223456Z',
        reason: 'ten seconds before the cursor',
      );
      expect(read.returned, 1, reason: 'the row was read again');
      expect(await phone.count('weight_logs'), 1);
      expect(await phone.setting(SyncService.cursorKey('weight_logs')), cursor);
    });

    test('a row that became visible late, stamped before the cursor, is still picked up', () async {
      server.put('weight_logs', [
        serverWeight('2026-05-10', 70.1, '2026-05-10T06:30:00+00:00'),
      ]);
      final phone = Phone(server);
      await phone.sync();
      final cursor = DateTime.parse(
        (await phone.setting(SyncService.cursorKey('weight_logs')))!,
      );

      // A transaction that began three seconds before the cursor's and
      // committed after the pull.
      server.put('weight_logs', [
        serverWeight('2026-05-09', 70.4, '2026-05-09T06:30:00+00:00'),
      ], stamp: cursor.subtract(const Duration(seconds: 3)));
      expect((await phone.sync()).pulled, 1);
      expect(await phone.count('weight_logs'), 2);
      // The cursor never moves backwards.
      expect(
        DateTime.parse(
          (await phone.setting(SyncService.cursorKey('weight_logs')))!,
        ),
        cursor,
      );
    });

    test('more than a page: every row arrives once, although batches share a stamp', () async {
      // 1203 cues written as the phone's own pushes are: 200 to a statement,
      // each statement one stamp. Pages of 500 end in the middle of a batch.
      server.step = const Duration(seconds: 6);
      final ids = [for (var n = 0; n < 1203; n++) uuid(0x10000 + n)];
      for (var start = 0; start < ids.length; start += 200) {
        server.put('cues', [
          for (final id in ids.skip(start).take(200)) serverCue(id, ride1),
        ]);
      }
      final phone = Phone(server);

      final report = await phone.sync();
      expect(report.pulled, 1203);
      expect(await phone.count('cues'), 1203);
      final local = await phone.select('SELECT "id" FROM "cues" ORDER BY "id"');
      expect([for (final row in local) row['id']], ids);

      final reads = server.callsTo('changedSince', 'cues').toList();
      expect([for (final read in reads) read.limit], [500, 500, 500]);
      expect([for (final read in reads) read.returned], [500, 500, 403]);
      expect(reads[0].after, isNull);
      // Each later request starts before the batch the previous page cut.
      expect(reads[1].after, '2026-12-03T15:26:43.223456+00:00');
      expect(reads[2].after, '2026-12-03T15:26:55.223456+00:00');
      expect(
        await phone.setting(SyncService.cursorKey('cues')),
        '2026-12-03T15:27:13.223456Z',
      );

      // The overlap reads the last two batches again and changes nothing.
      server.calls.clear();
      final again = await phone.sync();
      expect(again.pulled, 0);
      expect(server.callsTo('changedSince', 'cues').single.returned, 203);
      expect(await phone.count('cues'), 1203);
    });

    test(
      'more rows under one stamp than a page holds are still all pulled',
      () async {
        server.put('cues', [
          for (var n = 0; n < 700; n++) serverCue(uuid(0x20000 + n), ride1),
        ]);
        final phone = Phone(server);
        expect((await phone.sync()).pulled, 700);
        expect(await phone.count('cues'), 700);
        expect(
          [
            for (final read in server.callsTo('changedSince', 'cues'))
              read.limit,
          ],
          [500, 1000],
        );
      },
    );

    test('the cursor only moves once its page is stored', () async {
      final ids = [for (var n = 0; n < 900; n++) uuid(0x30000 + n)];
      for (var start = 0; start < ids.length; start += 300) {
        server.put('cues', [
          for (final id in ids.skip(start).take(300)) serverCue(id, ride1),
        ]);
      }
      final phone = Phone(server);
      server.failWith = (call) =>
          call.op == 'changedSince' &&
              call.table == 'cues' &&
              call.after != null
          ? const SocketException('offline')
          : null;

      final report = await phone.service.sync();
      expect(report.ok, isFalse);
      expect(report.pulled, 500);
      expect(await phone.count('cues'), 500);
      // The first page held two stamps; the cursor is the later of those, not
      // anything from the page that never arrived.
      expect(
        await phone.setting(SyncService.cursorKey('cues')),
        '2026-12-03T15:26:38.223456Z',
      );

      server.failWith = null;
      expect((await phone.sync()).pulled, 400);
      expect(await phone.count('cues'), 900);
    });

    test('a value the phone cannot store stops the sync and names the column, not the value', () async {
      server.put('weight_logs', [
        serverWeight('2026-05-10', 70.1, 'half past six, secretly'),
      ]);
      final phone = Phone(server);
      final report = await phone.service.sync();
      expect(report.error, contains('weight_logs.updated_at'));
      expect(report.error, isNot(contains('secretly')));
      expect(await phone.count('weight_logs'), 0);
      expect(await phone.setting(SyncService.cursorKey('weight_logs')), isNull);
    });

    test('a pull wakes Drift streams that watch the table', () async {
      final phone = Phone(server);
      final counts = StreamIterator(
        phone.db.select(phone.db.weightLogs).watch().map((rows) => rows.length),
      );
      addTearDown(counts.cancel);
      expect(await counts.moveNext(), isTrue);
      expect(counts.current, 0);

      server.put('weight_logs', [
        serverWeight('2026-05-10', 70.1, '2026-05-10T06:30:00+00:00'),
      ]);
      await phone.sync();
      // Without a notification the stream stays silent and this times out.
      while (counts.current != 1) {
        expect(
          await counts.moveNext().timeout(const Duration(seconds: 5)),
          isTrue,
        );
      }
    });
  });

  // -------------------------------------------------------------------------
  group('two phones', () {
    late Phone a;
    late Phone b;

    /// Both phones hold the same clean plan.
    setUp(() async {
      a = Phone(server);
      b = Phone(server);
      await a.addPlan(plan1, name: 'Original');
      await a.sync();
      await b.sync();
      expect((await b.one('ride_plans', plan1))['name'], 'Original');
    });

    Future<Object?> nameOn(Phone phone) async =>
        (await phone.one('ride_plans', plan1))['name'];

    test('the newer edit wins when it is pushed second', () async {
      await a.edit('ride_plans', plan1, {
        'name': 'Older, from A',
      }, t0.add(const Duration(hours: 1)));
      await b.edit('ride_plans', plan1, {
        'name': 'Newer, from B',
      }, t0.add(const Duration(hours: 2)));
      await a.sync();
      await b.sync();
      await a.sync();

      expect(server.row('ride_plans', plan1)!['name'], 'Newer, from B');
      expect(await nameOn(a), 'Newer, from B');
      expect(await nameOn(b), 'Newer, from B');
      expect(await a.count('ride_plans', '"dirty" <> 0'), 0);
      expect(await b.count('ride_plans', '"dirty" <> 0'), 0);
    });

    test('the newer edit wins when it is pushed first: the stale push is skipped and replaced', () async {
      await a.edit('ride_plans', plan1, {
        'name': 'Newer, from A',
      }, t0.add(const Duration(hours: 2)));
      await b.edit('ride_plans', plan1, {
        'name': 'Older, from B',
      }, t0.add(const Duration(hours: 1)));
      await a.sync();

      final report = await b.sync();
      expect(report.pushed, 0, reason: 'the server skipped it');
      expect(report.pulled, 1);
      expect(server.row('ride_plans', plan1)!['name'], 'Newer, from A');
      expect(await nameOn(b), 'Newer, from A');
      final row = await b.one('ride_plans', plan1);
      expect(row['dirty'], 0);
      expect(row['updated_at'], '2026-05-10T08:30:00.000Z');

      // Compared as instants, not as text: an offset form of an earlier time
      // sorts after "…Z" as a string.
      await b.db.customStatement(
        'UPDATE "ride_plans" SET "name" = ?, "updated_at" = ?, "dirty" = 1 WHERE "id" = ?',
        ['Older again, from B', '2026-05-10T15:00:00.000+08:00', plan1],
      );
      await b.sync();
      expect(await nameOn(b), 'Newer, from A');
    });

    test('an equal updated_at settles on the server\'s row and stops being offered', () async {
      final sameMoment = t0.add(const Duration(hours: 3));
      await a.edit('ride_plans', plan1, {'name': 'From A'}, sameMoment);
      await b.edit('ride_plans', plan1, {'name': 'From B'}, sameMoment);
      await a.sync();

      final report = await b.sync();
      expect(report.pushed, 0);
      expect(await nameOn(b), 'From A');
      expect((await b.one('ride_plans', plan1))['dirty'], 0);

      server.calls.clear();
      await b.sync();
      await b.sync();
      expect(
        server.callsTo('upsert'),
        isEmpty,
        reason: 'nothing left to offer',
      );
    });

    test('a stale edit to a row pulled long ago is replaced too, not offered for ever', () async {
      await a.edit('ride_plans', plan1, {
        'name': 'From A',
      }, t0.add(const Duration(hours: 2)));
      await a.sync();
      await b.sync();
      // Much later, another plan moves B's cursor far past that row.
      server.clock = server.clock.add(const Duration(hours: 1));
      await a.addPlan(uuid(0x202), name: 'Another');
      await a.sync();
      await b.sync();

      // B's clock is behind A's: its edit is stamped before the one it has.
      await b.edit('ride_plans', plan1, {
        'name': 'From B',
      }, t0.add(const Duration(hours: 1)));
      server.calls.clear();
      final report = await b.sync();
      expect(report.pushed, 0, reason: 'the server skipped it');
      expect(report.pulled, 1);
      expect(await nameOn(b), 'From A');
      expect((await b.one('ride_plans', plan1))['dirty'], 0);
      final reads = server.callsTo('changedSince', 'ride_plans').toList();
      expect(reads, hasLength(2));
      expect(
        reads[0].returned,
        1,
        reason: 'reading on from the cursor meets only the other plan',
      );
      expect(
        reads[1].after,
        '2026-12-03T15:26:28.223456Z',
        reason: 'so it goes back to ten seconds before the row was last seen',
      );

      server.calls.clear();
      await b.sync();
      expect(server.callsTo('upsert'), isEmpty);
      expect(server.callsTo('changedSince', 'ride_plans'), hasLength(1));
    });

    test('a soft delete travels in both directions', () async {
      await a.addWeight('2026-05-10', 70.1);
      await a.sync();
      await b.sync();

      final deletedAt = t0.add(const Duration(hours: 5));
      await a.edit('ride_plans', plan1, {
        'deleted_at': deletedAt.toIso8601String(),
      }, deletedAt);
      await a.sync();
      expect(
        server.row('ride_plans', plan1)!['deleted_at'],
        '2026-05-10T11:30:00+00:00',
      );
      await b.sync();
      final onB = await b.one('ride_plans', plan1);
      expect(onB['deleted_at'], '2026-05-10T11:30:00.000Z');
      expect(onB['dirty'], 0);

      await b.edit(
        'weight_logs',
        '2026-05-10',
        {'deleted_at': deletedAt.toIso8601String()},
        deletedAt,
        keyColumn: 'logged_on',
      );
      await b.sync();
      await a.sync();
      final onA = await a.one(
        'weight_logs',
        '2026-05-10',
        keyColumn: 'logged_on',
      );
      expect(onA['deleted_at'], '2026-05-10T11:30:00.000Z');
      expect(
        await a.count('weight_logs'),
        1,
        reason: 'the row stays, as a tombstone',
      );
    });

    test('a ride edited elsewhere keeps this phone\'s own columns', () async {
      await a.addRide(ride1);
      await a.addCue(cue1, ride1);
      await a.sync();
      await b.sync();
      // On B the ride is new: its results come along, the engine's working
      // state takes its defaults.
      final onB = await b.one('rides', ride1);
      expect(onB['name'], 'Sunday with the barkada');
      expect(onB['carbs_g'], 165.5);
      expect(onB['setup_json'], isNull);
      expect((await b.one('cues', cue1))['engine_id'], '');

      await b.edit('rides', ride1, {
        'lesson': 'drink_earlier',
      }, t0.add(const Duration(hours: 4)));
      await b.edit('cues', cue1, {
        'status': 'skipped',
      }, t0.add(const Duration(hours: 4)));
      await b.sync();
      expect((await a.sync()).pulled, 2);

      final ride = await a.one('rides', ride1);
      expect(ride['lesson'], 'drink_earlier');
      expect(ride['name'], 'Sunday with the barkada');
      expect(ride['setup_json'], '{"riderKg":70}');
      expect(ride['engine_json'], '{"clock":10200}');
      expect(ride['carbs_g'], 165.5);
      expect(ride['fluid_ml'], 1950.0);
      expect(ride['carb_g_per_h'], 58);
      expect(ride['fully_fueled'], 1);
      final cue = await a.one('cues', cue1);
      expect(cue['status'], 'skipped');
      expect(cue['engine_id'], 'c12');
    });
  });

  // -------------------------------------------------------------------------
  group('edge rules', () {
    test('an edit made while the push is in flight stays dirty and goes up next time', () async {
      final phone = Phone(server);
      await phone.addPlan(plan1, name: 'Before');
      server.onUpsert = (table) async {
        if (table == 'ride_plans') {
          await phone.edit('ride_plans', plan1, {
            'name': 'During',
          }, t0.add(const Duration(minutes: 5)));
        }
      };

      final report = await phone.sync();
      expect(report.pushed, 1, reason: 'the server did store what was sent');
      expect(server.row('ride_plans', plan1)!['name'], 'Before');
      var row = await phone.one('ride_plans', plan1);
      expect(
        row['name'],
        'During',
        reason: 'the pull must not undo the newer local edit',
      );
      expect(row['dirty'], 1);
      expect(row['synced_at'], isNull);
      expect(row['updated_at'], '2026-05-10T06:35:00.000Z');

      server.onUpsert = null;
      expect((await phone.sync()).pushed, 1);
      expect(server.row('ride_plans', plan1)!['name'], 'During');
      row = await phone.one('ride_plans', plan1);
      expect(row['dirty'], 0);
      expect(row['synced_at'], isNotNull);
    });

    test('a ride in progress stays on the phone, with its cues and logs, until it is finished', () async {
      final phone = Phone(server);
      await phone.addRide(ride1, status: 'active');
      await phone.addCue(cue1, ride1);
      await phone.addIntake(intake1, ride1);
      await phone.addRide(ride2);
      await phone.addCue(cue2, ride2);

      final during = await phone.sync();
      expect(during.pushed, 2);
      expect([for (final row in server.sent('rides')) row['id']], [ride2]);
      expect([for (final row in server.sent('cues')) row['id']], [cue2]);
      expect(server.sent('intake_logs'), isEmpty);
      expect((await phone.one('rides', ride1))['dirty'], 1);
      expect((await phone.one('cues', cue1))['dirty'], 1);
      expect((await phone.one('intake_logs', intake1))['dirty'], 1);

      final finishedAt = t0.add(const Duration(hours: 3));
      await phone.edit('rides', ride1, {
        'status': 'finished',
        'ended_at': finishedAt.toIso8601String(),
      }, finishedAt);
      final after = await phone.sync();
      expect(after.pushed, 3);
      expect(server.row('rides', ride1)!['status'], 'finished');
      expect(server.row('cues', cue1), isNotNull);
      expect(server.row('intake_logs', intake1), isNotNull);
      for (final table in ['rides', 'cues', 'intake_logs']) {
        expect(await phone.count(table, '"dirty" <> 0'), 0, reason: table);
      }
    });

    test('built-in foods are never pushed, even when dirty; the flag is cleared instead', () async {
      putBuiltInFood(server);
      final phone = Phone(server);
      await phone.addFood(
        builtInFood,
        name: 'Banana, edited by mistake',
        builtIn: true,
      );
      await phone.addFood(food1, name: 'Lola\'s biko');
      expect((await phone.one('foods', builtInFood))['dirty'], 1);

      final report = await phone.sync();
      expect(report.pushed, 1);
      expect([for (final row in server.sent('foods')) row['id']], [food1]);
      final builtIn = await phone.one('foods', builtInFood);
      expect(builtIn['dirty'], 0);
      expect(builtIn['built_in'], 1);
      // With nothing unsent left, the server's version of it came down.
      expect(builtIn['name'], 'Banana (lakatan or latundan)');
      expect(server.row('foods', builtInFood)!['user_id'], isNull);
      expect((await phone.one('foods', food1))['built_in'], 0);
    });
  });

  // -------------------------------------------------------------------------
  group('GPS samples', () {
    Future<Phone> phoneWithTrack({
      required bool routeBackup,
      int samples = 5,
    }) async {
      final phone = Phone(server);
      await phone.addProfile(routeBackup: routeBackup);
      await phone.addRide(ride1);
      await phone.addSamples(ride1, samples);
      return phone;
    }

    test('none is sent while route backup is off', () async {
      final phone = await phoneWithTrack(routeBackup: false);
      await phone.sync();
      await phone.sync();
      expect(server.callsTo('insert'), isEmpty);
      expect(server.rows('ride_samples'), isEmpty);
      expect(await phone.count('ride_samples', '"uploaded" <> 0'), 0);
      expect(
        server.row('rides', ride1),
        isNotNull,
        reason: 'the ride itself did sync',
      );
    });

    test('none is sent without a profile, or with a deleted one', () async {
      final phone = Phone(server);
      await phone.addRide(ride1);
      await phone.addSamples(ride1, 5);
      await phone.sync();
      expect(server.callsTo('insert'), isEmpty);

      await phone.addProfile(routeBackup: true);
      final deletedAt = t0.add(const Duration(minutes: 1));
      await phone.edit('profiles', 'me', {
        'deleted_at': deletedAt.toIso8601String(),
      }, deletedAt);
      await phone.sync();
      expect(server.callsTo('insert'), isEmpty);
      expect(server.rows('ride_samples'), isEmpty);
    });

    test(
      'with route backup on they are sent once, in batches of at most 500',
      () async {
        final phone = await phoneWithTrack(routeBackup: true, samples: 1201);
        final report = await phone.sync();
        expect(
          report.pushed,
          2,
          reason: 'the profile and the ride; samples are not counted',
        );

        final inserts = server.callsTo('insert').toList();
        expect([
          for (final call in inserts) call.table,
        ], everyElement('ride_samples'));
        expect([
          for (final call in inserts) call.onConflict,
        ], everyElement('ride_id,t_s'));
        expect([for (final call in inserts) call.rows.length], [500, 500, 201]);
        expect(server.rows('ride_samples'), hasLength(1201));
        final first = server
            .rows('ride_samples')
            .firstWhere((row) => row['t_s'] == 0);
        expect(first, containsPair('ride_id', ride1));
        expect(first, containsPair('lat', 14.5995));
        expect(first, containsPair('altitude_m', 41.5));
        expect(first, containsPair('speed_mps', 6.9));
        expect(first, containsPair('heart_rate', 142));
        expect(
          server
              .rows('ride_samples')
              .firstWhere((row) => row['t_s'] == 1)['speed_mps'],
          isNull,
        );
        expect(await phone.count('ride_samples', '"uploaded" = 0'), 0);

        server.calls.clear();
        await phone.sync();
        expect(
          server.callsTo('insert'),
          isEmpty,
          reason: 'nothing is sent twice',
        );
        expect(
          server.callsTo('changedSince', 'ride_samples'),
          isEmpty,
          reason: 'and none is ever pulled',
        );
      },
    );

    test(
      'none is sent for a ride the server does not have, or a deleted one',
      () async {
        final phone = Phone(server);
        await phone.addProfile(routeBackup: true);
        await phone.addRide(ride1, status: 'active');
        await phone.addSamples(ride1, 5);
        await phone.addRide(ride2);
        await phone.addSamples(ride2, 5);
        final deletedAt = t0.add(const Duration(minutes: 1));
        await phone.edit('rides', ride2, {
          'deleted_at': deletedAt.toIso8601String(),
        }, deletedAt);

        await phone.sync();
        expect(server.callsTo('insert'), isEmpty);

        // A ride whose own push failed is not on the server either.
        final finishedAt = t0.add(const Duration(hours: 3));
        await phone.edit('rides', ride1, {
          'status': 'finished',
          'ended_at': finishedAt.toIso8601String(),
        }, finishedAt);
        server.failWith = (call) => call.op == 'upsert' && call.table == 'rides'
            ? StateError('no')
            : null;
        expect((await phone.service.sync()).ok, isFalse);
        expect(server.callsTo('insert'), isEmpty);

        server.failWith = null;
        await phone.sync();
        expect(
          {for (final row in server.rows('ride_samples')) row['ride_id']},
          {ride1},
        );
        expect(server.rows('ride_samples'), hasLength(5));
      },
    );

    test(
      'consent withdrawn on another phone is honoured before anything is sent',
      () async {
        final phone = await phoneWithTrack(routeBackup: true);
        // The profile is on the server, and the other phone has it.
        final other = Phone(server);
        await phone.db.customStatement(
          'UPDATE "ride_samples" SET "uploaded" = 1',
        );
        await phone.sync();
        await other.sync();
        await phone.db.customStatement(
          'UPDATE "ride_samples" SET "uploaded" = 0',
        );

        await other.edit('profiles', 'me', {
          'route_backup': 0,
        }, t0.add(const Duration(hours: 1)));
        await other.sync();

        await phone.sync();
        expect((await phone.one('profiles', 'me'))['route_backup'], 0);
        expect(server.callsTo('insert'), isEmpty);
        expect(server.rows('ride_samples'), isEmpty);
      },
    );
  });

  // -------------------------------------------------------------------------
  group('rows the server would refuse', () {
    late FakeRemoteStore server;
    setUp(() => server = FakeRemoteStore());

    test('rows saved before the app matched the server go up inside its '
        'rules, and every table after them still syncs', () async {
      final phone = Phone(server);
      await phone.addProfile();
      // What earlier versions let a rider save: an 80-character name with
      // markup in it, a 46-character portion, a 650 km brevet plan, and a
      // sweat test weighed to three decimals.
      const longName =
          'Homemade rice cake with peanut butter and honey, wrapped x <2 pcs>';
      await phone.addFood(food1, name: longName);
      await phone.edit('foods', food1, {
        'portion_label': 'one wrapped square slice, about a palm in size',
      }, t0);
      await phone.addPlan(plan1, name: 'Brevet <600>');
      await phone.edit('ride_plans', plan1, {'distance_km': 650.0}, t0);
      await phone.addPlanItem(item1, plan1, food1);
      await phone.db.customStatement(
        'INSERT INTO "sweat_tests" ("id", "tested_at", "weight_before_kg", '
        '"weight_after_kg", "fluid_drunk_ml", "urine_ml", "duration_min", '
        '"sweat_rate_l_per_h", "updated_at", "dirty") '
        'VALUES (?, ?, 70.255, 69.004, 500, 0, 30, 3.5, ?, 1)',
        [sweat1, t0.toIso8601String(), t0.toIso8601String()],
      );
      await phone.addRide(ride1, planId: plan1);
      await phone.addCue(cue1, ride1);
      await phone.edit('cues', cue1, {'text': 'Eat one $longName now.'}, t0);
      await phone.addWeight('2026-05-10', 70.1);

      await phone.sync();
      expect(server.rejections, isEmpty);

      final food = server.row('foods', food1)!;
      expect((food['name']! as String).length, lessThanOrEqualTo(60));
      expect(food['name'], isNot(contains(RegExp('[<>]'))));
      expect(food['name'], startsWith('Homemade rice cake with peanut butter'));
      expect((food['portion_label']! as String).length, lessThanOrEqualTo(40));
      final plan = server.row('ride_plans', plan1)!;
      expect(plan['distance_km'], 600.0);
      expect(plan['name'], 'Brevet 600');
      final sweat = server.row('sweat_tests', sweat1)!;
      expect(sweat['weight_before_kg'], 70.26);
      expect(sweat['weight_after_kg'], 69.0);
      expect(sweat['sweat_rate_l_per_h'], 3.52);
      expect(server.row('cues', cue1)!['text'], isNot(contains('<')));
      // Everything after the refused tables went up too.
      expect(server.row('plan_items', item1), isNotNull);
      expect(server.row('rides', ride1), isNotNull);
      expect(server.rows('weight_logs'), hasLength(1));

      // The phone settles on the server's copy and has nothing left to send.
      final local = await phone.one('foods', food1);
      expect(local['name'], food['name']);
      expect(local['portion_label'], food['portion_label']);
      expect((await phone.one('ride_plans', plan1))['distance_km'], 600.0);
      expect(
        (await phone.one('sweat_tests', sweat1))['sweat_rate_l_per_h'],
        3.52,
      );
      for (final table in AppDatabase.syncedTables) {
        expect(await phone.count(table, '"dirty" = 1'), 0, reason: table);
      }
      final calls = server.calls.length;
      await phone.sync();
      expect(server.callsTo('upsert').skip(calls), isEmpty);
    });

    test('a GPS sample faster than the server allows still goes up', () async {
      final phone = Phone(server);
      await phone.addProfile(routeBackup: true);
      await phone.addRide(ride1);
      await phone.addSamples(ride1, 2);
      await phone.db.customStatement(
        'UPDATE "ride_samples" SET "speed_mps" = 55.0 WHERE "t_s" = 0',
      );
      await phone.sync();
      expect(server.rows('ride_samples'), hasLength(2));
    });
  });

  group('a second phone', () {
    test('a fresh phone ends up with the same synced columns as the phone that pushed', () async {
      putBuiltInFood(server);
      final first = Phone(server);
      await first.addEverything();
      await first.addRide(ride2, status: 'discarded');
      await first.addWeight('2026-05-08', 70.2);
      final deletedAt = t0.add(const Duration(hours: 1));
      await first.edit(
        'weight_logs',
        '2026-05-08',
        {'deleted_at': deletedAt.toIso8601String()},
        deletedAt,
        keyColumn: 'logged_on',
      );
      await first.sync();

      final fresh = Phone(server);
      await fresh.sync();

      for (final table in AppDatabase.syncedTables) {
        final info = first.db.allTables.singleWhere(
          (t) => t.actualTableName == table,
        );
        final compared = [
          for (final column in info.$columns)
            if (!const {'dirty', 'synced_at'}.contains(column.name) &&
                !(localOnly[table]?.contains(column.name) ?? false))
              '"${column.name}"',
        ].join(', ');
        final key = table == 'weight_logs'
            ? 'logged_on'
            : (table == 'profiles' ? 'updated_at' : 'id');
        final query = 'SELECT $compared FROM "$table" ORDER BY "$key"';
        final onFirst = await first.select(query);
        expect(onFirst, isNotEmpty, reason: table);
        expect(await fresh.select(query), onFirst, reason: table);
      }
      // Phone-only columns that mirror the server agree too.
      const mirrored = 'SELECT "id", "built_in" FROM "foods" ORDER BY "id"';
      expect(await fresh.select(mirrored), await first.select(mirrored));
      expect(
        (await fresh.select('SELECT "id" FROM "profiles"')).single['id'],
        'me',
      );

      // Both hold what the server holds, not what was typed: the server
      // rounded the weight and re-wrote the JSON, and the first phone took
      // that back on its own sync.
      expect(
        (await first.select('SELECT "weight_kg" FROM "profiles"'))
            .single['weight_kg'],
        70.46,
      );
      expect(
        (await first.one('ride_plans', plan1))['heat_forecast'],
        '[{"h":0,"hi":31.5},{"h":1,"hi":33}]',
      );
      expect(await fresh.count('ride_samples'), 0);
    });
  });

  // -------------------------------------------------------------------------
  group('failure', () {
    test('a failure mid-push is reported, not thrown; unsent rows stay dirty; the next sync finishes', () async {
      putBuiltInFood(server);
      final phone = Phone(server);
      await phone.addEverything();
      server.failWith = (call) => call.op == 'upsert' && call.table == 'rides'
          ? StateError('Failing row contains ${jsonEncode(call.rows)}')
          : null;

      final report = await phone.service.sync();
      expect(report.ok, isFalse);
      expect(report.error, 'Sync stopped while sending rides: StateError.');
      expect(
        report.pushed,
        6,
        reason: 'profile, sweat test, food, plan and two plan items went up',
      );
      expect(report.pulled, 0);
      // It stopped there: nothing after rides was sent, and nothing was pulled.
      expect(
        [for (final call in server.callsTo('upsert')) call.table],
        [
          'profiles',
          'sweat_tests',
          'foods',
          'ride_plans',
          'plan_items',
          'rides',
        ],
      );
      expect(server.callsTo('changedSince'), isEmpty);
      for (final table in [
        'profiles',
        'sweat_tests',
        'ride_plans',
        'plan_items',
      ]) {
        expect(await phone.count(table, '"dirty" <> 0'), 0, reason: table);
      }
      for (final table in ['rides', 'cues', 'intake_logs', 'weight_logs']) {
        expect(
          await phone.count(table, '"dirty" = 0'),
          0,
          reason: '$table: must still be dirty',
        );
      }
      expect(await phone.setting(SyncService.lastSyncKey), isNull);

      server.failWith = null;
      final retry = await phone.sync();
      expect(retry.pushed, Phone.everythingPushed - 6);
      for (final table in AppDatabase.syncedTables) {
        expect(await phone.count(table, '"dirty" <> 0'), 0, reason: table);
      }
    });

    test('the message carries the server\'s code and never the row', () async {
      final phone = Phone(server);
      // A cue whose ride exists nowhere: held back, so nothing fails.
      await phone.addCue(cue1, ride1);
      expect((await phone.sync()).pushed, 0);

      // A plan item whose plan is missing: the server's foreign key refuses
      // it. That holds back the one row, named by table, key and code only;
      // the sync runs on.
      await phone.addFood(food1, name: 'Sikreto ni Lola');
      await phone.addPlanItem(item1, plan1, food1);
      final report = await phone.service.sync();
      expect(report.error, isNull);
      expect(report.refused, [RefusedRow('plan_items', item1, '23503')]);
      expect(report.pushed, 1);
      expect((await phone.one('plan_items', item1))['dirty'], 1);
      expect(
        await phone.setting(SyncService.refusedKey),
        isNot(contains('Sikreto')),
      );

      // Whatever the failure says about itself is not repeated.
      server.failWith = (call) =>
          const FormatException('weight_kg 70.456 for Sikreto ni Lola');
      await phone.addWeight('2026-05-10', 70.456);
      final other = await phone.service.sync();
      expect(other.error, isNotNull);
      expect(other.error, isNot(contains('Sikreto')));
      expect(other.error, isNot(contains('70.456')));
      expect(other.error!.length, lessThan(120));
    });

    test(
      'a failure while pulling keeps what was pushed and is retried',
      () async {
        server.put('weight_logs', [
          serverWeight('2026-05-09', 70.4, '2026-05-09T06:30:00+00:00'),
        ]);
        final phone = Phone(server);
        await phone.addWeight('2026-05-10', 70.1);
        server.failWith = (call) =>
            call.op == 'changedSince' ? const SocketException('offline') : null;

        final report = await phone.service.sync();
        expect(
          report.error,
          'Sync stopped while receiving profiles: SocketException.',
        );
        expect(report.pushed, 1);
        expect(await phone.count('weight_logs', '"dirty" <> 0'), 0);
        expect(await phone.count('weight_logs'), 1);

        server.failWith = null;
        final retry = await phone.sync();
        expect(retry.pushed, 0);
        expect(retry.pulled, 1);
        expect(await phone.count('weight_logs'), 2);
      },
    );

    test('a push that was stored but whose answer was lost is settled by the next sync', () async {
      final phone = Phone(server);
      await phone.addWeight('2026-05-10', 70.126);
      server.failAfterStoring = (call) =>
          const SocketException('connection reset');
      expect((await phone.service.sync()).ok, isFalse);
      expect(server.rows('weight_logs'), hasLength(1));
      expect(
        (await phone.one(
          'weight_logs',
          '2026-05-10',
          keyColumn: 'logged_on',
        ))['dirty'],
        1,
      );

      server.failAfterStoring = null;
      final retry = await phone.sync();
      expect(
        retry.pushed,
        0,
        reason: 'the server has that edit already and skips it',
      );
      expect(retry.pulled, 1);
      final row = await phone.one(
        'weight_logs',
        '2026-05-10',
        keyColumn: 'logged_on',
      );
      expect(row['dirty'], 0);
      expect(row['synced_at'], isNotNull);
      expect(row['weight_kg'], 70.13);

      server.calls.clear();
      await phone.sync();
      expect(server.callsTo('upsert'), isEmpty);
    });

    test('two calls at once are one sync', () async {
      final phone = Phone(server);
      await phone.addWeight('2026-05-10', 70.1);
      final first = phone.service.sync();
      final second = phone.service.sync();
      expect(identical(await first, await second), isTrue);
      expect(server.callsTo('upsert'), hasLength(1));

      server.calls.clear();
      await phone.edit(
        'weight_logs',
        '2026-05-10',
        {'weight_kg': 69.9},
        t0.add(const Duration(hours: 1)),
        keyColumn: 'logged_on',
      );
      expect(
        (await phone.sync()).pushed,
        1,
        reason: 'a later call is a new sync',
      );
    });

    test(
      'the time of the last complete sync is recorded from the injected clock',
      () async {
        var now = DateTime.utc(2026, 12, 3, 16);
        final phone = Phone(server, now: () => now);
        await phone.sync();
        expect(
          await phone.setting(SyncService.lastSyncKey),
          '2026-12-03T16:00:00.000Z',
        );

        now = DateTime.utc(2026, 12, 3, 17);
        server.failWith = (call) => StateError('no');
        await phone.addWeight('2026-05-10', 70.1);
        expect((await phone.service.sync()).ok, isFalse);
        expect(
          await phone.setting(SyncService.lastSyncKey),
          '2026-12-03T16:00:00.000Z',
        );
      },
    );
  });

  // -------------------------------------------------------------------------
  group('one phone, two accounts', () {
    late FakeRemoteStore serverB;
    late Phone phone;

    /// A has backed up a profile, a plan and a weight from this phone, then
    /// weighed in again offline. B has a profile and a weight of their own
    /// from another phone.
    setUp(() async {
      serverB = server.as(FakeRemoteStore.otherRiderId);
      putBuiltInFood(server);
      phone = Phone(server);
      await phone.addProfile(weightKg: 55);
      await phone.addPlan(plan1, name: 'A synced plan');
      await phone.addWeight('2026-11-20', 55);
      await phone.sync();
      await phone.addWeight(
        '2026-12-02',
        54.5,
        at: t0.add(const Duration(days: 1)),
      );

      serverB.put('profiles', [
        {
          'weight_kg': 82.0,
          'birth_year': 1980,
          'experience_level': 'intermediate',
          'max_heart_rate': null,
          'units': 'metric',
          'language': 'en',
          'high_carb_enabled': false,
          'cue_confirmation': 'assume_done',
          'route_backup': false,
          'consent_version': 1,
          'consented_at': '2026-11-01T00:00:00+00:00',
          'updated_at': '2026-11-01T00:00:00+00:00',
          'deleted_at': null,
        },
      ], stamp: DateTime.utc(2026, 11, 1));
      serverB.put('weight_logs', [
        serverWeight('2026-11-01', 82, '2026-11-01T00:00:00+00:00'),
      ], stamp: DateTime.utc(2026, 11, 1));
    });

    List<Map<String, Object?>> rowsOf(String table, String owner) => [
      for (final row in server.rows(table))
        if (row['user_id'] == owner) row,
    ];

    test('signed in as B, the sync sends and fetches nothing until the '
        'rider chooses', () async {
      final asB = SyncService(phone.db, serverB);
      expect(await asB.holdsOtherAccountData(), isTrue);
      final report = await asB.sync();
      expect(report.otherOwner, isTrue);
      expect(report.ok, isFalse);
      expect(report.pushed, 0);
      expect(serverB.calls, isEmpty, reason: 'not even a pull');
      expect(
        [
          for (final row in rowsOf('weight_logs', FakeRemoteStore.otherRiderId))
            row['logged_on'],
        ],
        ['2026-11-01'],
        reason: 'A\'s weight did not reach B\'s account',
      );
      expect(
        rowsOf('profiles', FakeRemoteStore.otherRiderId).single['weight_kg'],
        82.0,
      );
      // A's own phone data is untouched, and A can still back it up.
      expect(await phone.count('weight_logs', '"dirty" = 1'), 1);
      expect((await phone.sync()).pushed, 1);
    });

    test('removing this phone\'s data starts B from nothing: B\'s whole '
        'backup comes down, and the built-in foods stay', () async {
      await Repository(phone.db).wipe();
      expect(await phone.count('foods', '"built_in" = 1'), 1);
      expect(await phone.setting(SyncService.cursorKey('profiles')), isNull);

      final asB = SyncService(phone.db, serverB);
      final report = await asB.sync();
      expect(report.error, isNull);
      expect(report.pushed, 0);
      // No cursor carried over from A: every table is read from the start,
      // so B's rows stamped long before A's last pull arrive.
      final firstReads = <String, String?>{};
      for (final call in serverB.callsTo('changedSince')) {
        firstReads.putIfAbsent(call.table, () => call.after);
      }
      expect(firstReads.values, everyElement(isNull));
      final profile = (await phone.select('SELECT * FROM "profiles"')).single;
      expect(profile['weight_kg'], 82.0);
      expect(profile['birth_year'], 1980);
      expect(await phone.count('ride_plans'), 0);
      expect(
        [
          for (final row in await phone.select(
            'SELECT "logged_on" FROM "weight_logs"',
          ))
            row['logged_on'],
        ],
        ['2026-11-01'],
      );
      expect(
        await phone.setting(SyncService.ownerKey),
        FakeRemoteStore.otherRiderId,
      );
      expect(rowsOf('weight_logs', FakeRemoteStore.otherRiderId), hasLength(1));
    });

    test('adding this phone\'s data to B renames it and sends all of it to '
        'B; A\'s copy is left as it was', () async {
      await phone.addFood(food1);
      await phone.addPlanItem(item1, plan1, food1);
      await phone.addRide(ride1, planId: plan1);
      await phone.addCue(cue1, ride1);
      await phone.addIntake(intake1, ride1, foodId: food1);
      await phone.addSamples(ride1, 2);
      await phone.sync();
      final aBefore = jsonEncode([
        for (final table in AppDatabase.syncedTables)
          rowsOf(table, FakeRemoteStore.riderId),
      ]);

      final asB = SyncService(phone.db, serverB);
      await asB.adoptLocalData();
      expect(await asB.holdsOtherAccountData(), isFalse);
      expect(await phone.setting(SyncService.cursorKey('profiles')), isNull);
      final report = await asB.sync();
      expect(report.error, isNull, reason: server.rejections.join('\n'));
      expect(report.refused, isEmpty);

      final plan = (await phone.select('SELECT "id" FROM "ride_plans"'))
          .single['id'];
      final ride = (await phone.select(
        'SELECT "id", "plan_id" FROM "rides" WHERE "status" = \'finished\'',
      )).single;
      final food = (await phone.select(
        'SELECT "id" FROM "foods" WHERE "built_in" = 0',
      )).single['id'];
      expect(plan, isNot(plan1));
      expect(ride['id'], isNot(ride1));
      expect(food, isNot(food1));
      // Every reference followed its row.
      expect(ride['plan_id'], plan);
      expect(
        (await phone.one(
          'plan_items',
          (await phone.select('SELECT "id" FROM "plan_items"')).single['id']
              as String,
        ))['plan_id'],
        plan,
      );
      expect(
        (await phone.select('SELECT "food_id" FROM "plan_items"'))
            .single['food_id'],
        food,
      );
      expect(
        (await phone.select('SELECT DISTINCT "ride_id" FROM "cues"'))
            .single['ride_id'],
        ride['id'],
      );
      expect(
        (await phone.select('SELECT "ride_id", "food_id" FROM "intake_logs"'))
            .single,
        {'ride_id': ride['id'], 'food_id': food},
      );
      expect(
        (await phone.select('SELECT DISTINCT "ride_id" FROM "ride_samples"'))
            .single['ride_id'],
        ride['id'],
      );
      // All of it is now B's, on the server, and A's account is untouched.
      for (final table in [
        'ride_plans',
        'plan_items',
        'foods',
        'rides',
        'cues',
        'intake_logs',
      ]) {
        expect(
          rowsOf(table, FakeRemoteStore.otherRiderId),
          hasLength(1),
          reason: table,
        );
      }
      expect(rowsOf('weight_logs', FakeRemoteStore.otherRiderId), hasLength(3));
      expect(
        jsonEncode([
          for (final table in AppDatabase.syncedTables)
            rowsOf(table, FakeRemoteStore.riderId),
        ]),
        aBefore,
      );
      // Nothing is left to send.
      for (final table in AppDatabase.syncedTables) {
        expect(await phone.count(table, '"dirty" = 1'), 0, reason: table);
      }
    });

    test(
      'adding this phone\'s data waits until the ride in progress is '
      'over: its live session still packs the foods by their old ids',
      () async {
        await phone.addFood(food1);
        await phone.addRide(ride2, status: 'active');
        await phone.addIntake(intake1, ride2, foodId: food1);
        await phone.sync();
        final cursor = await phone.setting(SyncService.cursorKey('foods'));
        expect(cursor, isNotNull);

        final asB = SyncService(phone.db, serverB);
        await expectLater(
          asB.adoptLocalData(),
          throwsA(isA<RideInProgressException>()),
        );
        expect(
          await phone.setting(SyncService.ownerKey),
          FakeRemoteStore.riderId,
        );
        expect(await asB.holdsOtherAccountData(), isTrue);
        expect(await phone.count('foods', '"id" = \'$food1\''), 1);
        expect(await phone.setting(SyncService.cursorKey('foods')), cursor);
        expect(serverB.calls, isEmpty);

        await phone.edit('rides', ride2, {
          'status': 'finished',
        }, t0.add(const Duration(days: 1)));
        await asB.adoptLocalData();
        expect(await phone.count('foods', '"id" = \'$food1\''), 0);
        expect(await phone.count('rides', '"id" = \'$ride2\''), 0);
        final report = await asB.sync();
        expect(report.error, isNull);
        expect(report.refused, isEmpty);
        final food = (await phone.select(
          'SELECT "id" FROM "foods" WHERE "built_in" = 0',
        )).single['id'];
        expect(
          (await phone.select('SELECT "food_id" FROM "intake_logs"'))
              .single['food_id'],
          food,
        );
        expect(
          rowsOf('intake_logs', FakeRemoteStore.otherRiderId),
          hasLength(1),
        );
      },
    );

    test('a sync stops if the account changes while it runs', () async {
      await phone.addPlan(plan1.replaceFirst('201', '202'), name: 'Second');
      server.failAfterStoring = (call) {
        // Signed out of A and into B while the answer to the first request
        // (A's profile, stored in A's account) was on its way back.
        if (call.table == 'profiles') {
          server.user = FakeRemoteStore.otherRiderId;
        }
        return null;
      };
      await phone.edit('profiles', 'me', {
        'weight_kg': 56.0,
      }, t0.add(const Duration(days: 2)));
      final report = await phone.service.sync();
      expect(report.error, contains('the account changed'));
      expect(rowsOf('ride_plans', FakeRemoteStore.otherRiderId), isEmpty);
      expect(rowsOf('weight_logs', FakeRemoteStore.otherRiderId), hasLength(1));
    });
  });

  // -------------------------------------------------------------------------
  group('rows the server refuses for good', () {
    test('one refused row is held back and named; every other table still '
        'goes up and comes down', () async {
      putBuiltInFood(server);
      server.put('weight_logs', [
        serverWeight('2026-05-01', 71, '2026-05-01T06:30:00+00:00'),
      ]);
      final phone = Phone(server);
      await phone.addEverything();
      await phone.addFood(food2, name: 'Refused');
      server.failWith = (call) =>
          call.op == 'upsert' &&
              call.table == 'foods' &&
              call.rows.any((row) => row['id'] == food2)
          ? const RemoteStoreException('42501')
          : null;

      final report = await phone.service.sync();
      expect(report.error, isNull);
      expect(report.refused, [RefusedRow('foods', food2, '42501')]);
      expect(report.pushed, Phone.everythingPushed);
      expect(server.row('foods', food1), isNotNull);
      expect(server.rows('weight_logs'), hasLength(3));
      expect(
        {for (final call in server.callsTo('changedSince')) call.table},
        AppDatabase.syncedTables.toSet(),
        reason: 'the pull ran for every table',
      );
      expect(await phone.count('weight_logs'), 3);
      expect(await phone.setting(SyncService.lastSyncKey), isNotNull);
      expect((await phone.one('foods', food2))['dirty'], 1);

      // Held back: not offered again while it is unchanged...
      server.calls.clear();
      final again = await phone.service.sync();
      expect(again.refused, [RefusedRow('foods', food2, '42501')]);
      expect(server.callsTo('upsert', 'foods'), isEmpty);

      // ...and tried again once the rider edits it.
      server.failWith = null;
      await phone.edit('foods', food2, {
        'name': 'Fixed',
      }, t0.add(const Duration(hours: 1)));
      final edited = await phone.service.sync();
      expect(edited.refused, isEmpty);
      expect(server.row('foods', food2)!['name'], 'Fixed');
      expect(
        SyncService.refusedIn(await phone.setting(SyncService.refusedKey)),
        isEmpty,
      );
    });

    test('a GPS track the server refuses does not stop the sync or the '
        'other tracks', () async {
      final phone = Phone(server);
      await phone.addProfile(routeBackup: true);
      await phone.addRide(ride1);
      await phone.addRide(ride2);
      await phone.addSamples(ride1, 3);
      await phone.addSamples(ride2, 3);
      server.failWith = (call) =>
          call.op == 'insert' && call.rows.any((row) => row['ride_id'] == ride1)
          ? const RemoteStoreException('23503')
          : null;
      final report = await phone.service.sync();
      expect(report.error, isNull);
      expect(report.refused, [RefusedRow('ride_samples', ride1, '23503')]);
      expect(server.rows('ride_samples').map((row) => row['ride_id']).toSet(), {
        ride2,
      });
      expect(await phone.count('ride_samples', '"uploaded" = 0'), 3);
    });
  });

  // -------------------------------------------------------------------------
  group('restoring on a new phone', () {
    Map<String, Object?> backedUpProfile() => {
      'weight_kg': 61.5,
      'birth_year': 1990,
      'experience_level': 'intermediate',
      'max_heart_rate': 182,
      'units': 'metric',
      'language': 'tl',
      'high_carb_enabled': true,
      'cue_confirmation': 'tap_required',
      'route_backup': true,
      'consent_version': 1,
      'consented_at': '2026-11-01T00:00:00+00:00',
      'updated_at': '2026-11-01T00:00:00+00:00',
      'deleted_at': null,
    };

    test(
      'onboarding\'s answers do not overwrite the backed-up profile',
      () async {
        server.put('profiles', [backedUpProfile()]);
        final phone = Phone(server);
        // What onboarding does on the new phone, today.
        await Repository(
          phone.db,
          now: () => DateTime.utc(2026, 12, 4, 8),
        ).createProfile(
          weightKg: 68,
          birthYear: 2003,
          experienceLevel: 'beginner',
          language: 'en',
          consentVersion: 1,
        );
        await phone.sync();

        final onServer = server.rows('profiles').single;
        final onPhone = (await phone.select('SELECT * FROM "profiles"')).single;
        for (final (column, value) in [
          ('experience_level', 'intermediate'),
          ('max_heart_rate', 182),
          ('language', 'tl'),
          ('high_carb_enabled', true),
          ('cue_confirmation', 'tap_required'),
          ('route_backup', true),
          ('weight_kg', 61.5),
        ]) {
          expect(onServer[column], value, reason: 'server $column');
          expect(
            onPhone[column],
            value is bool ? (value ? 1 : 0) : value,
            reason: 'phone $column',
          );
        }
        expect(onPhone['dirty'], 0);
      },
    );

    test(
      'with nothing backed up yet, the onboarding profile goes up',
      () async {
        final phone = Phone(server);
        await Repository(phone.db).createProfile(
          weightKg: 68,
          birthYear: 2003,
          experienceLevel: 'beginner',
          language: 'en',
          consentVersion: 1,
        );
        await phone.sync();
        expect(server.rows('profiles').single['weight_kg'], 68.0);
      },
    );

    test('a restored ride keeps its totals, name, fully-fueled badge and '
        'its place in the streak', () async {
      final old = Phone(server);
      await old.addRide(ride1);
      await old.sync();

      final fresh = Phone(server);
      await fresh.sync();
      final ride = await fresh.db.select(fresh.db.rides).getSingle();
      expect(ride.name, 'Sunday with the barkada');
      expect(ride.carbsG, 165.5);
      expect(ride.fluidMl, 1950.0);
      expect(ride.carbGPerH, 58);
      expect(ride.fullyFueled, isTrue);
      final past = Repository.pastRides([ride]).single;
      expect(past.fullyFueled, isTrue);
      expect(past.carbGramsPerHour, 58);
    });
  });

  // -------------------------------------------------------------------------
  group('closing', () {
    test('a page that arrives after "Delete everything" is not written '
        'back', () async {
      server.put('profiles', [
        {
          'weight_kg': 61.5,
          'birth_year': 1990,
          'experience_level': 'beginner',
          'max_heart_rate': null,
          'units': 'metric',
          'language': 'en',
          'high_carb_enabled': false,
          'cue_confirmation': 'assume_done',
          'route_backup': false,
          'consent_version': 1,
          'consented_at': '2026-11-01T00:00:00+00:00',
          'updated_at': '2026-11-01T00:00:00+00:00',
          'deleted_at': null,
        },
      ]);
      final phone = Phone(server);
      await phone.addPlan(plan1);
      final held = Completer<void>();
      final reading = Completer<void>();
      server.onRead = (table) async {
        if (table != 'profiles') return;
        reading.complete();
        await held.future;
      };

      final running = phone.service.sync();
      await reading.future;
      // What Settings does: stop the sync, delete the account, wipe.
      final closed = phone.service.close();
      await server.deleteAccount();
      await Repository(phone.db).wipe();
      held.complete();
      await closed;

      final report = await running;
      expect(report.ok, isFalse);
      expect(report.error, contains('cancelled'));
      expect(await phone.count('profiles'), 0);
      expect(await phone.count('ride_plans'), 0);
      expect(await phone.count('settings'), 0);

      // And it stays closed.
      final later = await phone.service.sync();
      expect(later.ok, isFalse);
      expect(await phone.count('profiles'), 0);
    });

    test('a second delete after a lost answer is told the account is already '
        'gone (P0002)', () async {
      await server.deleteAccount();
      await expectLater(
        server.deleteAccount(),
        throwsA(
          isA<RemoteStoreException>().having((e) => e.code, 'code', 'P0002'),
        ),
      );
    });
  });
}
