import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'remote_store.dart';
import 'secure_session_storage.dart';

/// The rider's optional account. FuelCue works fully without one; signing in
/// only adds a copy of their data on the server so it can be restored.
abstract interface class Account {
  /// The signed-in rider's email, or null when signed out.
  String? get email;

  /// Emits whenever [email] changes.
  Stream<String?> get changes;

  /// Emails a one-time code. No password is ever created or stored.
  Future<void> sendCode(String email);

  /// Signs in with the code from the email.
  Future<void> verify(String email, String code);

  Future<void> signOut();

  /// The server, for the sync code. Only useful while signed in.
  RemoteStore get remote;
}

/// Build-time configuration for the server.
///
/// Passed with `--dart-define` so no key is written into source control:
///
///     flutter run --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///                 --dart-define=SUPABASE_ANON_KEY=...
///
/// Only the public (anon / publishable) key may ever be given here. It is
/// safe in an app because row-level security decides what it can reach.
/// The service-role key bypasses those rules and must never leave the
/// server.
abstract final class ServerConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publicKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isSet => url.isNotEmpty && publicKey.isNotEmpty;
}

/// [Account] backed by Supabase Auth with emailed one-time codes.
///
/// NOT TESTED against a live project: there is none in the development
/// environment. The calls were checked against the supabase_flutter source.
final class SupabaseAccount implements Account {
  SupabaseAccount._(this._client);

  final SupabaseClient _client;

  /// Connects to the configured project, or returns null when this build
  /// has no server configured or it cannot be reached at start-up.
  static Future<SupabaseAccount?> connect() async {
    if (!ServerConfig.isSet) return null;
    try {
      final supabase = await Supabase.initialize(
        url: ServerConfig.url,
        publishableKey: ServerConfig.publicKey,
        // Tokens in the Android Keystore, not in SharedPreferences.
        authOptions: secureAuthOptions(ServerConfig.url),
      );
      await SecurePkceStorage.forgetLegacy(
        SharedPreferencesGotrueAsyncStorage(),
      );
      return SupabaseAccount._(supabase.client);
    } on Object {
      return null;
    }
  }

  @override
  String? get email => _client.auth.currentUser?.email;

  @override
  Stream<String?> get changes =>
      _client.auth.onAuthStateChange.map((state) => state.session?.user.email);

  @override
  Future<void> sendCode(String email) =>
      _client.auth.signInWithOtp(email: email.trim(), shouldCreateUser: true);

  @override
  Future<void> verify(String email, String code) => _client.auth.verifyOTP(
    email: email.trim(),
    token: code.trim(),
    type: OtpType.email,
  );

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  RemoteStore get remote => SupabaseRemoteStore(_client);
}
