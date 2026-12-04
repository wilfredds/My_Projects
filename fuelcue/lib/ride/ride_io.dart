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

/// Where the ride's movement comes from. The real one wraps the phone's GPS
/// behind a foreground service; tests use a scripted one.
abstract interface class RideSensors {
  /// Asks for permission and starts listening. Returns false when location
  /// is unavailable or refused; the ride then runs as a timer.
  Future<bool> start({
    required String notificationTitle,
    required String notificationBody,
  });

  /// The movement since the previous call.
  Motion take();

  /// Metres climbed so far, with GPS ripple ignored.
  double get climbM;

  Future<void> stop();
}

/// An answer given outside the app's own screen, for one named cue.
typedef CueAnswer = ({String cueId, CueResponse response});

/// The three channels a cue reaches the rider through.
/// (Blueprint: voice first, then vibration, then the screen.)
abstract interface class CueOutput {
  Future<void> prepare({required String languageCode});

  /// Delivers [cue]. [title] and [sentence] are already in the rider's
  /// language.
  Future<void> present(
    Cue cue, {
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required List<String> actionLabels,
  });

  /// The cue has been answered or replaced: stop talking, clear the
  /// notification.
  Future<void> clear();

  /// Taps on the notification's Done, Later and Skip buttons.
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

/// Sensors for a phone with no location: the engine becomes a timer.
final class NoSensors implements RideSensors {
  const NoSensors();

  @override
  Future<bool> start({
    required String notificationTitle,
    required String notificationBody,
  }) async => false;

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
  Future<void> prepare({required String languageCode}) async {}

  @override
  Future<void> present(
    Cue cue, {
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required List<String> actionLabels,
  }) async {}

  @override
  Future<void> clear() async {}

  @override
  Stream<CueAnswer> get responses => const Stream.empty();

  @override
  Future<void> dispose() async {}
}
