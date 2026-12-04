import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/data/sync/secure_session_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// The account's tokens must live in the Keystore (flutter_secure_storage),
// never in SharedPreferences, the plain XML file supabase_flutter uses by
// default. These run against both plugins' in-memory test stores.

const _url = 'https://abcdefgh.supabase.co';
const _session = '{"access_token":"a","refresh_token":"r"}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, String> secure;

  setUp(() {
    secure = <String, String>{};
    FlutterSecureStorage.setMockInitialValues(secure);
  });

  Future<Map<String, Object>> preferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return {for (final key in prefs.getKeys()) key: prefs.get(key)!};
  }

  SecureSessionStorage storage() => SecureSessionStorage(
    legacy: SharedPreferencesLocalStorage(
      persistSessionKey: SecureSessionStorage.legacyKey(_url),
    ),
  );

  test('the legacy key is the one supabase_flutter used', () {
    expect(SecureSessionStorage.legacyKey(_url), 'sb-abcdefgh-auth-token');
  });

  test('a session is written to secure storage and nowhere else', () async {
    SharedPreferences.setMockInitialValues({});
    final store = storage();
    await store.initialize();
    expect(await store.hasAccessToken(), isFalse);

    await store.persistSession(_session);
    expect(secure, {SecureSessionStorage.key: _session});
    expect(await preferences(), isEmpty);
    expect(await store.hasAccessToken(), isTrue);
    expect(await store.accessToken(), _session);

    await store.removePersistedSession();
    expect(secure, isEmpty);
    expect(await store.hasAccessToken(), isFalse);
  });

  test('a session left in SharedPreferences is moved once, then deleted '
      'there', () async {
    SharedPreferences.setMockInitialValues({
      'sb-abcdefgh-auth-token': _session,
      'unrelated': 'kept',
    });
    final store = storage();
    await store.initialize();

    expect(secure, {SecureSessionStorage.key: _session});
    expect(await preferences(), {'unrelated': 'kept'});
    expect(await store.accessToken(), _session, reason: 'still signed in');

    // The next start finds nothing left to move and keeps the session.
    await storage().initialize();
    expect(secure, {SecureSessionStorage.key: _session});
  });

  test('an old copy never replaces a newer secure session', () async {
    secure[SecureSessionStorage.key] = 'newer';
    SharedPreferences.setMockInitialValues({
      'sb-abcdefgh-auth-token': _session,
    });
    await storage().initialize();
    expect(secure, {SecureSessionStorage.key: 'newer'});
    expect(await preferences(), isEmpty);
  });

  test(
    'the PKCE verifier goes to secure storage; an old one is deleted',
    () async {
      SharedPreferences.setMockInitialValues({
        SecurePkceStorage.verifierKey: 'old-verifier',
      });
      const pkce = SecurePkceStorage();
      await pkce.setItem(key: SecurePkceStorage.verifierKey, value: 'v');
      expect(await pkce.getItem(key: SecurePkceStorage.verifierKey), 'v');
      expect(secure.keys.single, startsWith(SecurePkceStorage.prefix));

      await SecurePkceStorage.forgetLegacy(
        SharedPreferencesGotrueAsyncStorage(),
      );
      expect(await preferences(), isEmpty);

      await pkce.removeItem(key: SecurePkceStorage.verifierKey);
      expect(secure, isEmpty);
    },
  );

  test('the options handed to Supabase.initialize use both stores', () {
    final options = secureAuthOptions(_url);
    expect(options.localStorage, isA<SecureSessionStorage>());
    expect(
      (options.localStorage! as SecureSessionStorage).legacy,
      isA<SharedPreferencesLocalStorage>().having(
        (s) => s.persistSessionKey,
        'key',
        'sb-abcdefgh-auth-token',
      ),
    );
    expect(options.pkceAsyncStorage, isA<SecurePkceStorage>());
  });
}
