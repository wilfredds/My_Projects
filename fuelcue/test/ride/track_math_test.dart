import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/ride/track_math.dart';

void main() {
  group('GradeEstimator', () {
    test('says nothing until it has seen enough road', () {
      final g = GradeEstimator();
      g.add(deltaM: 0, altitudeM: 100);
      g.add(deltaM: 30, altitudeM: 101.5);
      expect(g.grade, isNull);
    });

    test('a steady 5% climb reads as about 5%', () {
      final g = GradeEstimator();
      g.add(deltaM: 0, altitudeM: 100);
      for (var i = 0; i < 60; i++) {
        g.add(deltaM: 6, altitudeM: 100 + (i + 1) * 0.3);
      }
      expect(g.grade, closeTo(0.05, 0.006));
    });

    test('a flat road with noisy altitude stays near flat', () {
      final g = GradeEstimator();
      final random = math.Random(7);
      g.add(deltaM: 0, altitudeM: 50);
      for (var i = 0; i < 200; i++) {
        g.add(deltaM: 6, altitudeM: 50 + (random.nextDouble() - 0.5) * 8);
      }
      expect(g.grade!.abs(), lessThan(0.02));
    });

    test('a descent is negative, and no slope exceeds the limit', () {
      final g = GradeEstimator();
      g.add(deltaM: 0, altitudeM: 500);
      for (var i = 0; i < 40; i++) {
        g.add(deltaM: 5, altitudeM: 500 - (i + 1) * 3.0);
      }
      expect(g.grade, -0.20);
    });

    test('bad readings are ignored', () {
      final g = GradeEstimator();
      g.add(deltaM: 0, altitudeM: 10);
      g.add(deltaM: -5, altitudeM: 900);
      g.add(deltaM: double.nan, altitudeM: 900);
      g.add(deltaM: 100, altitudeM: double.infinity);
      g.add(deltaM: 0, altitudeM: null);
      expect(g.altitudeM, 10);
      expect(g.grade, isNull);
    });
  });

  group('ClimbCounter', () {
    test('ripple under the threshold is not climbing', () {
      final c = ClimbCounter();
      for (var i = 0; i < 100; i++) {
        c.add(100 + (i.isEven ? 1.2 : -1.2));
      }
      expect(c.climbM, 0);
    });

    test('a real climb is counted once, and a descent is not', () {
      final c = ClimbCounter();
      for (var a = 100.0; a <= 300; a += 2) {
        c.add(a);
      }
      for (var a = 300.0; a >= 150; a -= 2) {
        c.add(a);
      }
      for (var a = 150.0; a <= 200; a += 2) {
        c.add(a);
      }
      expect(c.climbM, closeTo(250, 6));
    });

    test('missing altitude is skipped', () {
      final c = ClimbCounter()
        ..add(null)
        ..add(double.nan)
        ..add(10)
        ..add(null)
        ..add(20);
      expect(c.climbM, 10);
    });
  });
}
