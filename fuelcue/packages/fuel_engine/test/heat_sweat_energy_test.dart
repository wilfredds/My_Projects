import 'package:fuel_engine/fuel_engine.dart';
import 'package:test/test.dart';

double f2c(double f) => (f - 32) * 5 / 9;
double c2f(double c) => c * 9 / 5 + 32;

void main() {
  group('heat index', () {
    test('matches the NWS heat index chart', () {
      // Values read off the United States National Weather Service heat
      // index chart (air temperature F, relative humidity %, heat index F).
      const chart = [
        (80.0, 40.0, 80.0),
        (86.0, 60.0, 91.0),
        (90.0, 70.0, 105.0),
        (96.0, 50.0, 108.0),
        (100.0, 40.0, 109.0),
        (88.0, 85.0, 110.0),
        (94.0, 75.0, 124.0),
      ];
      for (final (tempF, humidity, expectedF) in chart) {
        final hi = Heat.indexC(
          temperatureC: f2c(tempF),
          relativeHumidityPct: humidity,
        );
        expect(
          c2f(hi),
          closeTo(expectedF, 1.0),
          reason: '$tempF F at $humidity%',
        );
      }
    });

    test('mild air is its own heat index, near enough', () {
      final hi = Heat.indexC(temperatureC: 22, relativeHumidityPct: 50);
      expect(hi, closeTo(22, 1.0));
    });

    test('a typical Manila noon is in Extreme caution', () {
      final hi = Heat.indexC(temperatureC: 33, relativeHumidityPct: 60);
      expect(hi, closeTo(39.5, 1.0));
      expect(Heat.band(hi), HeatBand.extremeCaution);
    });

    test('PAGASA bands, in whole degrees', () {
      expect(Heat.band(26.4), HeatBand.none);
      expect(Heat.band(26.5), HeatBand.caution, reason: 'reported as 27');
      expect(Heat.band(32.4), HeatBand.caution);
      expect(Heat.band(32.5), HeatBand.extremeCaution, reason: 'reported 33');
      expect(Heat.band(41), HeatBand.extremeCaution);
      expect(Heat.band(42), HeatBand.danger);
      expect(Heat.band(51), HeatBand.danger);
      expect(Heat.band(52), HeatBand.extremeDanger);
      expect(HeatBand.danger > HeatBand.caution, isTrue);
    });

    test('band names survive storage', () {
      for (final band in HeatBand.values) {
        expect(HeatBand.fromWire(band.wire), band);
      }
      expect(HeatBand.fromWire('nonsense'), isNull);
      expect(HeatBand.fromWire(null), isNull);
    });

    test('the timeline holds its last value', () {
      const timeline = [
        HeatPoint(Duration(hours: -1), 30),
        HeatPoint(Duration.zero, 34),
        HeatPoint(Duration(hours: 1), 38),
        HeatPoint(Duration(hours: 2), 43),
      ];
      expect(Heat.indexAt(timeline, const Duration(minutes: 59)), 34);
      expect(Heat.indexAt(timeline, const Duration(hours: 1)), 38);
      expect(Heat.indexAt(timeline, const Duration(hours: 5)), 43);
      expect(Heat.indexAt(timeline, const Duration(hours: -3)), 30);
      expect(Heat.indexAt(const [], Duration.zero), isNull);
      expect(
        Heat.peakBetween(timeline, Duration.zero, const Duration(minutes: 90)),
        38,
      );
      expect(
        Heat.peakBetween(
          timeline,
          const Duration(minutes: 30),
          const Duration(minutes: 45),
        ),
        34,
        reason: 'the reading already in force counts',
      );
    });
  });

  group('sweat test', () {
    test('the weigh-in formula', () {
      // Lost 0.8 kg, drank 500 mL, over one hour: 1.3 L/h.
      const test = SweatTest(
        weightBeforeKg: 70.0,
        weightAfterKg: 69.2,
        fluidDrunkMl: 500,
        duration: Duration(hours: 1),
      );
      expect(test.rateLPerH, closeTo(1.3, 1e-9));
      expect(test.isUsable, isTrue);

      // Urine comes back off, and the time scales it.
      const longer = SweatTest(
        weightBeforeKg: 70.0,
        weightAfterKg: 69.0,
        fluidDrunkMl: 750,
        urineMl: 250,
        duration: Duration(minutes: 90),
      );
      expect(longer.rateLPerH, closeTo(1.0, 1e-9));
    });

    test('a weighing mistake is not planned from', () {
      const absurd = SweatTest(
        weightBeforeKg: 70,
        weightAfterKg: 64,
        fluidDrunkMl: 0,
        duration: Duration(hours: 1),
      );
      expect(absurd.rateLPerH, closeTo(6.0, 1e-9));
      expect(absurd.isUsable, isFalse);

      const gained = SweatTest(
        weightBeforeKg: 70,
        weightAfterKg: 71,
        fluidDrunkMl: 200,
        duration: Duration(hours: 1),
      );
      expect(gained.isUsable, isFalse);

      const tooShort = SweatTest(
        weightBeforeKg: 70,
        weightAfterKg: 69.8,
        fluidDrunkMl: 0,
        duration: Duration(minutes: 10),
      );
      expect(tooShort.isUsable, isFalse);

      const zero = SweatTest(
        weightBeforeKg: 70,
        weightAfterKg: 69,
        fluidDrunkMl: 0,
        duration: Duration.zero,
      );
      expect(zero.rateLPerH, 0);

      final estimate = const SweatProfile([
        absurd,
        gained,
        tooShort,
      ]).predict(HeatBand.caution);
      expect(estimate.measured, isFalse);
      expect(estimate.litresPerHour, 0.75);
    });

    SweatTest at(double heatIndexC, double rate) => SweatTest(
      weightBeforeKg: 70,
      weightAfterKg: 70 - rate,
      fluidDrunkMl: 0,
      duration: const Duration(hours: 1),
      heatIndexC: heatIndexC,
    );

    test('prediction prefers tests from the same heat band', () {
      final profile = SweatProfile([at(30, 0.9), at(36, 1.4), at(30, 1.1)]);
      final caution = profile.predict(HeatBand.caution);
      expect(caution.litresPerHour, closeTo(1.0, 1e-9));
      expect(caution.testsUsed, 2);
      expect(
        profile.predict(HeatBand.extremeCaution).litresPerHour,
        closeTo(1.4, 1e-9),
      );
    });

    test('a prediction names the tests it used, newest first', () {
      // The brief cites the test behind the number, so it must be the one
      // the number came from, not merely the newest.
      final profile = SweatProfile([at(30, 0.9), at(36, 1.4), at(30, 1.1)]);
      expect(profile.predict(HeatBand.caution).used, [
        at(30, 1.1),
        at(30, 0.9),
      ]);
      expect(profile.predict(HeatBand.extremeCaution).used, [at(36, 1.4)]);
      expect(profile.predict(HeatBand.danger).used, [at(36, 1.4)]);
      expect(
        const SweatProfile.untested().predict(HeatBand.none).used,
        isEmpty,
      );
    });

    test('two tests with the same numbers are equal', () {
      expect(at(30, 1.0), at(30, 1.0));
      expect(at(30, 1.0).hashCode, at(30, 1.0).hashCode);
      expect(at(30, 1.0), isNot(at(31, 1.0)));
      expect(at(30, 1.0), isNot(at(30, 1.1)));
    });

    test('a test from another band is shifted, a step per band', () {
      final profile = SweatProfile([at(30, 1.0)]);
      expect(
        profile.predict(HeatBand.danger).litresPerHour,
        closeTo(1.4, 1e-9),
      );
      expect(profile.predict(HeatBand.none).litresPerHour, closeTo(0.8, 1e-9));
    });

    test('only the two most recent tests count', () {
      final profile = SweatProfile([at(30, 3.0), at(30, 1.0), at(30, 1.2)]);
      expect(
        profile.predict(HeatBand.caution).litresPerHour,
        closeTo(1.1, 1e-9),
      );
    });

    test('survives storage', () {
      final test = at(34.5, 1.25);
      final copy = SweatTest.fromJson(test.toJson());
      expect(copy.rateLPerH, test.rateLPerH);
      expect(copy.heatIndexC, 34.5);
    });
  });

  group('energy without a power meter', () {
    test('flat road at 25 km/h is a plausible recreational effort', () {
      final watts = Energy.powerW(
        speedMps: 25 / 3.6,
        grade: 0,
        systemMassKg: 82,
      );
      // Rolling 4.8 N plus drag 11.2 N, times 6.94 m/s, over 0.96.
      expect(watts, closeTo(115.7, 1.0));
    });

    test('a 6% climb at 10 km/h is mostly gravity', () {
      final watts = Energy.powerW(
        speedMps: 10 / 3.6,
        grade: 0.06,
        systemMassKg: 82,
      );
      expect(watts, closeTo(158.4, 1.5));
    });

    test('coasting downhill costs nothing, and never goes negative', () {
      expect(Energy.powerW(speedMps: 12, grade: -0.08, systemMassKg: 82), 0);
      expect(Energy.powerW(speedMps: 0, grade: 0.05, systemMassKg: 82), 0);
      expect(
        Energy.powerW(speedMps: double.nan, grade: 0, systemMassKg: 82),
        0,
      );
    });

    test('the range is a quarter either way, in round numbers', () {
      final range = EnergyRange.fromWork(600);
      expect(range.lowKcal, 450);
      expect(range.highKcal, 750);
      expect(EnergyRange.fromWork(-10).highKcal, 0);
    });

    test('a planned ride adds the climbing to the flat effort', () {
      final flat = Energy.plannedWorkKJ(
        distanceKm: 60,
        climbM: 0,
        duration: const Duration(hours: 3),
        systemMassKg: 82,
      );
      final hilly = Energy.plannedWorkKJ(
        distanceKm: 60,
        climbM: 500,
        duration: const Duration(hours: 3),
        systemMassKg: 82,
      );
      // Lifting 82 kg up 500 m through a 96% drivetrain: 419 kJ.
      expect(hilly - flat, closeTo(418.8, 1.0));
      expect(flat, closeTo(750, 30));
    });

    test('the tank scales with the rider, within limits', () {
      expect(Energy.tankCapacityG(70), 245);
      expect(Energy.tankCapacityG(35), 150);
      expect(Energy.tankCapacityG(150), 400);
    });
  });

  group('route profile', () {
    test('finds a climb and trims the false flat before it', () {
      final route = RouteProfile(const [
        RoutePoint(0, 10),
        RoutePoint(10, 20), // 0.1%: an approach, not a climb.
        RoutePoint(20, 30),
        RoutePoint(25, 330), // 6% for 5 km.
        RoutePoint(40, 320),
      ]);
      expect(route.climbs, hasLength(1));
      final climb = route.climbs.single;
      expect(climb.startKm, 20);
      expect(climb.endKm, 25);
      expect(climb.gainM, 300);
      expect(climb.avgGrade, closeTo(0.06, 1e-9));
    });

    test('a dip does not split a climb, a descent does', () {
      final withDip = RouteProfile(const [
        RoutePoint(0, 0),
        RoutePoint(2, 120),
        RoutePoint(2.5, 114),
        RoutePoint(5, 280),
      ]);
      expect(withDip.climbs, hasLength(1));

      final twoClimbs = RouteProfile(const [
        RoutePoint(0, 0),
        RoutePoint(2, 120),
        RoutePoint(4, 20),
        RoutePoint(6, 160),
      ]);
      expect(twoClimbs.climbs, hasLength(2));
      expect(twoClimbs.nextClimbAfter(1)!.startKm, 4);
      expect(twoClimbs.nextClimbAfter(5), isNull);
    });

    test('rollers and gentle drags are not climbs', () {
      final rollers = RouteProfile(const [
        RoutePoint(0, 10),
        RoutePoint(1, 25),
        RoutePoint(2, 10),
        RoutePoint(3, 25),
        RoutePoint(4, 10),
      ]);
      expect(rollers.climbs, isEmpty);

      final drag = RouteProfile(const [RoutePoint(0, 0), RoutePoint(20, 200)]);
      expect(drag.climbs, isEmpty, reason: '1% is not worth a cue');
    });

    test('total climbing ignores GPS ripple', () {
      final noisy = RouteProfile([
        for (var i = 0; i <= 100; i++)
          RoutePoint(i / 10, 50 + (i.isEven ? 0.8 : -0.8)),
      ]);
      expect(noisy.totalClimbM, 0);

      final real = RouteProfile(const [
        RoutePoint(0, 0),
        RoutePoint(5, 100),
        RoutePoint(10, 40),
        RoutePoint(15, 90),
      ]);
      expect(real.totalClimbM, 150);
    });

    test('bad points are dropped and storage round-trips', () {
      final route = RouteProfile(const [
        RoutePoint(0, 5),
        RoutePoint(1, double.nan),
        RoutePoint(0.5, 6), // goes backwards after the first good point
        RoutePoint(2, 9),
      ]);
      expect(route.points.map((p) => p.km), [0, 0.5, 2]);

      final copy = RouteProfile.fromJson(route.toJson())!;
      expect(copy.points.map((p) => p.elevationM), [5, 6, 9]);
      expect(RouteProfile.fromJson(null), isNull);
      expect(RouteProfile.fromJson('nope'), isNull);
      expect(
        RouteProfile.fromJson([
          [0, 1],
        ]),
        isNull,
      );
    });

    test('downsampling keeps both ends', () {
      final dense = [
        for (var i = 0; i < 5000; i++) RoutePoint(i / 100, i.toDouble()),
      ];
      final thin = RouteProfile.downsample(dense, maxPoints: 600);
      expect(thin, hasLength(600));
      expect(thin.first.km, 0);
      expect(thin.last.km, 49.99);
    });

    test('grade is clamped to what a road can be', () {
      expect(RouteProfile.gradeFrom(altitudeDeltaM: 4, distanceM: 2), 0);
      expect(RouteProfile.gradeFrom(altitudeDeltaM: 5, distanceM: 100), 0.05);
      expect(RouteProfile.gradeFrom(altitudeDeltaM: 90, distanceM: 100), 0.25);
    });
  });
}
