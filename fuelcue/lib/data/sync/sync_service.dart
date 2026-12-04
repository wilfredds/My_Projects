import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/server_rules.dart';
import 'package:fuelcue/data/sync/remote_store.dart';
import 'package:uuid/uuid.dart';

// ---------------------------------------------------------------------------
//  What syncs: one descriptor per table
// ---------------------------------------------------------------------------

/// How a column is stored in SQLite and how it travels as JSON.
enum SyncType {
  /// TEXT ⇄ string. Ids and calendar dates (`yyyy-mm-dd`) included: they pass
  /// through untouched.
  text,

  /// INTEGER ⇄ number.
  integer,

  /// REAL ⇄ number.
  real,

  /// INTEGER 0/1 ⇄ true/false.
  boolean,

  /// ISO-8601 UTC text ⇄ timestamptz.
  dateTime,

  /// JSON text ⇄ jsonb.
  json,
}

/// One synced column: its name (the same on both sides) and its type.
final class SyncColumn {
  const SyncColumn(this.name, this.type) : emptyIsNull = false;
  const SyncColumn.text(this.name) : type = SyncType.text, emptyIsNull = false;

  /// Text that is NOT NULL on the phone, where `''` means "none", and
  /// nullable on the server, where a blank text is refused.
  const SyncColumn.optionalText(this.name)
    : type = SyncType.text,
      emptyIsNull = true;
  const SyncColumn.integer(this.name)
    : type = SyncType.integer,
      emptyIsNull = false;
  const SyncColumn.real(this.name) : type = SyncType.real, emptyIsNull = false;
  const SyncColumn.boolean(this.name)
    : type = SyncType.boolean,
      emptyIsNull = false;
  const SyncColumn.dateTime(this.name)
    : type = SyncType.dateTime,
      emptyIsNull = false;
  const SyncColumn.json(this.name) : type = SyncType.json, emptyIsNull = false;

  final String name;
  final SyncType type;

  /// `''` on the phone is NULL on the server, and back.
  final bool emptyIsNull;

  /// The JSON value to send for the SQLite value [local].
  Object? toRemote(Object? local) {
    if (local == null || (emptyIsNull && local == '')) return null;
    return switch (type) {
      // Local timestamps are already ISO-8601 with a zone, which is what
      // Postgres reads.
      SyncType.text || SyncType.dateTime => local,
      SyncType.integer => local is double ? local.round() : local,
      // JSON has no NaN or Infinity.
      SyncType.real =>
        local is num ? (local.isFinite ? local.toDouble() : null) : local,
      SyncType.boolean => local is num ? local != 0 : local,
      SyncType.json => _decodeOrNull(local),
    };
  }

  /// The SQLite value to store for the server's value [remote].
  ///
  /// The server's JSON does not always arrive in the column's own type (a
  /// numeric may come as `70`, an integer as `70.0`, a timestamp as
  /// `…+00:00`), so each value is brought to the local form here.
  Object? toLocal(String table, Object? remote) {
    if (remote == null) return emptyIsNull ? '' : null;
    final value = switch (type) {
      SyncType.text => remote is String ? remote : null,
      SyncType.integer => _finiteNumber(remote)?.round(),
      SyncType.real => _finiteNumber(remote)?.toDouble(),
      SyncType.boolean => switch (remote) {
        bool() => remote ? 1 : 0,
        num() => remote == 0 ? 0 : 1,
        _ => null,
      },
      SyncType.dateTime =>
        remote is String
            ? DateTime.tryParse(remote)?.toUtc().toIso8601String()
            : null,
      SyncType.json => jsonEncode(remote),
    };
    if (value == null) throw _SyncStop.unreadable(table, name);
    return value;
  }

  static Object? _decodeOrNull(Object local) {
    if (local is! String) return null;
    try {
      return jsonDecode(local);
    } on FormatException {
      return null;
    }
  }

  static num? _finiteNumber(Object remote) {
    final number = switch (remote) {
      num() => remote,
      String() => num.tryParse(remote),
      _ => null,
    };
    return number != null && number.isFinite ? number : null;
  }
}

/// How one table syncs.
final class SyncTable {
  const SyncTable({
    required this.name,
    required this.key,
    required this.onConflict,
    required this.columns,
    this.fixedKey,
    this.ownerFlag,
    this.rideColumn,
    this.pushWhere,
  });

  /// The table's name, the same on the phone and on the server.
  final String name;

  /// The local primary-key column.
  final String key;

  /// Set when [key] exists only on the phone and always holds this value.
  /// `profiles` is the one such table: its local row is `id = 'me'`, and the
  /// server keys it by the signed-in user instead.
  final String? fixedKey;

  /// The server's conflict target for an upsert.
  final String onConflict;

  /// Every column that is sent and received, [key] included unless it is a
  /// [fixedKey]. Nothing else in the table ever leaves the phone, and
  /// nothing else is touched when a row comes in.
  final List<SyncColumn> columns;

  /// A local 0/1 column that mirrors "this row has no owner on the server"
  /// (`user_id IS NULL`). Such rows are the server's own and are never
  /// pushed.
  final String? ownerFlag;

  /// Set on a table whose rows belong to a ride: the column holding the
  /// ride's id. The server refuses such a row until its ride is there (a
  /// foreign key), and a ride in progress is not sent, so the row waits for
  /// its ride to finish.
  final String? rideColumn;

  /// An SQL condition a row must also meet before it is pushed.
  final String? pushWhere;

  /// The columns written when a row arrives from the server.
  List<String> get localColumns => [
    if (fixedKey != null) key,
    for (final column in columns) column.name,
    ?ownerFlag,
    'synced_at',
  ];

  /// The payload for a local row. Every column is present in every row, so
  /// all rows of a batch have the same keys.
  Map<String, Object?> toRemote(Map<String, Object?> local) => {
    for (final column in columns)
      column.name: column.toRemote(local[column.name]),
  };

  /// The local values ([localColumns]) for a row the server sent.
  Map<String, Object?> toLocal(Map<String, Object?> remote) {
    Object? read(SyncColumn column, {bool required = false}) {
      if (!remote.containsKey(column.name)) {
        throw _SyncStop.unreadable(name, column.name);
      }
      final value = column.toLocal(name, remote[column.name]);
      if (value == null && required) {
        throw _SyncStop.unreadable(name, column.name);
      }
      return value;
    }

    final flag = ownerFlag;
    // Without the owner column a rider's own row could not be told from a
    // built-in, and a row marked built-in is never pushed again.
    if (flag != null && !remote.containsKey('user_id')) {
      throw _SyncStop.unreadable(name, 'user_id');
    }
    return {
      if (fixedKey != null) key: fixedKey,
      for (final column in columns)
        column.name: read(
          column,
          required: column.name == key || column.name == 'updated_at',
        ),
      ?flag: remote['user_id'] == null ? 1 : 0,
      'synced_at': read(_syncedAt, required: true),
    };
  }

  static const _syncedAt = SyncColumn.dateTime('synced_at');
}

const _stamps = [
  SyncColumn.dateTime('updated_at'),
  SyncColumn.dateTime('deleted_at'),
];

/// Every synced table. Columns a table has locally but that are not listed
/// here stay on the phone: `dirty` everywhere, and the ride engine's working
/// state (`rides.setup_json`, `engine_json`, and `cues.engine_id`).
///
/// `user_id` and `synced_at` are the server's to write and are never sent.
const List<SyncTable> syncTables = [
  SyncTable(
    name: 'profiles',
    key: 'id',
    fixedKey: Profiles.me,
    onConflict: 'user_id',
    columns: [
      SyncColumn.real('weight_kg'),
      SyncColumn.integer('birth_year'),
      SyncColumn.text('experience_level'),
      SyncColumn.integer('max_heart_rate'),
      SyncColumn.text('units'),
      SyncColumn.text('language'),
      SyncColumn.boolean('high_carb_enabled'),
      SyncColumn.text('cue_confirmation'),
      SyncColumn.boolean('route_backup'),
      SyncColumn.integer('consent_version'),
      SyncColumn.dateTime('consented_at'),
      ..._stamps,
    ],
  ),
  SyncTable(
    name: 'sweat_tests',
    key: 'id',
    onConflict: 'id',
    columns: [
      SyncColumn.text('id'),
      SyncColumn.dateTime('tested_at'),
      SyncColumn.real('weight_before_kg'),
      SyncColumn.real('weight_after_kg'),
      SyncColumn.integer('fluid_drunk_ml'),
      SyncColumn.integer('urine_ml'),
      SyncColumn.integer('duration_min'),
      SyncColumn.real('heat_index_c'),
      SyncColumn.real('sweat_rate_l_per_h'),
      ..._stamps,
    ],
  ),
  SyncTable(
    name: 'foods',
    key: 'id',
    onConflict: 'id',
    ownerFlag: 'built_in',
    columns: [
      SyncColumn.text('id'),
      SyncColumn.text('name'),
      SyncColumn.text('name_tl'),
      SyncColumn.text('portion_label'),
      SyncColumn.text('portion_label_tl'),
      SyncColumn.real('carbs_g'),
      SyncColumn.integer('sodium_mg'),
      SyncColumn.integer('fluid_ml'),
      SyncColumn.boolean('is_drink'),
      ..._stamps,
    ],
  ),
  SyncTable(
    name: 'ride_plans',
    key: 'id',
    onConflict: 'id',
    columns: [
      SyncColumn.text('id'),
      SyncColumn.text('name'),
      SyncColumn.real('distance_km'),
      SyncColumn.integer('climb_m'),
      SyncColumn.integer('planned_duration_min'),
      SyncColumn.dateTime('start_time'),
      SyncColumn.text('intensity'),
      SyncColumn.integer('bottles'),
      SyncColumn.integer('bottle_ml'),
      SyncColumn.real('heat_index_c'),
      SyncColumn.text('heat_band'),
      SyncColumn.integer('carb_target_g_per_h'),
      SyncColumn.integer('fluid_target_ml_per_h'),
      SyncColumn.real('weather_lat'),
      SyncColumn.real('weather_lon'),
      SyncColumn.json('heat_forecast'),
      SyncColumn.json('route_profile'),
      ..._stamps,
    ],
  ),
  SyncTable(
    name: 'plan_items',
    key: 'id',
    onConflict: 'id',
    columns: [
      SyncColumn.text('id'),
      SyncColumn.text('plan_id'),
      SyncColumn.text('food_id'),
      SyncColumn.real('quantity'),
      ..._stamps,
    ],
  ),
  SyncTable(
    name: 'rides',
    key: 'id',
    onConflict: 'id',
    // A ride in progress stays on the phone.
    pushWhere: '"status" <> \'active\'',
    columns: [
      SyncColumn.text('id'),
      SyncColumn.text('plan_id'),
      SyncColumn.dateTime('started_at'),
      SyncColumn.dateTime('ended_at'),
      SyncColumn.integer('moving_seconds'),
      SyncColumn.real('distance_km'),
      SyncColumn.integer('climb_m'),
      SyncColumn.integer('energy_kcal_low'),
      SyncColumn.integer('energy_kcal_high'),
      SyncColumn.integer('carb_target_g'),
      SyncColumn.integer('fluid_target_ml'),
      SyncColumn.integer('fueling_score'),
      SyncColumn.text('heat_band'),
      SyncColumn.boolean('ran_out_of_energy'),
      SyncColumn.boolean('stomach_trouble'),
      SyncColumn.text('lesson'),
      SyncColumn.text('status'),
      // The ride's results (0003_ride_results.sql): what a restored phone
      // needs for the review, history, the streak and the 90 g/h unlock.
      SyncColumn.optionalText('name'),
      SyncColumn.real('carbs_g'),
      SyncColumn.real('fluid_ml'),
      SyncColumn.integer('carb_g_per_h'),
      SyncColumn.boolean('fully_fueled'),
      ..._stamps,
    ],
  ),
  SyncTable(
    name: 'cues',
    key: 'id',
    onConflict: 'id',
    rideColumn: 'ride_id',
    columns: [
      SyncColumn.text('id'),
      SyncColumn.text('ride_id'),
      SyncColumn.integer('ride_clock_s'),
      SyncColumn.dateTime('issued_at'),
      SyncColumn.text('kind'),
      SyncColumn.text('priority'),
      SyncColumn.text('text'),
      SyncColumn.real('carbs_g'),
      SyncColumn.integer('fluid_ml'),
      SyncColumn.text('status'),
      SyncColumn.boolean('assumed'),
      ..._stamps,
    ],
  ),
  SyncTable(
    name: 'intake_logs',
    key: 'id',
    onConflict: 'id',
    rideColumn: 'ride_id',
    columns: [
      SyncColumn.text('id'),
      SyncColumn.text('ride_id'),
      SyncColumn.dateTime('at'),
      SyncColumn.integer('ride_clock_s'),
      SyncColumn.text('food_id'),
      SyncColumn.real('carbs_g'),
      SyncColumn.integer('fluid_ml'),
      SyncColumn.integer('sodium_mg'),
      SyncColumn.text('source'),
      ..._stamps,
    ],
  ),
  SyncTable(
    name: 'weight_logs',
    key: 'logged_on',
    onConflict: 'user_id,logged_on',
    columns: [
      SyncColumn.text('logged_on'),
      SyncColumn.real('weight_kg'),
      ..._stamps,
    ],
  ),
];

/// The GPS track. Append-only on the server, uploaded only with the rider's
/// consent, and never pulled.
const _sampleTable = 'ride_samples';
const _sampleColumns = [
  SyncColumn.text('ride_id'),
  SyncColumn.integer('t_s'),
  SyncColumn.real('lat'),
  SyncColumn.real('lon'),
  SyncColumn.real('altitude_m'),
  SyncColumn.real('speed_mps'),
  SyncColumn.integer('heart_rate'),
];

// ---------------------------------------------------------------------------
//  The service
// ---------------------------------------------------------------------------

/// A row the server refused for good. It stays on the phone and out of
/// later syncs until it is edited again; the rest of the sync goes on
/// without it.
final class RefusedRow {
  const RefusedRow(this.table, this.key, this.code);

  /// The synced table, or `ride_samples` for a ride's GPS track (whose
  /// [key] is then the ride's id).
  final String table;
  final String key;

  /// The server's error code, for example `42501`.
  final String code;

  @override
  bool operator ==(Object other) =>
      other is RefusedRow &&
      other.table == table &&
      other.key == key &&
      other.code == code;

  @override
  int get hashCode => Object.hash(table, key, code);

  @override
  String toString() => 'RefusedRow($table, $key, $code)';
}

/// What one [SyncService.sync] did.
final class SyncReport {
  const SyncReport({
    required this.pushed,
    required this.pulled,
    this.error,
    this.refused = const [],
    this.otherOwner = false,
  });

  /// Local edits the server stored. GPS samples are not counted.
  final int pushed;

  /// Rows from the server that changed something on this phone. A row that
  /// arrives again unchanged is not counted.
  final int pulled;

  /// Why the sync stopped early, or null when it ran to the end. A short
  /// message naming the step and the kind of failure; it never contains row
  /// data.
  final String? error;

  /// Every row held back on this phone because the server refused it for
  /// good, this time or in an earlier sync, and that has not been edited
  /// since. The sync ran on without them.
  final List<RefusedRow> refused;

  /// True when the sync did not start because this phone's data belongs to
  /// another account than the one signed in ([SyncService.ownerKey]).
  /// Nothing was sent or received: the rider has to choose first, between
  /// removing this phone's data and [SyncService.adoptLocalData].
  final bool otherOwner;

  bool get ok => error == null;
}

/// Keeps the phone's database and the rider's rows on the server in step.
///
/// The phone is the place of record while it is offline. Every synced row
/// carries `updated_at` (the phone's clock at the last edit) and a local
/// `dirty` flag; the server stamps `synced_at` (its own clock) on every write
/// it accepts and drops any write whose `updated_at` is not newer than what it
/// holds. Both sides therefore agree on "the newest edit wins".
///
/// This relies on the code that edits rows: **every edit must set `dirty` and
/// move `updated_at` forward, past the value the row had.** An edit stamped
/// at or before the server's copy (a phone whose clock is behind, or was set
/// back) loses: the server drops it, and the pull then replaces it with the
/// server's row.
///
/// The phone's data belongs to one account: the first one that syncs it
/// ([ownerKey]). Signed in as anyone else, the sync does nothing at all until
/// the rider has chosen what happens to it (see [SyncReport.otherOwner]).
final class SyncService {
  SyncService(this.db, this.remote, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase db;
  final RemoteStore remote;
  final DateTime Function() _now;

  /// Rows per upsert.
  static const pushBatchSize = 200;

  /// Rows per pull request.
  static const pullPageSize = 500;

  /// GPS samples per insert.
  static const sampleBatchSize = 500;

  /// How far behind its cursor a pull starts. The server's stamp is the
  /// start time of the writing transaction, so a row can become visible
  /// after a later-stamped one has already been pulled.
  static const cursorOverlap = Duration(seconds: 10);

  /// The `settings` key holding the largest `synced_at` pulled for [table].
  static String cursorKey(String table) => 'sync.cursor.$table';

  /// The `settings` key holding when a sync last ran to the end, as ISO-8601
  /// UTC text, by this phone's clock. The same key as
  /// `Repository.settingLastSync`.
  static const lastSyncKey = 'sync.last_ok';

  /// The `settings` key holding the id of the account this phone's data
  /// belongs to. Written when the first sync starts, before anything is
  /// sent, so nothing can reach one account and then another.
  static const ownerKey = 'sync.owner';

  /// The `settings` key holding the rows the server refused for good, as
  /// JSON: table → key → `[updated_at sent, code]`.
  static const refusedKey = 'sync.refused';

  /// Server errors that no retry will change: a CHECK (23514), row-level
  /// security or a missing privilege (42501), a missing or foreign parent
  /// (23503), a NULL where none is allowed (23502), and a value the column
  /// cannot hold (22P02, 22003). One row refused this way is held back; the
  /// rest of the sync goes on.
  static const permanentRefusals = {
    '23514',
    '42501',
    '23503',
    '23502',
    '22P02',
    '22003',
  };

  /// The one refusal a row is tried again for on every sync: its parent may
  /// reach the server later.
  static const _missingParent = '23503';

  Future<SyncReport>? _running;
  bool _closed = false;

  /// Whether [close] has been called. A closed service never syncs again.
  bool get isClosed => _closed;

  /// Pushes local edits, then pulls server changes.
  ///
  /// Never throws: a failure is reported in [SyncReport.error] (a short
  /// message with no row data in it) and the sync stops there, leaving unsent
  /// rows dirty for next time. A row the server refuses for good does not
  /// stop it: it is held back and listed in [SyncReport.refused].
  ///
  /// GPS samples go up last, after the pull, so that the rider's consent and
  /// each ride's deletion state are the newest known when they are checked.
  ///
  /// A call made while a sync is running joins that sync.
  Future<SyncReport> sync() {
    if (_closed) {
      return Future.value(
        const SyncReport(
          pushed: 0,
          pulled: 0,
          error: 'Sync did not start: it was cancelled.',
        ),
      );
    }
    return _running ??= _run().whenComplete(() => _running = null);
  }

  /// Stops this service for good. A running sync stops at its next step and
  /// writes nothing more to the phone; the future completes when it has.
  ///
  /// "Delete everything" and signing out call this before they touch the
  /// database, so a page that arrives late cannot put back what was just
  /// removed.
  Future<void> close() {
    _closed = true;
    final running = _running;
    return running == null ? Future.value() : running.then((_) {});
  }

  /// Whether the phone's data belongs to an account other than the one
  /// signed in: the sync refuses to run until the rider has chosen.
  Future<bool> holdsOtherAccountData() async {
    final owner = await _setting(ownerKey);
    return owner != null && owner != remote.userId;
  }

  /// Makes everything on this phone the signed-in account's, at the rider's
  /// explicit choice, and sends it all there on the next sync.
  ///
  /// Rows the previous account already holds cannot be written into another
  /// account under the same id (row-level security refuses it), so every
  /// row with a phone-made id gets a new one, and every reference to it
  /// follows. Every row is then unsent again, and the pull starts from the
  /// beginning.
  ///
  /// Throws [RideInProgressException], changing nothing, while a ride is in
  /// progress: its live session holds the foods it packed (and itself) by
  /// their old ids, so whatever it logged after the renaming would point at
  /// rows the new account does not have.
  Future<void> adoptLocalData() async {
    await _running?.then((_) {});
    final me = remote.userId;
    if (me == null) throw StateError('nobody is signed in');
    await _write(() async {
      final open = await db
          .customSelect(
            'SELECT 1 FROM "rides" '
            'WHERE "status" = \'active\' AND "deleted_at" IS NULL LIMIT 1',
          )
          .get();
      if (open.isNotEmpty) throw const RideInProgressException();
      await db.customStatement(
        'CREATE TEMP TABLE IF NOT EXISTS "_rekey" '
        '("old" TEXT PRIMARY KEY, "new" TEXT NOT NULL)',
      );
      const uuid = Uuid();
      for (final (table, where, references) in _rekeyed) {
        await db.customStatement('DELETE FROM "_rekey"');
        final rows = await db
            .customSelect('SELECT "id" FROM "$table" WHERE $where')
            .get();
        for (final row in rows) {
          await db.customStatement(
            'INSERT INTO "_rekey" ("old", "new") VALUES (?, ?)',
            [row.data['id'], uuid.v4()],
          );
        }
        for (final (target, column) in [(table, 'id'), ...references]) {
          await db.customStatement(
            'UPDATE "$target" SET "$column" = '
            '(SELECT "new" FROM "_rekey" WHERE "old" = "$target"."$column") '
            'WHERE "$column" IN (SELECT "old" FROM "_rekey")',
          );
        }
      }
      await db.customStatement('DROP TABLE "_rekey"');
      for (final table in AppDatabase.syncedTables) {
        final own = table == 'foods' ? 'WHERE "built_in" = 0' : '';
        await db.customStatement(
          'UPDATE "$table" SET "dirty" = 1, "synced_at" = NULL $own',
        );
      }
      await db.customStatement('UPDATE "ride_samples" SET "uploaded" = 0');
      await db.customStatement(
        'DELETE FROM "settings" WHERE "key" LIKE \'sync.cursor.%\' '
        'OR "key" IN (?, ?)',
        [refusedKey, lastSyncKey],
      );
      await db.batch((batch) => _saveSetting(batch, ownerKey, me));
    });
    db.notifyUpdates({
      for (final table in [
        ...AppDatabase.syncedTables,
        'ride_samples',
        'settings',
      ])
        TableUpdate(table),
    });
  }

  /// The tables whose ids [adoptLocalData] renews: the condition a row must
  /// meet, and every (table, column) that refers to it.
  static const _rekeyed = <(String, String, List<(String, String)>)>[
    ('sweat_tests', '1 = 1', []),
    (
      'foods',
      '"built_in" = 0',
      [('plan_items', 'food_id'), ('intake_logs', 'food_id')],
    ),
    ('ride_plans', '1 = 1', [('plan_items', 'plan_id'), ('rides', 'plan_id')]),
    ('plan_items', '1 = 1', []),
    (
      'rides',
      '1 = 1',
      [
        ('cues', 'ride_id'),
        ('intake_logs', 'ride_id'),
        ('ride_samples', 'ride_id'),
      ],
    ),
    ('cues', '1 = 1', []),
    ('intake_logs', '1 = 1', []),
  ];

  Future<SyncReport> _run() async {
    final progress = _Progress();
    try {
      final me = remote.userId;
      if (me == null) throw const _SyncStop('nobody is signed in');
      final owner = await _setting(ownerKey);
      if (owner != null && owner != me) {
        return const SyncReport(
          pushed: 0,
          pulled: 0,
          otherOwner: true,
          error:
              'Sync did not start: this phone holds another account\'s data.',
        );
      }
      if (owner == null) {
        // Claimed before anything is sent: from here on this phone's data
        // goes to this account and no other.
        await _write(() => db.batch((b) => _saveSetting(b, ownerKey, me)));
      }
      progress.owner = me;
      progress.refused = await _loadRefused();

      final tables = [
        for (final name in AppDatabase.syncedTables)
          syncTables.firstWhere(
            (table) => table.name == name,
            orElse: () => throw _SyncStop('no sync rules for $name'),
          ),
      ];
      for (final table in tables) {
        progress.doing = 'sending ${table.name}';
        await _push(table, progress);
      }
      for (final table in tables) {
        progress.doing = 'receiving ${table.name}';
        await _pull(table, progress);
      }
      progress.doing = 'sending $_sampleTable';
      await _pushSamples(progress);
      progress.doing = 'finishing';
      final refused = await _settleRefused(progress);
      await _write(
        () => db.batch((batch) {
          _saveSetting(batch, lastSyncKey, _now().toUtc().toIso8601String());
        }),
      );
      return SyncReport(
        pushed: progress.pushed,
        pulled: progress.pulled,
        refused: refused,
      );
    } catch (error) {
      // Only the step and the kind of failure. The error's own text is
      // dropped: a database or server message can quote the row it choked on.
      final reason = switch (error) {
        _SyncStop() => error.message,
        RemoteStoreException(:final code) =>
          code == null
              ? 'the server refused it'
              : 'the server refused it, code $code',
        _ => '${error.runtimeType}',
      };
      return SyncReport(
        pushed: progress.pushed,
        pulled: progress.pulled,
        error: 'Sync stopped while ${progress.doing}: $reason.',
      );
    }
  }

  /// Runs [body] in a transaction that refuses to start once [close] has
  /// been called. Every write to the phone goes through here.
  Future<T> _write<T>(Future<T> Function() body) => db.transaction(() async {
    _stopIfClosed();
    return body();
  });

  void _stopIfClosed() {
    if (_closed) throw const _SyncStop('it was cancelled');
  }

  /// Stops unless the account signed in now is the one this sync started
  /// for. Checked before every write to the server: signing out, or into
  /// another account, while a sync runs must not send one account's rows to
  /// the other.
  void _stopUnlessOwner(_Progress progress) {
    _stopIfClosed();
    if (remote.userId != progress.owner) {
      throw const _SyncStop('the account changed');
    }
  }

  // -- Push -----------------------------------------------------------------

  Future<void> _push(SyncTable table, _Progress progress) async {
    final name = table.name;
    final key = table.key;
    final changed = TableUpdate(name, kind: UpdateKind.update);

    final flag = table.ownerFlag;
    if (flag != null) {
      // The server's own rows are read-only there. An edit to one cannot be
      // sent, so it is not left waiting.
      final cleared = await _write(
        () => db.customUpdate(
          'UPDATE "$name" SET "dirty" = 0 WHERE "dirty" = 1 AND "$flag" = 1',
        ),
      );
      if (cleared > 0) db.notifyUpdates({changed});
    }

    final fixedKey = table.fixedKey;
    final rideColumn = table.rideColumn;
    final conditions = [
      '"dirty" = 1',
      '"$key" > ?',
      if (fixedKey != null) '"$key" = ?',
      if (flag != null) '"$flag" = 0',
      if (rideColumn != null)
        'EXISTS (SELECT 1 FROM "rides" AS "ride" '
            'WHERE "ride"."id" = "$name"."$rideColumn" '
            'AND "ride"."status" <> \'active\')',
      ?table.pushWhere,
    ];
    final select =
        'SELECT ${_quoted(table.columns.map((column) => column.name))} '
        'FROM "$name" WHERE ${conditions.join(' AND ')} '
        'ORDER BY "$key" LIMIT $pushBatchSize';
    final held = progress.refused[name] ?? const {};

    // Walks the dirty rows in key order rather than re-reading "the first
    // 200 dirty rows": a row the server skips stays dirty, and must not be
    // offered again in the same sync.
    var afterKey = '';
    while (true) {
      final rows = await db
          .customSelect(
            select,
            variables: [
              Variable<String>(afterKey),
              if (fixedKey != null) Variable<String>(fixedKey),
            ],
          )
          .get();
      if (rows.isEmpty) return;

      final batch = <_Outgoing>[];
      for (final row in rows) {
        final local = row.data;
        afterKey = fixedKey ?? (local[key] as String);
        final updatedAt = local['updated_at'] as String;
        // Refused for good, and not edited since: held back. A row refused
        // for want of its parent is tried again; the parent may be there now.
        final refusal = held[afterKey];
        if (refusal != null &&
            refusal.at == updatedAt &&
            refusal.code != _missingParent) {
          continue;
        }
        // Brought inside the server's CHECKs on the way: a row saved before
        // the app's limits matched them would otherwise be refused on every
        // sync. The server's copy then comes back down and replaces the
        // phone's.
        batch.add(
          _Outgoing(
            afterKey,
            updatedAt,
            ServerRules.serverSafe(name, table.toRemote(local)),
          ),
        );
      }
      if (batch.isNotEmpty) await _send(table, batch, progress);
      if (rows.length < pushBatchSize) return;
    }
  }

  /// Upserts [batch]. If the server refuses the whole statement for good,
  /// each row is sent on its own, so that only the rows it really refuses
  /// are held back.
  Future<void> _send(
    SyncTable table,
    List<_Outgoing> batch,
    _Progress progress,
  ) async {
    final name = table.name;
    final key = table.key;
    final fixedKey = table.fixedKey;
    final changed = TableUpdate(name, kind: UpdateKind.update);
    final markClean =
        'UPDATE "$name" SET "dirty" = 0, "synced_at" = ? '
        'WHERE "$key" = ? AND "updated_at" = ?';

    _stopUnlessOwner(progress);
    final List<Map<String, Object?>> stored;
    try {
      stored = await remote.upsert(name, [
        for (final row in batch) row.payload,
      ], onConflict: table.onConflict);
    } on RemoteStoreException catch (error) {
      if (!permanentRefusals.contains(error.code)) rethrow;
      if (batch.length > 1) {
        for (final row in batch) {
          await _send(table, [row], progress);
        }
        return;
      }
      final row = batch.single;
      await _hold(progress, name, row.key, row.updatedAt, error.code!);
      return;
    }
    _stopIfClosed();

    // Key → the updated_at that was sent.
    final sent = {for (final row in batch) row.key: row.updatedAt};

    // A row the server did not return was skipped as stale and stays
    // dirty; the pull settles it. A row edited while the request was in
    // flight no longer has the updated_at that was sent, and stays dirty
    // too.
    final accepted = <List<Object?>>[];
    final skipped = {...sent};
    for (final row in stored) {
      final rowKey = fixedKey ?? row[key];
      final sentAt = skipped.remove(rowKey);
      if (sentAt == null) continue;
      final syncedAt = SyncTable._syncedAt.toLocal(name, row['synced_at']);
      if (syncedAt == null) throw _SyncStop.unreadable(name, 'synced_at');
      accepted.add([syncedAt, rowKey, sentAt]);
    }
    if (skipped.isNotEmpty) {
      (progress.skipped[name] ??= {}).addAll(skipped);
    }
    if (accepted.isNotEmpty) {
      await _write(
        () => db.batch((batch) {
          for (final arguments in accepted) {
            batch.customStatement(markClean, arguments, [changed]);
          }
        }),
      );
      progress.pushed += accepted.length;
    }
  }

  /// Holds a row back from later syncs: the server refused it with [code],
  /// which no retry changes. Only while still signed in as the owner: a
  /// refusal because the sign-in has gone is no verdict on the row.
  Future<void> _hold(
    _Progress progress,
    String table,
    String key,
    String updatedAt,
    String code,
  ) async {
    _stopUnlessOwner(progress);
    (progress.refused[table] ??= {})[key] = (at: updatedAt, code: code);
    await _saveRefused(progress.refused);
  }

  // -- Pull -----------------------------------------------------------------

  Future<void> _pull(SyncTable table, _Progress progress) async {
    final name = table.name;
    final cursor = DateTime.tryParse(await _setting(cursorKey(name)) ?? '');
    final reached = await _read(
      table,
      progress,
      from: cursor?.subtract(cursorOverlap),
      cursor: cursor,
    );

    // Every row the server skipped as stale should by now have been replaced
    // by the server's version. One that was not is a row whose server version
    // this phone already had when it made its edit, with an updated_at that
    // did not move forward (its clock is behind, or was set back). Reading on
    // from the cursor never meets that row again, and it would be offered and
    // skipped on every sync for ever. So go back to where it was last seen.
    final unsettled = await _unsettled(table, progress.skipped[name]);
    if (unsettled != null) {
      await _read(
        table,
        progress,
        from: unsettled.lastSeen?.subtract(cursorOverlap),
        cursor: reached,
      );
    }
  }

  /// Reads and applies every row of [table] stamped after [from] (all of
  /// them when null), a page at a time. [cursor] is the table's stored
  /// cursor; it is moved forward as later stamps are stored, never back.
  /// Returns where it ends up.
  Future<DateTime?> _read(
    SyncTable table,
    _Progress progress, {
    required DateTime? from,
    required DateTime? cursor,
  }) async {
    final name = table.name;
    var after = from?.toUtc().toIso8601String();
    var limit = pullPageSize;

    while (true) {
      final page = await remote.changedSince(name, after: after, limit: limit);
      _stopIfClosed();
      if (page.isNotEmpty) {
        final rows = [for (final row in page) table.toLocal(row)];
        var newest = cursor;
        for (final row in rows) {
          final stamp = DateTime.parse(row['synced_at'] as String);
          if (newest == null || stamp.isAfter(newest)) newest = stamp;
        }
        final advanced = newest != cursor;
        progress.pulled += await _apply(
          table,
          rows,
          cursor: advanced ? newest!.toIso8601String() : null,
        );
        cursor = newest;
      }
      if (page.length < limit) return cursor;

      // A full page: there may be more. Asking for "later than the last
      // stamp" would lose rows, because a whole batch written in one
      // transaction shares one stamp and the page may have ended in the
      // middle of it. So the next request starts just before the page's last
      // stamp and reads that group again. The server's own text is passed
      // back, so no precision is lost on the way.
      final last = page.last['synced_at'];
      var index = page.length - 1;
      while (index >= 0 && page[index]['synced_at'] == last) {
        index--;
      }
      if (index >= 0) {
        after = page[index]['synced_at'] as String;
        limit = pullPageSize;
      } else {
        // The whole page is one stamp. Only a larger page can get past it.
        limit *= 2;
      }
    }
  }

  /// Looks for rows that the push offered and the server skipped
  /// ([skipped]: key → the `updated_at` that was sent) and that the pull has
  /// not touched. Null when there is none; otherwise the oldest server stamp
  /// any of them carries, or a null `lastSeen` when one has no stamp at all.
  Future<({DateTime? lastSeen})?> _unsettled(
    SyncTable table,
    Map<String, String>? skipped,
  ) async {
    if (skipped == null || skipped.isEmpty) return null;
    final key = table.key;
    final keys = skipped.keys.toList();
    var found = false;
    var neverSeen = false;
    DateTime? oldest;
    for (var start = 0; start < keys.length; start += _maxVariables) {
      final chunk = keys.skip(start).take(_maxVariables).toList();
      final rows = await db
          .customSelect(
            'SELECT "$key", "updated_at", "synced_at" FROM "${table.name}" '
            'WHERE "dirty" = 1 AND "$key" IN '
            '(${List.filled(chunk.length, '?').join(', ')})',
            variables: [for (final k in chunk) Variable<String>(k)],
          )
          .get();
      for (final row in rows) {
        // Edited since the push: that is a new edit, and goes up next time.
        if (row.data['updated_at'] != skipped[row.data[key]]) continue;
        found = true;
        final seen = DateTime.tryParse('${row.data['synced_at'] ?? ''}');
        if (seen == null) {
          neverSeen = true;
        } else if (oldest == null || seen.isBefore(oldest)) {
          oldest = seen;
        }
      }
    }
    if (!found) return null;
    return (lastSeen: neverSeen ? null : oldest);
  }

  /// Applies one page of server rows, already in local form, and moves the
  /// table's cursor to [cursor] (when not null), all in one transaction.
  /// Returns how many rows changed.
  Future<int> _apply(
    SyncTable table,
    List<Map<String, Object?>> rows, {
    required String? cursor,
  }) {
    final name = table.name;
    final key = table.key;
    final columns = table.localColumns;
    final upsert =
        'INSERT INTO "$name" (${_quoted(columns)}, "dirty") '
        'VALUES (${List.filled(columns.length, '?').join(', ')}, 0) '
        'ON CONFLICT ("$key") DO UPDATE SET '
        '${columns.where((c) => c != key).map((c) => '"$c" = excluded."$c"').join(', ')}, '
        '"dirty" = 0';
    final changed = [TableUpdate(name)];

    // A page that arrives after close() is dropped: the phone may have been
    // wiped while it was on its way.
    return _write(() async {
      final keys = [for (final row in rows) row[key] as String];
      final existing = <String, Map<String, Object?>>{};
      for (var start = 0; start < keys.length; start += _maxVariables) {
        final chunk = keys.skip(start).take(_maxVariables).toList();
        final found = await db
            .customSelect(
              'SELECT ${_quoted(columns)}, "dirty" FROM "$name" '
              'WHERE "$key" IN (${List.filled(chunk.length, '?').join(', ')})',
              variables: [for (final k in chunk) Variable<String>(k)],
            )
            .get();
        for (final row in found) {
          existing[row.data[key] as String] = row.data;
        }
      }

      var applied = 0;
      await db.batch((batch) {
        for (final row in rows) {
          if (!_shouldApply(columns, existing[row[key]], row)) continue;
          applied++;
          batch.customStatement(upsert, [
            for (final column in columns) row[column],
          ], changed);
        }
        if (cursor != null) {
          _saveSetting(batch, cursorKey(name), cursor);
        }
      });
      return applied;
    });
  }

  /// Whether the server's row [theirs] replaces the local row [mine].
  static bool _shouldApply(
    List<String> columns,
    Map<String, Object?>? mine,
    Map<String, Object?> theirs,
  ) {
    if (mine == null) return true;
    if (mine['dirty'] != 0) {
      // An unsent local edit. The newest edit wins, and a tie goes to the
      // server: it is what the server did when it skipped the push, and it
      // is what stops the row being offered for ever.
      final local = DateTime.tryParse('${mine['updated_at']}');
      final remote = DateTime.parse(theirs['updated_at'] as String);
      return local == null || !remote.isBefore(local);
    }
    // Nothing unsent: the server's row is taken, unless it is exactly what
    // is already here (the overlap re-reads the latest rows on every sync).
    return columns.any((column) => mine[column] != theirs[column]);
  }

  // -- GPS samples ------------------------------------------------------------

  Future<void> _pushSamples(_Progress progress) async {
    const changed = [TableUpdate(_sampleTable, kind: UpdateKind.update)];
    const markUploaded =
        'UPDATE "$_sampleTable" SET "uploaded" = 1 '
        'WHERE "ride_id" = ? AND "t_s" = ?';

    while (true) {
      // Asked before every batch: the rider can switch route backup off
      // while a long track is going up.
      if (!await _routeBackupAllowed()) return;
      // A track the server refused for good is held back until its ride
      // is edited again.
      final held = [
        for (final MapEntry(key: ride, value: refusal)
            in (progress.refused[_sampleTable] ?? const {}).entries)
          (ride, refusal.at),
      ];
      final select =
          'SELECT ${_sampleColumns.map((c) => '"s"."${c.name}" AS "${c.name}"').join(', ')}, '
          '"r"."updated_at" AS "ride_updated_at" '
          'FROM "$_sampleTable" AS "s" '
          'JOIN "rides" AS "r" ON "r"."id" = "s"."ride_id" '
          'WHERE "s"."uploaded" = 0 '
          // Only for a ride the server already has, as it stands now.
          'AND "r"."dirty" = 0 AND "r"."synced_at" IS NOT NULL '
          'AND "r"."status" <> \'active\' AND "r"."deleted_at" IS NULL '
          '${[for (final _ in held) 'AND NOT ("s"."ride_id" = ? AND "r"."updated_at" = ?) '].join()}'
          'ORDER BY "s"."ride_id", "s"."t_s" LIMIT $sampleBatchSize';
      final rows = await db
          .customSelect(
            select,
            variables: [
              for (final (ride, at) in held) ...[
                Variable<String>(ride),
                Variable<String>(at),
              ],
            ],
          )
          .get();
      if (rows.isEmpty) return;

      // One ride's samples at a time when the server refuses a batch for
      // good, so one bad track does not hold back the others.
      final byRide = <String, List<QueryRow>>{};
      for (final row in rows) {
        (byRide[row.data['ride_id'] as String] ??= []).add(row);
      }
      Future<bool> send(List<QueryRow> part) async {
        _stopUnlessOwner(progress);
        try {
          await remote.insertIgnoringDuplicates(_sampleTable, [
            for (final row in part)
              ServerRules.serverSafe(_sampleTable, {
                for (final column in _sampleColumns)
                  column.name: column.toRemote(row.data[column.name]),
              }),
          ], onConflict: 'ride_id,t_s');
          return true;
        } on RemoteStoreException catch (error) {
          if (!permanentRefusals.contains(error.code)) rethrow;
          if (byRide.length > 1 && part.length == rows.length) return false;
          final ride = part.first;
          await _hold(
            progress,
            _sampleTable,
            ride.data['ride_id'] as String,
            ride.data['ride_updated_at'] as String,
            error.code!,
          );
          return false;
        }
      }

      final uploaded = <QueryRow>[];
      if (await send(rows)) {
        uploaded.addAll(rows);
      } else if (byRide.length > 1) {
        for (final part in byRide.values) {
          if (await send(part)) uploaded.addAll(part);
        }
      }
      if (uploaded.isNotEmpty) {
        await _write(
          () => db.batch((batch) {
            for (final row in uploaded) {
              batch.customStatement(markUploaded, [
                row.data['ride_id'],
                row.data['t_s'],
              ], changed);
            }
          }),
        );
      }
      if (rows.length < sampleBatchSize) return;
    }
  }

  /// Whether raw GPS may leave the phone: only with a live profile that has
  /// route backup switched on. Anything else, including no profile at all,
  /// means no.
  Future<bool> _routeBackupAllowed() async {
    final rows = await db
        .customSelect(
          'SELECT "route_backup" FROM "profiles" '
          'WHERE "id" = ? AND "deleted_at" IS NULL',
          variables: [const Variable<String>(Profiles.me)],
        )
        .get();
    return rows.length == 1 && rows.single.data['route_backup'] == 1;
  }

  // -- Rows the server refused ------------------------------------------------

  Future<Map<String, Map<String, _Refusal>>> _loadRefused() async =>
      _parseRefused(await _setting(refusedKey));

  /// The rows held back as of the last sync, read from the [refusedKey]
  /// setting's value [json].
  static List<RefusedRow> refusedIn(String? json) => [
    for (final MapEntry(key: table, value: rows) in _parseRefused(json).entries)
      for (final MapEntry(:key, :value) in rows.entries)
        RefusedRow(table, key, value.code),
  ];

  static Map<String, Map<String, _Refusal>> _parseRefused(String? text) {
    final out = <String, Map<String, _Refusal>>{};
    if (text == null) return out;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) return out;
      for (final MapEntry(key: table, value: rows) in decoded.entries) {
        if (table is! String || rows is! Map) continue;
        for (final MapEntry(key: key, value: entry) in rows.entries) {
          if (key is String &&
              entry is List &&
              entry.length == 2 &&
              entry[0] is String &&
              entry[1] is String) {
            (out[table] ??= {})[key] = (
              at: entry[0] as String,
              code: entry[1] as String,
            );
          }
        }
      }
    } on FormatException {
      // Unreadable: start again. At worst a refused row is offered once more.
    }
    return out;
  }

  Future<void> _saveRefused(Map<String, Map<String, _Refusal>> refused) {
    final json = jsonEncode({
      for (final MapEntry(key: table, value: rows) in refused.entries)
        if (rows.isNotEmpty)
          table: {
            for (final MapEntry(:key, :value) in rows.entries)
              key: [value.at, value.code],
          },
    });
    return _write(() => db.batch((b) => _saveSetting(b, refusedKey, json)));
  }

  /// Forgets refused rows that have since been edited, replaced by the
  /// server's copy or removed, and lists the ones still held back.
  Future<List<RefusedRow>> _settleRefused(_Progress progress) async {
    final refused = progress.refused;
    var changed = false;
    for (final MapEntry(key: table, value: rows) in refused.entries) {
      final isSamples = table == _sampleTable;
      final sync = isSamples
          ? null
          : syncTables.where((t) => t.name == table).firstOrNull;
      for (final key in rows.keys.toList()) {
        final QueryRow? row;
        if (isSamples) {
          row = await db
              .customSelect(
                'SELECT "updated_at" FROM "rides" WHERE "id" = ? '
                'AND EXISTS (SELECT 1 FROM "$_sampleTable" '
                'WHERE "ride_id" = ? AND "uploaded" = 0)',
                variables: [Variable<String>(key), Variable<String>(key)],
              )
              .getSingleOrNull();
        } else if (sync == null) {
          row = null;
        } else {
          row = await db
              .customSelect(
                'SELECT "updated_at" FROM "$table" '
                'WHERE "${sync.key}" = ? AND "dirty" = 1',
                variables: [Variable<String>(sync.fixedKey ?? key)],
              )
              .getSingleOrNull();
        }
        if (row == null || row.data['updated_at'] != rows[key]!.at) {
          rows.remove(key);
          changed = true;
        }
      }
    }
    if (changed) await _saveRefused(refused);
    return [
      for (final MapEntry(key: table, value: rows) in refused.entries)
        for (final MapEntry(:key, :value) in rows.entries)
          RefusedRow(table, key, value.code),
    ];
  }

  // -- Settings ---------------------------------------------------------------

  Future<String?> _setting(String key) async {
    final row = await db
        .customSelect(
          'SELECT "value" FROM "settings" WHERE "key" = ?',
          variables: [Variable<String>(key)],
        )
        .getSingleOrNull();
    return row?.data['value'] as String?;
  }

  static void _saveSetting(Batch batch, String key, String value) {
    batch.customStatement(
      'INSERT INTO "settings" ("key", "value") VALUES (?, ?) '
      'ON CONFLICT ("key") DO UPDATE SET "value" = excluded."value"',
      [key, value],
      const [TableUpdate('settings')],
    );
  }

  /// SQLite's limit on bound variables is far higher; this just keeps one
  /// statement to a sensible size.
  static const _maxVariables = 500;

  static String _quoted(Iterable<String> names) {
    return names.map((name) => '"$name"').join(', ');
  }
}

typedef _Refusal = ({String at, String code});

/// One row on its way up: its key, the `updated_at` being sent, and the
/// payload.
final class _Outgoing {
  const _Outgoing(this.key, this.updatedAt, this.payload);

  final String key;
  final String updatedAt;
  final Map<String, Object?> payload;
}

final class _Progress {
  int pushed = 0;
  int pulled = 0;
  String doing = 'starting';

  /// The account this sync runs for.
  String? owner;

  /// Per table: rows held back because the server refused them for good,
  /// as key → the `updated_at` that was refused and the server's code.
  Map<String, Map<String, _Refusal>> refused = {};

  /// Per table: the rows this sync offered and the server skipped as stale,
  /// as key → the `updated_at` that was sent.
  final skipped = <String, Map<String, String>>{};
}

/// A reason to stop that is safe to show: it names tables and columns, never
/// what was in them.
final class _SyncStop implements Exception {
  const _SyncStop(this.message);

  const _SyncStop.unreadable(String table, String column)
    : message = 'the server sent $table.$column in a form this app cannot use';

  final String message;
}

/// [SyncService.adoptLocalData] was asked for while a ride is in progress.
/// The ride's live session packs its foods by their ids, so nothing may be
/// renamed until the ride is finished or ended.
final class RideInProgressException implements Exception {
  const RideInProgressException();

  @override
  String toString() => 'RideInProgressException: finish the ride first';
}
