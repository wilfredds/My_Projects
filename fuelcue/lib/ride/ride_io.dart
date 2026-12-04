import 'package:fuel_engine/fuel_engine.dart';

/// What the phone measured since it was last asked.
final class Motion {
  const Motion({
    this.speedMps,
    this.distanceDeltaM,
    this.grade,
    this.latitude,
    this.longitude,
    this.altitudeM,
  });

  /// No fix at all: the engine runs as a timer.
  static const none = Motion();

  final double? speedMps;
  final double? distanceDeltaM;
  final double? grade;
  final double? latitude;
  final double? longitude;
  final double? altitudeM;

  bool get hasFix => speedMps != null;
}

/// Whether the phone will give a ride its location, and if not, why not.
/// The pre-ride check explains each case; during a ride the screen names
/// it when GPS is not feeding the engine.
enum LocationAccess {
  /// Allowed, precise, and switched on.
  ready,

  /// Allowed, but only "approximate" (Android 12+): fixes a few kilometres
  /// wide, far too rough to measure a ride, so every one is dropped.
  approximate,

  /// Location is switched off for the whole phone.
  off,

  /// Not allowed yet, and the phone will still show its prompt.
  notAsked,

  /// Refused for good ("Don't ask again", or refused twice on Android 11+):
  /// only the app's page in the phone's Settings can change it.
  blocked,

  /// The phone cannot say (no location service at all).
  unavailable;

  /// Whether location is allowed at all, precise or not.
  bool get allowed => this == ready || this == approximate;
}

/// Where the ride's movement comes from. The real one wraps the phone's GPS;
/// tests use a scripted one. What keeps it running with the screen off is
/// [RideKeepAlive], not the sensors.
abstract interface class RideSensors {
  /// Starts listening, if location is allowed and switched on. Never asks
  /// for permission: the pre-ride check ([PhoneReadiness]) does that, with
  /// an explanation, before the ride. Returns false when there will be no
  /// fixes; the ride then runs as a timer.
  Future<bool> start();

  /// What the phone last said about location: why GPS is not feeding the
  /// ride when it is not (switched off mid-ride, approximate only, refused).
  LocationAccess get access;

  /// The movement since the previous call.
  Motion take();

  /// Metres climbed so far, with GPS ripple ignored.
  double get climbM;

  Future<void> stop();
}

/// What the pre-ride check asks of the phone: location, notifications and
/// battery. Each answer is a fresh look, so a rider coming back from the
/// phone's Settings sees what they changed. Never throws.
abstract interface class PhoneReadiness {
  /// Location as it stands, without asking.
  Future<LocationAccess> location();

  /// Shows the phone's location prompt where it still can (also the
  /// "precise" upgrade prompt on Android 12+), and returns the result.
  Future<LocationAccess> askLocation();

  /// Whether FuelCue may show notifications (the cue with its Done, Later
  /// and Skip buttons, and the "coaching your ride" notice).
  Future<bool> notificationsAllowed();

  /// Shows the phone's notification prompt (Android 13+) where it still
  /// can, and returns the result.
  Future<bool> askNotifications();

  /// Whether Android leaves FuelCue out of battery optimisation, so it is
  /// not stopped in the background. True where the phone has no such
  /// thing or cannot say: then there is nothing to ask for.
  Future<bool> batteryUnrestricted();

  /// The battery's charge in percent, or null when the phone cannot say.
  Future<int?> batteryLevel();

  /// FuelCue's page in the phone's Settings (permissions live there).
  Future<void> openAppSettings();

  /// The phone's own location switch.
  Future<void> openLocationSettings();

  /// FuelCue's notification settings.
  Future<void> openNotificationSettings();

  /// The phone's battery-optimisation list, where the rider can let FuelCue
  /// run unrestricted. Opens the list, never the one-tap "allow" prompt:
  /// that needs a restricted permission Play only grants to a few kinds of
  /// app.
  Future<void> openBatterySettings();
}

/// What keeps a ride running while the phone is in a pocket: on Android, a
/// foreground service of the app's own that shows the ongoing "coaching
/// your ride" notification and holds the processor awake, with or without
/// GPS, until [stop].
///
/// [BLUEPRINT] "Android foreground service ... the supported way to keep GPS
/// and timers alive for hours."
abstract interface class RideKeepAlive {
  /// Starts (or updates) the ride's foreground service. [location] says
  /// whether GPS is running for this ride, which decides what kind of
  /// service Android is told it is. Every text is already in the rider's
  /// language. Never throws: a ride without it still runs while the screen
  /// is on.
  Future<void> start({
    required String title,
    required String body,
    required String channelName,
    required String channelDescription,
    required bool location,
  });

  /// Ends the service, its notification and its hold on the processor.
  Future<void> stop();

  /// Time on a clock that keeps counting while the phone sleeps and that
  /// the rider cannot set, or null when the phone cannot say. Only
  /// differences between two readings mean anything.
  Future<Duration?> sinceBoot();
}

/// An answer given outside the app's own screen, for one named cue (or
/// catch-up card).
typedef CueAnswer = ({String cueId, CueResponse response});

/// One button on a notification: the answer it gives and its label in the
/// rider's language. The answer, not the button's position, is what comes
/// back in [CueAnswer].
typedef CueAction = ({CueResponse response, String label});

/// The answers the rider may give to [cue], the same ones the ride screen
/// offers: only eating and drinking cues can be put off or skipped, and a
/// cue that has already come back once cannot be put off again.
/// [BLUEPRINT] "Lock-screen notification actions do the same job."
List<CueResponse> answersFor(Cue cue) => [
  CueResponse.done,
  if (cue.kind.isIntake && !cue.returned) CueResponse.later,
  if (cue.kind.isIntake) CueResponse.skip,
];

/// The three channels a cue reaches the rider through.
/// (Blueprint: voice first, then vibration, then the screen.)
abstract interface class CueOutput {
  /// Gets voice and notifications ready. [channelName] and
  /// [channelDescription] are how the cue notifications are listed in the
  /// phone's settings, in the rider's language.
  Future<void> prepare({
    required String languageCode,
    required String channelName,
    required String channelDescription,
  });

  /// Delivers [cue]. [title] and [sentence] are already in the rider's
  /// language. [actions] are the notification's buttons.
  Future<void> present(
    Cue cue, {
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required List<CueAction> actions,
  });

  /// The cue has been answered or replaced: stop talking, clear the
  /// notification.
  Future<void> clear();

  /// Delivers the card shown at a stop, beside any cue that is showing.
  /// [id] comes back in [CueAnswer.cueId] when [done] is tapped.
  Future<void> presentCatchUp(
    CatchUpCard card, {
    required String id,
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required CueAction done,
  });

  /// The card has been done or the rider has moved off: clear it.
  Future<void> clearCatchUp();

  /// Taps on the notifications' buttons.
  Stream<CueAnswer> get responses;

  Future<void> dispose();
}

/// The vibration pattern for each kind of cue, in milliseconds
/// (wait, buzz, wait, buzz...). A rider learns these in one ride.
/// [BLUEPRINT] "two short for drink, three short for eat, one long for a
/// warning."
List<int> vibrationPattern(Cue cue) {
  const short = 180;
  const gap = 140;
  if (cue.priority == CuePriority.heat || cue.kind == CueKind.refill) {
    return const [0, 900];
  }
  if (cue.kind == CueKind.drinkAndEat) {
    // Drink, a longer pause, then eat.
    return const [0, short, gap, short, 450, short, gap, short, gap, short];
  }
  if (cue.kind == CueKind.eat || cue.kind == CueKind.missedMeals) {
    return const [0, short, gap, short, gap, short];
  }
  if (cue.kind == CueKind.drink) return const [0, short, gap, short];
  return const [0, 400];
}

/// The pattern for the card at a stop: the eat and drink patterns the rider
/// already knows, or one long buzz for a refill or a cool-down.
List<int> catchUpVibrationPattern(CatchUpCard card) {
  bool has(CatchUpKind kind) => card.items.any((i) => i.kind == kind);
  const short = 180;
  const gap = 140;
  if (has(CatchUpKind.drink) && has(CatchUpKind.eat)) {
    return const [0, short, gap, short, 450, short, gap, short, gap, short];
  }
  if (has(CatchUpKind.eat)) return const [0, short, gap, short, gap, short];
  if (has(CatchUpKind.drink)) return const [0, short, gap, short];
  if (has(CatchUpKind.refill) || has(CatchUpKind.coolDown)) {
    return const [0, 900];
  }
  return const [0, 400];
}

/// Sensors for a phone with no location: the engine becomes a timer.
final class NoSensors implements RideSensors {
  const NoSensors();

  @override
  Future<bool> start() async => false;

  @override
  LocationAccess get access => LocationAccess.unavailable;

  @override
  Motion take() => Motion.none;

  @override
  double get climbM => 0;

  @override
  Future<void> stop() async {}
}

/// An output that does nothing. Used in tests and as a fallback.
final class SilentOutput implements CueOutput {
  const SilentOutput();

  @override
  Future<void> prepare({
    required String languageCode,
    required String channelName,
    required String channelDescription,
  }) async {}

  @override
  Future<void> present(
    Cue cue, {
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required List<CueAction> actions,
  }) async {}

  @override
  Future<void> clear() async {}

  @override
  Future<void> presentCatchUp(
    CatchUpCard card, {
    required String id,
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required CueAction done,
  }) async {}

  @override
  Future<void> clearCatchUp() async {}

  @override
  Stream<CueAnswer> get responses => const Stream.empty();

  @override
  Future<void> dispose() async {}
}

/// Nothing keeps the ride alive: it runs while the app is on screen. Used
/// where there is no phone underneath.
final class NoKeepAlive implements RideKeepAlive {
  const NoKeepAlive();

  @override
  Future<void> start({
    required String title,
    required String body,
    required String channelName,
    required String channelDescription,
    required bool location,
  }) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<Duration?> sinceBoot() async => null;
}
