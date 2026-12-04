import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/server_rules.dart';
import 'package:fuelcue/data/sync/remote_store.dart';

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
  const SyncColumn(this.name, this.type);
  const SyncColumn.text(this.name) : type = SyncType.text;
  const SyncColumn.integer(this.name) : type = SyncType.integer;
  const SyncColumn.real(this.name) : type = SyncType.real;
  const SyncColumn.boolean(this.name) : type = SyncType.boolean;
  const SyncColumn.dateTime(this.name) : type = SyncType.dateTime;
  const SyncColumn.json(this.name) : type = SyncType.json;

  final String name;
  final SyncType type;

  /// The JSON value to send for the SQLite value [local].
  Object? toRemote(Object? local) {
    if (local == null) return null;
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
    if (remote == null) return null;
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
/// state (`rides.name`, `setup_json`, `engine_json`, `carbs_g`, `fluid_ml`,
/// `carb_g_per_h`, `fully_fueled`, and `cues.engine_id`).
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

/// What one [SyncService.sync] did.
final class SyncReport {
  const SyncReport({required this.pushed, required this.pulled, this.error});

  /// Local edits the server stored. GPS samples are not counted.
  final int pushed;

  /// Rows from the server that changed something on this phone. A row that
  /// arrives again unchanged is not counted.
  final int pulled;

  /// Why the sync stopped early, or null when it ran to the end. A short
  /// message naming the step and the kind of failure; it never contains row
  /// data.
  final String? error;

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

  Future<SyncReport>? _running;

  /// Pushes local edits, then pulls server changes.
  ///
  /// Never throws: a failure is reported in [SyncReport.error] (a short
  /// message with no row data in it) and the sync stops there, leaving unsent
  /// rows dirty for next time.
  ///
  /// GPS samples go up last, after the pull, so that the rider's consent and
  /// each ride's deletion state are the newest known when they are checked.
  ///
  /// A call made while a sync is running joins that sync.
  Future<SyncReport> sync() {
    return _running ??= _run().whenComplete(() => _running = null);
  }

  Future<SyncReport> _run() async {
    final progress = _Progress();
    try {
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
      await _pushSamples();
      progress.doing = 'finishing';
      await db.batch((batch) {
        _saveSetting(batch, lastSyncKey, _now().toUtc().toIso8601String());
      });
      return SyncReport(pushed: progress.pushed, pulled: progress.pulled);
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

  // -- Push -----------------------------------------------------------------

  Future<void> _push(SyncTable table, _Progress progress) async {
    final name = table.name;
    final key = table.key;
    final changed = TableUpdate(name, kind: UpdateKind.update);

    final flag = table.ownerFlag;
    if (flag != null) {
      // The server's own rows are read-only there. An edit to one cannot be
      // sent, so it is not left waiting.
      final cleared = await db.customUpdate(
        'UPDATE "$name" SET "dirty" = 0 WHERE "dirty" = 1 AND "$flag" = 1',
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
    final markClean =
        'UPDATE "$name" SET "dirty" = 0, "synced_at" = ? '
        'WHERE "$key" = ? AND "updated_at" = ?';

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

      // Key → the updated_at that is being sent.
      final sent = <String, String>{};
      final payload = <Map<String, Object?>>[];
      for (final row in rows) {
        final local = row.data;
        afterKey = fixedKey ?? (local[key] as String);
        sent[afterKey] = local['updated_at'] as String;
        // Brought inside the server's CHECKs on the way: a row saved before
        // the app's limits matched them would otherwise be refused on every
        // sync, and stop every table after it. The server's copy then comes
        // back down and replaces the phone's.
        payload.add(ServerRules.serverSafe(name, table.toRemote(local)));
      }

      final stored = await remote.upsert(
        name,
        payload,
        onConflict: table.onConflict,
      );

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
        await db.batch((batch) {
          for (final arguments in accepted) {
            batch.customStatement(markClean, arguments, [changed]);
          }
        });
        progress.pushed += accepted.length;
      }
      if (rows.length < pushBatchSize) return;
    }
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

    return db.transaction(() async {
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

  Future<void> _pushSamples() async {
    final select =
        'SELECT ${_sampleColumns.map((c) => '"s"."${c.name}" AS "${c.name}"').join(', ')} '
        'FROM "$_sampleTable" AS "s" '
        'JOIN "rides" AS "r" ON "r"."id" = "s"."ride_id" '
        'WHERE "s"."uploaded" = 0 '
        // Only for a ride the server already has, as it stands now.
        'AND "r"."dirty" = 0 AND "r"."synced_at" IS NOT NULL '
        'AND "r"."status" <> \'active\' AND "r"."deleted_at" IS NULL '
        'ORDER BY "s"."ride_id", "s"."t_s" LIMIT $sampleBatchSize';
    const markUploaded =
        'UPDATE "$_sampleTable" SET "uploaded" = 1 '
        'WHERE "ride_id" = ? AND "t_s" = ?';
    const changed = [TableUpdate(_sampleTable, kind: UpdateKind.update)];

    while (true) {
      // Asked before every batch: the rider can switch route backup off
      // while a long track is going up.
      if (!await _routeBackupAllowed()) return;
      final rows = await db.customSelect(select).get();
      if (rows.isEmpty) return;
      await remote.insertIgnoringDuplicates(_sampleTable, [
        for (final row in rows)
          ServerRules.serverSafe(_sampleTable, {
            for (final column in _sampleColumns)
              column.name: column.toRemote(row.data[column.name]),
          }),
      ], onConflict: 'ride_id,t_s');
      await db.batch((batch) {
        for (final row in rows) {
          batch.customStatement(markUploaded, [
            row.data['ride_id'],
            row.data['t_s'],
          ], changed);
        }
      });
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

final class _Progress {
  int pushed = 0;
  int pulled = 0;
  String doing = 'starting';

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
