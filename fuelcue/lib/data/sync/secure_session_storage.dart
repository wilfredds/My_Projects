import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps the account's session (access and refresh token) in the Android
/// Keystore through flutter_secure_storage, as the database key already is.
///
/// supabase_flutter's default keeps it in SharedPreferences, a plain XML
/// file: whoever can read the app's files (a rooted or forensically copied
/// phone, the attacker the encrypted database is there to stop) would get a
/// long-lived refresh token and, with it, everything synced to the server.
///
/// A session left in SharedPreferences by an earlier version of the app is
/// moved here once, on [initialize], and deleted there.
final class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage({
    this._storage = const FlutterSecureStorage(),
    this.legacy,
  });

  /// Where the session lives in secure storage.
  static const key = 'fuelcue.auth.session.v1';

  final FlutterSecureStorage _storage;

  /// Where earlier versions kept the session. Emptied on [initialize].
  final LocalStorage? legacy;

  /// The key supabase_flutter used for the session in SharedPreferences.
  static String legacyKey(String url) =>
      'sb-${Uri.parse(url).host.split('.').first}-auth-token';

  @override
  Future<void> initialize() async {
    final old = legacy;
    if (old == null) return;
    String? session;
    try {
      await old.initialize();
      if (await old.hasAccessToken()) session = await old.accessToken();
    } on Object {
      // Unreadable: nothing to carry over. The rider signs in again.
    }
    if (session != null && !await _storage.containsKey(key: key)) {
      await _storage.write(key: key, value: session);
    }
    try {
      await old.removePersistedSession();
    } on Object {
      // Never stored there, or the preferences cannot be opened at all.
    }
  }

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: key);

  @override
  Future<String?> accessToken() => _storage.read(key: key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: key);
}

/// The one-time PKCE code verifier, kept in secure storage too.
///
/// It only matters between asking for a sign-in and finishing it, so an
/// earlier version's copy in SharedPreferences is simply deleted
/// ([forgetLegacy]) rather than moved.
final class SecurePkceStorage extends GotrueAsyncStorage {
  const SecurePkceStorage({this._storage = const FlutterSecureStorage()});

  static const prefix = 'fuelcue.auth.pkce.';

  /// The name gotrue gives the verifier.
  static const verifierKey = 'supabase.auth.token-code-verifier';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> getItem({required String key}) =>
      _storage.read(key: '$prefix$key');

  @override
  Future<void> setItem({required String key, required String value}) =>
      _storage.write(key: '$prefix$key', value: value);

  @override
  Future<void> removeItem({required String key}) =>
      _storage.delete(key: '$prefix$key');

  /// Deletes the verifier an earlier version left in [legacy].
  static Future<void> forgetLegacy(GotrueAsyncStorage legacy) async {
    try {
      await legacy.removeItem(key: verifierKey);
    } on Object {
      // Nothing there to remove.
    }
  }
}

/// The auth options that keep every token out of SharedPreferences.
FlutterAuthClientOptions secureAuthOptions(String url) =>
    FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(
        legacy: SharedPreferencesLocalStorage(
          persistSessionKey: SecureSessionStorage.legacyKey(url),
        ),
      ),
      pkceAsyncStorage: const SecurePkceStorage(),
    );
