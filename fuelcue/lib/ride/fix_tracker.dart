import 'dart:math' as math;

import 'ride_io.dart';
import 'track_math.dart';

/// One position as the phone reported it. A value the phone did not
/// measure is null, never 0: a fix with no speed is not a rider standing
/// still, and a fix with no altitude is not at sea level.
typedef GpsFix = ({
  double latitude,
  double longitude,
  double? accuracyM,
  double? speedMps,
  double? altitudeM,

  /// The fix's own time stamp. Only used to space one fix from the next:
  /// it comes from the satellite clock, which may disagree with the phone's.
  DateTime time,
});

/// Turns a stream of GPS fixes into the [Motion] the ride engine is fed.
///
/// Pure Dart with no plugin in sight, so every rule in here is unit tested;
/// `PhoneSensors` only converts the plugin's positions and keeps the clock.
/// All "how old is this fix" questions use [receivedAt]/[now] on one
/// monotonic clock, never the fix's own time stamp.
final class FixTracker {
  FixTracker({
    this.maxAccuracyM = 40,
    this.staleAfter = const Duration(seconds: 12),
    this.driftSpeedMps = 0.7,
    this.maxJumpMps = 30,
  });

  /// Fixes worse than this (or with no accuracy at all) are too vague to
  /// measure distance with.
  final double maxAccuracyM;

  /// A fix older than this no longer says how fast the rider is going.
  final Duration staleAfter;

  /// Below this the phone is standing still and GPS drift is not distance.
  final double driftSpeedMps;

  /// A jump no bicycle makes is a bad fix, not distance.
  final double maxJumpMps;

  final GradeEstimator _grade = GradeEstimator();
  final ClimbCounter _climb = ClimbCounter();

  GpsFix? _last;
  Duration? _lastReceived;
  double _pendingM = 0;
  double? _speedMps;

  /// Metres climbed so far, with GPS ripple ignored.
  double get climbM => _climb.climbM;

  /// Adds a fix that arrived at [receivedAt] on the monotonic clock.
  void add(GpsFix fix, {required Duration receivedAt}) {
    final accuracy = fix.accuracyM;
    if (accuracy == null || !accuracy.isFinite || accuracy > maxAccuracyM) {
      return;
    }
    if (!fix.latitude.isFinite || !fix.longitude.isFinite) return;

    // After a gap the engine has been running as a timer and has already
    // counted the distance at planned pace. This fix starts a new stretch.
    final lastReceived = _lastReceived;
    var previous = _last;
    if (lastReceived == null || receivedAt - lastReceived > staleAfter) {
      previous = null;
    }

    final reported = fix.speedMps;
    double? speed = reported != null && reported.isFinite && reported >= 0
        ? reported
        : null;
    double delta = 0;
    if (previous != null) {
      var seconds =
          fix.time.difference(previous.time).inMilliseconds /
          Duration.millisecondsPerSecond;
      if (seconds <= 0) {
        // Two fixes with the same stamp, or a clock that jumped: fall back
        // on when they arrived.
        seconds =
            (receivedAt - lastReceived!).inMilliseconds /
            Duration.millisecondsPerSecond;
      }
      delta = distanceBetween(
        previous.latitude,
        previous.longitude,
        fix.latitude,
        fix.longitude,
      );
      if (seconds <= 0 || delta / seconds > maxJumpMps) {
        delta = 0;
      } else {
        speed ??= delta / seconds;
      }
    }

    if (speed == null || speed < driftSpeedMps) delta = 0;
    final altitude = fix.altitudeM;
    final hasAltitude = altitude != null && altitude.isFinite;

    _speedMps = speed;
    _pendingM += delta;
    _grade.add(
      deltaM: delta,
      altitudeM: delta > 0 && hasAltitude ? altitude : null,
    );
    if (delta > 0 && hasAltitude) _climb.add(_grade.altitudeM);
    _last = fix;
    _lastReceived = receivedAt;
  }

  /// The movement since the previous call, as of [now] on the same clock
  /// as `receivedAt`.
  Motion take({required Duration now}) {
    final last = _last;
    final lastReceived = _lastReceived;
    if (last == null ||
        lastReceived == null ||
        now - lastReceived > staleAfter) {
      // No fix, or none for a while: the engine runs as a timer, and the
      // next fix must not be measured from this old one.
      _pendingM = 0;
      _last = null;
      _lastReceived = null;
      _speedMps = null;
      return Motion.none;
    }
    final distance = _pendingM;
    _pendingM = 0;
    return Motion(
      speedMps: _speedMps,
      distanceDeltaM: distance,
      grade: _grade.grade,
      latitude: last.latitude,
      longitude: last.longitude,
      altitudeM: _grade.altitudeM,
    );
  }

  /// Great-circle distance in metres (the same formula the location plugin
  /// uses).
  static double distanceBetween(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusM = 6378137.0;
    double rad(double degrees) => degrees * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLon = rad(lon2 - lon1);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.pow(math.sin(dLon / 2), 2) *
            math.cos(rad(lat1)) *
            math.cos(rad(lat2));
    return earthRadiusM * 2 * math.asin(math.sqrt(a));
  }
}
