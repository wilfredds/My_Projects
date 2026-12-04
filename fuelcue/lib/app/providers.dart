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

/// The foreground service that keeps a ride running in a pocket, GPS or
/// not. Tests override this with a fake.
final rideKeepAliveProvider = Provider<RideKeepAlive>(
  (ref) => PhoneKeepAlive(),
);

/// What the pre-ride check asks of the phone: location, notifications,
/// battery. Tests override this with a fake.
final phoneReadinessProvider = Provider<PhoneReadiness>((ref) => PhoneChecks());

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

/// One finished ride, as the review shows it. Read afresh each time a
/// review opens (auto-dispose), so the answers the rider gave last time are
/// there; the review also refreshes it after each answer.
final rideDetailProvider = FutureProvider.autoDispose
    .family<RideDetail?, String>(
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

/// The ride this run of the app is driving, if any. On Android the app's
/// Flutter engine outlives its window (MainActivity.kt keeps it cached), so
/// "this run" lasts until Android ends the process, not until the window
/// closes.
final rideSessionProvider =
    NotifierProvider<RideSessionController, RideSession?>(
      RideSessionController.new,
    );

final class RideSessionController extends Notifier<RideSession?> {
  /// Kept beside [state] because a provider may not read its own state
  /// while it is being disposed.
  RideSession? _current;

  /// Starting, resuming and ending take a while (database, voice set-up,
  /// GPS). They run one at a time, in the order they were asked for, so a
  /// double tap can never open two live sessions for one ride, and an End
  /// tapped while a Resume is still getting ready ends what it opened.
  Future<void> _queue = Future.value();

  @override
  RideSession? build() {
    ref.onDispose(() => _current?.detach());
    return null;
  }

  void _set(RideSession? session) {
    _current = session;
    state = session;
  }

  RideSession? get _live {
    final current = _current;
    return current != null && !current.isClosed ? current : null;
  }

  Future<T> _oneAtATime<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Starts a new ride, or returns the one already running: there is only
  /// ever one.
  Future<RideSession> start({
    required RideSetup setup,
    required String name,
    String? planId,
  }) => _oneAtATime(() async {
    final live = _live;
    if (live != null) return live;
    final repo = ref.read(repositoryProvider);
    final session = await RideSession.start(
      repo: repo,
      sensors: ref.read(sensorsFactoryProvider)(),
      output: ref.read(cueOutputProvider),
      keepAlive: ref.read(rideKeepAliveProvider),
      options: await RideOptions.load(repo),
      setup: setup,
      name: name,
      planId: planId,
      autoTick: ref.read(rideAutoTickProvider),
    );
    _set(session);
    return session;
  });

  /// Picks up the ride left open by a previous run, or returns the one
  /// already running.
  Future<RideSession?> resume() => _oneAtATime(() async {
    final live = _live;
    if (live != null) return live;
    final repo = ref.read(repositoryProvider);
    final session = await RideSession.resume(
      repo: repo,
      sensors: ref.read(sensorsFactoryProvider)(),
      output: ref.read(cueOutputProvider),
      keepAlive: ref.read(rideKeepAliveProvider),
      options: await RideOptions.load(repo),
      autoTick: ref.read(rideAutoTickProvider),
    );
    _set(session);
    return session;
  });

  /// Ends the running ride. Returns its id, or null when there was none or
  /// it could not be stored (it then stays open, and Resume or End on the
  /// Home screen closes it).
  Future<String?> finish({bool discard = false}) =>
      _oneAtATime(() => _finish(discard: discard));

  Future<String?> _finish({bool discard = false}) async {
    final session = _live;
    if (session == null) return null;
    try {
      return await session.finish(discard: discard);
    } on Object {
      return null;
    } finally {
      _set(null);
    }
  }

  /// Ends the open ride: the one running, if a Resume got there first, or
  /// one from a previous run, without starting the sensors. With [discard],
  /// it is thrown away instead of kept for its review; a ride from a
  /// previous run then returns null.
  Future<String?> endAbandoned({bool discard = false}) => _oneAtATime(() async {
    if (_live != null) return _finish(discard: discard);
    final repo = ref.read(repositoryProvider);
    if (!discard) return RideSession.endAbandoned(repo);
    final ride = await repo.activeRide();
    if (ride != null) await repo.discardRide(ride.id);
    return null;
  });
}

/// Copies the rider's data to their account and back. Null when there is
/// no server or nobody is signed in.
///
/// A new one is made whenever the account changes, and the old one is closed
/// then: a sync that started for one account stops instead of carrying on
/// under the next.
final syncServiceProvider = Provider<SyncService?>((ref) {
  final account = ref.watch(accountProvider);
  if (account == null) return null;
  // Rebuilt only when who is signed in changes, not on every auth event (a
  // refreshed token, the first event of the stream): rebuilding closes the
  // sync that is running.
  final email = ref.watch(accountEmailProvider.select((_) => account.email));
  if (email == null) return null;
  final service = SyncService(ref.watch(databaseProvider), account.remote);
  ref.onDispose(service.close);
  return service;
});

/// Whether the data on this phone belongs to another account than the one
/// signed in, so that nothing syncs until the rider has chosen what to do
/// with it (Settings asks).
final otherAccountDataProvider = Provider<bool>((ref) {
  final service = ref.watch(syncServiceProvider);
  if (service == null) return false;
  final owner = ref.watch(settingsProvider).value?[SyncService.ownerKey];
  return owner != null && owner != service.remote.userId;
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
