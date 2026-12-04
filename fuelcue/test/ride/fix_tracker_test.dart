import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/ride/fix_tracker.dart';
import 'package:fuelcue/ride/platform_io.dart';
import 'package:geolocator/geolocator.dart';

/// Metres per degree of latitude, near enough for these tests.
const _mPerDegree = 6378137.0 * 3.141592653589793 / 180;

final _t0 = DateTime.utc(2026, 5, 10, 22);

/// A fix [metres] north of a fixed point, stamped [at] after [_t0].
GpsFix fix(
  double metres,
  Duration at, {
  double? accuracyM = 5,
  double? speedMps = 7,
  double? altitudeM = 600,
  Duration clockError = Duration.zero,
}) => (
  latitude: 14.1 + metres / _mPerDegree,
  longitude: 121.0,
  accuracyM: accuracyM,
  speedMps: speedMps,
  altitudeM: altitudeM,
  time: _t0.add(at).add(clockError),
);

void main() {
  group('FixTracker', () {
    test('a steady ride is measured once, fix to fix', () {
      final t = FixTracker();
      var total = 0.0;
      for (var s = 0; s <= 60; s++) {
        final at = Duration(seconds: s);
        t.add(fix(7.0 * s, at), receivedAt: at);
        total += t.take(now: at).distanceDeltaM ?? 0;
      }
      expect(total, closeTo(420, 1));
    });

    test('distance ridden during a GPS gap is not counted twice', () {
      // Fix A, then 70 s with no usable fix (the engine runs as a timer and
      // counts the gap at planned pace), then fix B 490 m on.
      final t = FixTracker();
      t.add(fix(0, Duration.zero), receivedAt: Duration.zero);
      expect(t.take(now: Duration.zero).hasFix, isTrue);
      var gapMetres = 0.0;
      for (var s = 1; s < 70; s++) {
        final motion = t.take(now: Duration(seconds: s));
        gapMetres += motion.distanceDeltaM ?? 0;
        if (s > 12) expect(motion.hasFix, isFalse, reason: 'stale at $s s');
      }
      expect(gapMetres, 0);

      const at = Duration(seconds: 70);
      t.add(fix(490, at), receivedAt: at);
      final after = t.take(now: at);
      expect(after.hasFix, isTrue);
      expect(after.distanceDeltaM, 0, reason: 'the timer already counted it');

      // Riding on from B is measured as normal.
      const next = Duration(seconds: 71);
      t.add(fix(497, next), receivedAt: next);
      expect(t.take(now: next).distanceDeltaM, closeTo(7, 0.1));
    });

    test('a run of vague fixes is a gap too', () {
      final t = FixTracker();
      t.add(fix(0, Duration.zero), receivedAt: Duration.zero);
      for (var s = 1; s < 40; s++) {
        final at = Duration(seconds: s);
        t.add(fix(7.0 * s, at, accuracyM: 65), receivedAt: at);
      }
      const at = Duration(seconds: 40);
      // take() was never called during the gap: the tracker still knows.
      t.add(fix(280, at), receivedAt: at);
      expect(t.take(now: at).distanceDeltaM, 0);
    });

    test(
      'a fix with no speed is measured from its movement, not "stopped"',
      () {
        final t = FixTracker();
        t.add(fix(0, Duration.zero), receivedAt: Duration.zero);
        t.take(now: Duration.zero);
        const at = Duration(seconds: 4);
        t.add(fix(28, at, speedMps: null), receivedAt: at);
        final motion = t.take(now: at);
        expect(motion.speedMps, closeTo(7, 0.05));
        expect(motion.distanceDeltaM, closeTo(28, 0.1));
      },
    );

    test('a first fix with no speed does not say the rider has stopped', () {
      final t = FixTracker();
      t.add(fix(0, Duration.zero, speedMps: null), receivedAt: Duration.zero);
      final motion = t.take(now: Duration.zero);
      expect(motion.speedMps, isNull);
      expect(motion.hasFix, isFalse);
    });

    test('a fix with no altitude leaves the slope and the climb alone', () {
      final t = FixTracker();
      for (var s = 0; s <= 40; s++) {
        final at = Duration(seconds: s);
        t.add(fix(7.0 * s, at), receivedAt: at);
        t.take(now: at);
      }
      final before = t.take(now: const Duration(seconds: 40));
      expect(before.grade, closeTo(0, 0.001));

      const at = Duration(seconds: 41);
      t.add(fix(287, at, altitudeM: null), receivedAt: at);
      final after = t.take(now: at);
      expect(after.grade, closeTo(0, 0.001), reason: 'no 20% descent');
      expect(after.altitudeM, closeTo(600, 0.001));
      expect(after.distanceDeltaM, closeTo(7, 0.1));

      for (var s = 42; s <= 60; s++) {
        final at = Duration(seconds: s);
        t.add(fix(7.0 * s, at), receivedAt: at);
      }
      expect(t.climbM, 0, reason: 'no rebound counted as climbing');
    });

    test('a fix with no accuracy is not trusted', () {
      final t = FixTracker();
      t.add(fix(0, Duration.zero), receivedAt: Duration.zero);
      t.take(now: Duration.zero);
      const at = Duration(seconds: 1);
      t.add(fix(7, at, accuracyM: null), receivedAt: at);
      expect(t.take(now: at).distanceDeltaM, 0);
    });

    test('fixes stamped by a clock 20 s away from the phone still count', () {
      for (final error in [
        const Duration(seconds: 20),
        const Duration(seconds: -20),
      ]) {
        final t = FixTracker();
        var total = 0.0;
        for (var s = 0; s <= 5; s++) {
          final at = Duration(seconds: s);
          t.add(fix(7.0 * s, at, clockError: error), receivedAt: at);
          final motion = t.take(now: at);
          expect(motion.hasFix, isTrue, reason: 'clock off by $error');
          total += motion.distanceDeltaM!;
        }
        expect(total, closeTo(35, 0.5));
      }
    });
  });

  group('at the ride\'s GPS rate (PhoneSensors.gpsInterval)', () {
    /// Rides [seconds] at 7 m/s up a steady [grade], with a fix every
    /// [every] and the engine asking once a second, as the ride does.
    /// Returns the distance, the last slope, the climb, and whether every
    /// one-second tick had a fix.
    ({double metres, double? grade, double climb, bool alwaysFix}) climb(
      Duration every, {
      int seconds = 600,
      double grade = 0.05,
      double speed = 7,
    }) {
      final t = FixTracker();
      var metres = 0.0;
      double? lastGrade;
      var alwaysFix = true;
      for (var s = 0; s <= seconds; s++) {
        final at = Duration(seconds: s);
        if (s % every.inSeconds == 0) {
          final along = speed * s;
          t.add(
            fix(along, at, speedMps: speed, altitudeM: 600 + grade * along),
            receivedAt: at,
          );
        }
        final motion = t.take(now: at);
        if (!motion.hasFix) alwaysFix = false;
        metres += motion.distanceDeltaM ?? 0;
        lastGrade = motion.grade ?? lastGrade;
      }
      return (
        metres: metres,
        grade: lastGrade,
        climb: t.climbM,
        alwaysFix: alwaysFix,
      );
    }

    test('distance, slope and climbing match a fix every second', () {
      final everySecond = climb(const Duration(seconds: 1));
      final sampled = climb(PhoneSensors.gpsInterval);
      // Ten minutes at 7 m/s up 5%: 4200 m, 210 m of climbing.
      expect(everySecond.metres, closeTo(4200, 5));
      expect(sampled.metres, closeTo(everySecond.metres, 4200 * 0.01));
      expect(sampled.grade, closeTo(0.05, 0.005));
      expect(sampled.grade, closeTo(everySecond.grade!, 0.005));
      expect(sampled.climb, closeTo(everySecond.climb, 210 * 0.05));
      expect(sampled.alwaysFix, isTrue, reason: 'GPS never reads as lost');
    });

    test('a rider stopped at a light still has a fix, so auto-pause works', () {
      final stopped = climb(PhoneSensors.gpsInterval, seconds: 60, speed: 0);
      expect(stopped.alwaysFix, isTrue);
      expect(stopped.metres, 0);
    });

    test('the interval leaves room for a lost fix before GPS reads as lost', () {
      final tracker = FixTracker();
      expect(
        PhoneSensors.gpsInterval * 3,
        lessThan(tracker.staleAfter),
        reason: 'two fixes in a row can go missing',
      );
    });
  });

  group('PhoneSensors.fixOf', () {
    test('values the phone did not measure become null, not 0', () {
      final position = Position.fromMap({
        'latitude': 14.1,
        'longitude': 121.0,
        'timestamp': _t0.millisecondsSinceEpoch,
      });
      final fix = PhoneSensors.fixOf(position);
      expect(fix.speedMps, isNull);
      expect(fix.altitudeM, isNull);
      expect(fix.accuracyM, isNull);
      expect(fix.time, _t0);
    });

    test('values the phone did measure come through', () {
      final position = Position.fromMap({
        'latitude': 14.1,
        'longitude': 121.0,
        'timestamp': _t0.millisecondsSinceEpoch,
        'speed': 0.0,
        'altitude': 0.0,
        'accuracy': 4.0,
      });
      final fix = PhoneSensors.fixOf(position);
      expect(fix.speedMps, 0);
      expect(fix.altitudeM, 0);
      expect(fix.accuracyM, 4);
    });
  });
}
