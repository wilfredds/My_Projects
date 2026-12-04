import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/data/seed.dart';
import 'package:fuelcue/ride/ride_io.dart';

/// A clock the test moves by hand.
final class TestClock {
  TestClock([DateTime? start]) : now = start ?? DateTime.utc(2026, 5, 10, 22);
  DateTime now;
  DateTime call() => now;
  void advance(Duration by) => now = now.add(by);
}

/// The bundled food list, read from disk. Tests do not go through Flutter's
/// asset bundle: its cache hands a second test a future that never
/// completes under the test clock.
String builtInFoodsJson() =>
    File('assets/baon/builtin_foods.json').readAsStringSync();

/// A real database in memory, with the built-in foods loaded.
Future<(AppDatabase, Repository)> openTestRepository({
  TestClock? clock,
  bool seed = true,
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  if (seed) {
    await seedBuiltInFoods(db, builtInFoodsJson());
  }
  return (db, Repository(db, now: clock?.call ?? utcNow));
}

/// A setup planned by the real planner: a 3-hour steady ride on a warm day
/// with two bottles and enough bananas packed.
RideSetup testSetup({
  Duration duration = const Duration(hours: 3),
  List<PackedFood> packed = const [],
  CueConfirmation confirmation = CueConfirmation.assumeDone,
  int bottles = 2,
}) => RidePlanner.plan(
  PlanInput(
    riderMassKg: 68,
    distanceKm: 60,
    climbM: 300,
    plannedDuration: duration,
    intensity: Intensity.moderate,
    bottles: bottles,
    bottleMl: 750,
    packed: packed,
    heat: const [HeatPoint(Duration.zero, 31)],
    confirmation: confirmation,
  ),
).setup;

final class FakeSensors implements RideSensors {
  FakeSensors({this.available = true});

  bool available;

  /// What the phone says about location, for the ride screen.
  @override
  LocationAccess access = LocationAccess.ready;
  bool started = false;
  bool stopped = false;
  Motion next = Motion.none;
  double climbed = 0;

  @override
  Future<bool> start() async {
    started = true;
    return available;
  }

  @override
  Motion take() => next;

  @override
  double get climbM => climbed;

  @override
  Future<void> stop() async => stopped = true;
}

final class Presented {
  Presented(
    this.cue,
    this.title,
    this.sentence,
    this.voice,
    this.vibration,
    this.actions,
  );
  final Cue cue;
  final String title;
  final String sentence;
  final bool voice;
  final bool vibration;
  final List<CueAction> actions;

  /// The notification's buttons, by the answer each one gives.
  List<CueResponse> get answers => [for (final a in actions) a.response];
}

final class PresentedCatchUp {
  PresentedCatchUp(
    this.card,
    this.id,
    this.title,
    this.sentence,
    this.voice,
    this.vibration,
    this.done,
  );
  final CatchUpCard card;
  final String id;
  final String title;
  final String sentence;
  final bool voice;
  final bool vibration;
  final CueAction done;
}

final class FakeOutput implements CueOutput {
  FakeOutput({this.broken = false});

  /// Every call throws, like a phone with no speech engine.
  final bool broken;

  final List<Presented> presented = [];
  final List<PresentedCatchUp> catchUps = [];
  int catchUpsCleared = 0;
  final StreamController<CueAnswer> answers = StreamController.broadcast();
  int cleared = 0;
  String? language;
  String? channelName;
  String? channelDescription;

  @override
  Future<void> prepare({
    required String languageCode,
    required String channelName,
    required String channelDescription,
  }) async {
    language = languageCode;
    this.channelName = channelName;
    this.channelDescription = channelDescription;
  }

  @override
  Future<void> present(
    Cue cue, {
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required List<CueAction> actions,
  }) async {
    if (broken) throw StateError('no speech engine');
    presented.add(Presented(cue, title, sentence, voice, vibration, actions));
  }

  @override
  Future<void> presentCatchUp(
    CatchUpCard card, {
    required String id,
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required CueAction done,
  }) async {
    if (broken) throw StateError('no speech engine');
    catchUps.add(
      PresentedCatchUp(card, id, title, sentence, voice, vibration, done),
    );
  }

  @override
  Future<void> clearCatchUp() async {
    if (broken) throw StateError('no speech engine');
    catchUpsCleared++;
  }

  @override
  Future<void> clear() async {
    if (broken) throw StateError('no speech engine');
    cleared++;
  }

  @override
  Stream<CueAnswer> get responses => answers.stream;

  @override
  Future<void> dispose() => answers.close();
}

/// One call to [RideKeepAlive.start].
typedef KeepAliveStart = ({
  String title,
  String body,
  String channelName,
  String channelDescription,
  bool location,
});

/// Records what the ride asked of the foreground service, and plays the
/// phone's sleep-proof clock.
final class FakeKeepAlive implements RideKeepAlive {
  final List<KeepAliveStart> starts = [];
  int stops = 0;

  /// What [sinceBoot] answers. Null: the phone has no such clock.
  Duration? bootClock;

  /// Whether the service is running now, as the last call left it.
  bool running = false;

  @override
  Future<void> start({
    required String title,
    required String body,
    required String channelName,
    required String channelDescription,
    required bool location,
  }) async {
    starts.add((
      title: title,
      body: body,
      channelName: channelName,
      channelDescription: channelDescription,
      location: location,
    ));
    running = true;
  }

  /// When set, [stop] waits for it after counting the call: a phone's
  /// service takes a moment to stop, and frames keep coming meanwhile.
  Completer<void>? holdStop;

  @override
  Future<void> stop() async {
    stops++;
    running = false;
    await holdStop?.future;
  }

  @override
  Future<Duration?> sinceBoot() async => bootClock;
}

/// The phone as the pre-ride check sees it. Everything is ready unless a
/// test says otherwise; each "ask" answers with what the test scripted and
/// each "open" is counted.
///
/// It behaves like Android (geolocator_android's PermissionManager): only
/// asking can say location was refused for good. Looking says "not asked"
/// whether or not the phone would still show its prompt, so [locationNow]
/// may never be [LocationAccess.blocked]. Script a refusal for good with
/// [locationAfterAsking] instead.
final class FakeReadiness implements PhoneReadiness {
  LocationAccess locationNow = LocationAccess.ready;

  /// What the location prompt leaves behind. Null: the rider refused it,
  /// and nothing changes. [LocationAccess.blocked]: refused for good; the
  /// answer says so, every time it is asked, while [location] still says
  /// [LocationAccess.notAsked].
  LocationAccess? locationAfterAsking;
  bool notifications = true;
  bool? notificationsAfterAsking;
  bool battery = true;
  int? level;

  int locationAsks = 0;
  int notificationAsks = 0;
  final List<String> opened = [];

  @override
  Future<LocationAccess> location() async {
    if (locationNow == LocationAccess.blocked) {
      throw StateError(
        'Android never reports "refused for good" without asking: '
        'script it with locationAfterAsking.',
      );
    }
    return locationNow;
  }

  @override
  Future<LocationAccess> askLocation() async {
    locationAsks++;
    final after = locationAfterAsking;
    if (after == LocationAccess.blocked) {
      locationNow = LocationAccess.notAsked;
      return LocationAccess.blocked;
    }
    if (after != null) locationNow = after;
    return locationNow;
  }

  @override
  Future<bool> notificationsAllowed() async => notifications;

  @override
  Future<bool> askNotifications() async {
    notificationAsks++;
    final after = notificationsAfterAsking;
    if (after != null) notifications = after;
    return notifications;
  }

  @override
  Future<bool> batteryUnrestricted() async => battery;

  @override
  Future<int?> batteryLevel() async => level;

  @override
  Future<void> openAppSettings() async => opened.add('app');

  @override
  Future<void> openLocationSettings() async => opened.add('location');

  @override
  Future<void> openNotificationSettings() async => opened.add('notifications');

  @override
  Future<void> openBatterySettings() async => opened.add('battery');
}
