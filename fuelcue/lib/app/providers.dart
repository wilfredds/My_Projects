import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuel_engine/fuel_engine.dart';

import '../data/db/database.dart';
import '../data/repository.dart';
import '../data/sync/account.dart';
import '../data/sync/sync_service.dart';
import '../data/weather_client.dart';
import '../ride/platform_io.dart';
import '../ride/ride_io.dart';
import '../ride/ride_session.dart';

/// The encrypted database. Opened in main() before the first frame and
/// handed in as an override: nothing in the app can run without it.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw StateError('databaseProvider must be overridden in main()'),
);

final repositoryProvider = Provider<Repository>(
  (ref) => Repository(ref.watch(databaseProvider)),
);

/// The rider's optional account, or null when this build has no server
/// configured. Also handed in from main().
final accountProvider = Provider<Account?>((ref) => null);

/// Makes the sensors for one ride. Tests override this with a script.
final sensorsFactoryProvider = Provider<RideSensors Function()>(
  (ref) => PhoneSensors.new,
);

/// Voice, vibration and notifications. One for the life of the app.
final cueOutputProvider = Provider<CueOutput>((ref) {
  final output = PhoneOutput();
  ref.onDispose(output.dispose);
  return output;
});

final weatherClientProvider = Provider<WeatherClient>((ref) {
  final client = WeatherClient();
  ref.onDispose(client.close);
  return client;
});

final profileProvider = StreamProvider<ProfileRow?>(
  (ref) => ref.watch(repositoryProvider).watchProfile(),
);

final settingsProvider = StreamProvider<Map<String, String>>(
  (ref) => ref.watch(repositoryProvider).watchSettings(),
);

final foodsProvider = StreamProvider<List<FoodRow>>(
  (ref) => ref.watch(repositoryProvider).watchFoods(),
);

final ridesProvider = StreamProvider<List<RideRow>>(
  (ref) => ref.watch(repositoryProvider).watchRides(),
);

final plansProvider = StreamProvider<List<RidePlanRow>>(
  (ref) => ref.watch(repositoryProvider).watchPlans(),
);

final weightsProvider = StreamProvider<List<WeightEntry>>(
  (ref) => ref.watch(repositoryProvider).watchWeights(),
);

final sweatTestsProvider = StreamProvider<List<SweatTestRow>>(
  (ref) => ref.watch(repositoryProvider).watchSweatTests(),
);

/// The ride that is open in the database, whether or not this run of the
/// app is driving it.
final activeRideProvider = StreamProvider<RideRow?>(
  (ref) => ref.watch(repositoryProvider).watchActiveRide(),
);

final rideDetailProvider = FutureProvider.family<RideDetail?, String>(
  (ref, id) => ref.watch(repositoryProvider).rideDetail(id),
);

/// The language picked on the first screen, before there is a profile to
/// store it in.
final languageOverrideProvider = NotifierProvider<LanguageOverride, String?>(
  LanguageOverride.new,
);

final class LanguageOverride extends Notifier<String?> {
  @override
  String? build() => null;

  void choose(String code) => state = code;
}

/// The languages FuelCue speaks.
const supportedLanguages = ['en', 'tl'];

/// The app's language: the rider's choice once they have a profile, the
/// phone's language before that, English if the phone speaks neither.
final localeProvider = Provider<Locale>((ref) {
  final chosen =
      ref.watch(profileProvider).value?.language ??
      ref.watch(languageOverrideProvider);
  if (chosen != null && supportedLanguages.contains(chosen)) {
    return Locale(chosen);
  }
  final device = PlatformDispatcher.instance.locale.languageCode;
  if (device == 'tl' || device == 'fil') return const Locale('tl');
  return const Locale('en');
});

/// Whether a ride advances by itself once a second. Tests turn this off and
/// move the clock by hand.
final rideAutoTickProvider = Provider<bool>((ref) => true);

/// The ride this run of the app is driving, if any.
final rideSessionProvider = NotifierProvider<RideSessionController, RideSession?>(
  RideSessionController.new,
);

final class RideSessionController extends Notifier<RideSession?> {
  /// Kept beside [state] because a provider may not read its own state
  /// while it is being disposed.
  RideSession? _current;

  @override
  RideSession? build() {
    ref.onDispose(() => _current?.detach());
    return null;
  }

  void _set(RideSession? session) {
    _current = session;
    state = session;
  }

  Future<RideSession> start({
    required RideSetup setup,
    required String name,
    String? planId,
  }) async {
    final repo = ref.read(repositoryProvider);
    final session = await RideSession.start(
      repo: repo,
      sensors: ref.read(sensorsFactoryProvider)(),
      output: ref.read(cueOutputProvider),
      options: await RideOptions.load(repo),
      setup: setup,
      name: name,
      planId: planId,
      autoTick: ref.read(rideAutoTickProvider),
    );
    _set(session);
    return session;
  }

  /// Picks up the ride left open by a previous run, or returns the one
  /// already running.
  Future<RideSession?> resume() async {
    final current = state;
    if (current != null && !current.isClosed) return current;
    final repo = ref.read(repositoryProvider);
    final session = await RideSession.resume(
      repo: repo,
      sensors: ref.read(sensorsFactoryProvider)(),
      output: ref.read(cueOutputProvider),
      options: await RideOptions.load(repo),
      autoTick: ref.read(rideAutoTickProvider),
    );
    _set(session);
    return session;
  }

  Future<String?> finish({bool discard = false}) async {
    final session = state;
    if (session == null) return null;
    final id = await session.finish(discard: discard);
    _set(null);
    return id;
  }

  /// Ends a ride from a previous run without starting the sensors.
  Future<String?> endAbandoned() =>
      RideSession.endAbandoned(ref.read(repositoryProvider));
}

/// Copies the rider's data to their account and back. Null when there is
/// no server or nobody is signed in.
final syncServiceProvider = Provider<SyncService?>((ref) {
  final account = ref.watch(accountProvider);
  if (account == null) return null;
  ref.watch(accountEmailProvider);
  if (account.email == null) return null;
  return SyncService(ref.watch(databaseProvider), account.remote);
});

final accountEmailProvider = StreamProvider<String?>((ref) async* {
  final account = ref.watch(accountProvider);
  if (account == null) {
    yield null;
    return;
  }
  yield account.email;
  yield* account.changes;
});
