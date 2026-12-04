import 'package:supabase_flutter/supabase_flutter.dart';

/// The server, as the sync code sees it. One implementation talks to Supabase;
/// tests use a fake.
abstract interface class RemoteStore {
  /// The id of the account signed in now, or null when signed out. The sync
  /// checks it against the account the phone's data belongs to.
  String? get userId;

  /// Upserts [rows] into [table], resolving conflicts on [onConflict]
  /// (comma-separated column list).
  ///
  /// Returns the rows the server actually stored (each including
  /// `synced_at`). A row the server skipped as stale is simply absent from
  /// the result.
  Future<List<Map<String, Object?>>> upsert(
    String table,
    List<Map<String, Object?>> rows, {
    required String onConflict,
  });

  /// Inserts rows, ignoring ones that already exist (append-only tables).
  Future<void> insertIgnoringDuplicates(
    String table,
    List<Map<String, Object?>> rows, {
    required String onConflict,
  });

  /// Rows of [table] visible to the signed-in rider whose `synced_at` is
  /// later than [after] (all rows when null), ordered by `synced_at`
  /// ascending, at most [limit].
  Future<List<Map<String, Object?>>> changedSince(
    String table, {
    String? after,
    required int limit,
  });

  /// Calls the `delete_my_account` function.
  Future<void> deleteAccount();
}

/// What a [RemoteStore] throws when the server answers with a refusal.
///
/// It carries the server's error code (a Postgres SQLSTATE such as `23503`,
/// or a PostgREST code such as `PGRST204`) and nothing else. The server's
/// message and details are dropped on purpose: Postgres quotes the row it
/// rejected ("Failing row contains (...)"), and that text must not reach a
/// log or a screen.
final class RemoteStoreException implements Exception {
  const RemoteStoreException(this.code);

  final String? code;

  @override
  String toString() => 'RemoteStoreException(${code ?? 'no code'})';
}

/// [RemoteStore] over Supabase's PostgREST API.
///
/// NOT TESTED. There is no Supabase project in the development environment,
/// so nothing in this class has ever been run: not the requests it builds,
/// not the shape of what comes back, not how row-level security or the
/// `stamp_synced_row` trigger react to them. The method names and parameters
/// were checked against the source of postgrest 2.9.1; the sync logic itself
/// is tested against a fake (test/data/sync_service_test.dart). Before
/// release, run a sync by hand with two accounts on two phones.
///
/// Two things about the project's settings that this class relies on:
///
///  * The API's "Max rows" setting must be at least the sync's page size
///    (500; Supabase's default is 1000). A smaller cap makes every page look
///    like the last one and the pull stops early.
///  * The session must be signed in. Signed out, row-level security returns
///    no rows and refuses every write.
final class SupabaseRemoteStore implements RemoteStore {
  const SupabaseRemoteStore(this._client);

  final SupabaseClient _client;

  @override
  String? get userId => _client.auth.currentUser?.id;

  @override
  Future<List<Map<String, Object?>>> upsert(
    String table,
    List<Map<String, Object?>> rows, {
    required String onConflict,
  }) {
    return _guard(
      () => _client.from(table).upsert(rows, onConflict: onConflict).select(),
    );
  }

  @override
  Future<void> insertIgnoringDuplicates(
    String table,
    List<Map<String, Object?>> rows, {
    required String onConflict,
  }) {
    return _guard<void>(
      () => _client
          .from(table)
          .upsert(rows, onConflict: onConflict, ignoreDuplicates: true),
    );
  }

  @override
  Future<List<Map<String, Object?>>> changedSince(
    String table, {
    String? after,
    required int limit,
  }) {
    return _guard(() {
      var query = _client.from(table).select();
      if (after != null) {
        query = query.gt('synced_at', after);
      }
      // order() is descending unless told otherwise.
      return query.order('synced_at', ascending: true).limit(limit);
    });
  }

  @override
  Future<void> deleteAccount() {
    return _guard<void>(() => _client.rpc<void>('delete_my_account'));
  }

  /// Runs [request], reducing a refusal from the server to its code.
  static Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on PostgrestException catch (e) {
      throw RemoteStoreException(e.code);
    }
  }
}
