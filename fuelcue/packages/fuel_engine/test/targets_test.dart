import 'package:fuel_engine/fuel_engine.dart';
import 'package:test/test.dart';

int carbs(
  int minutes, {
  Intensity intensity = Intensity.moderate,
  bool highCarb = false,
}) => Targets.carbs(
  plannedDuration: Duration(minutes: minutes),
  intensity: intensity,
  highCarbEnabled: highCarb,
).gramsPerHour;

void main() {
  group('carbohydrate target', () {
    test('follows the blueprint table by planned ride time', () {
      expect(carbs(45), 0, reason: 'under 1 hour: water only');
      expect(carbs(59), 0);
      expect(carbs(60), 30, reason: '1 to 2 hours');
      expect(carbs(120), 30, reason: 'two hours is still the 1 to 2 band');
      expect(carbs(121), 45, reason: '2 to 3 hours');
      expect(carbs(180), 45, reason: 'the blueprint example: 3 h at 45 g/h');
      expect(carbs(181), 60, reason: 'over 3 hours');
      expect(carbs(360), 60);
    });

    test('effort moves the target one step, never past the cap', () {
      expect(carbs(150, intensity: Intensity.easy), 30);
      expect(carbs(150, intensity: Intensity.hard), 60);
      expect(carbs(240, intensity: Intensity.easy), 45);
      expect(
        carbs(240, intensity: Intensity.hard),
        60,
        reason: 'a rider who is not gut-trained never goes above 60',
      );
      expect(carbs(90, intensity: Intensity.hard), 45);
    });

    test('an easy ride keeps its eating cues', () {
      // A design choice, documented in constants.dart: "one step down" from
      // 30 g/h would be nothing, and FuelCue keeps the habit instead.
      expect(carbs(90, intensity: Intensity.easy), 30);
      expect(
        carbs(45, intensity: Intensity.hard),
        0,
        reason: 'effort never adds eating to a ride under an hour',
      );
    });

    test('90 g/h needs a gut-trained rider, a long ride and a hard effort', () {
      expect(carbs(300, intensity: Intensity.hard, highCarb: true), 90);
      expect(carbs(300, highCarb: true), 60);
      expect(
        carbs(150, intensity: Intensity.hard, highCarb: true),
        60,
        reason: 'not over three hours',
      );
      expect(carbs(300, intensity: Intensity.hard), 60);
    });

    test('portions and rhythm', () {
      CarbPlan plan(int minutes, [Intensity i = Intensity.moderate]) =>
          Targets.carbs(
            plannedDuration: Duration(minutes: minutes),
            intensity: i,
            highCarbEnabled: true,
          );
      expect(plan(90).interval, const Duration(minutes: 30));
      expect(plan(90).gramsPerCue, 15);
      expect(plan(150).interval, const Duration(minutes: 20));
      expect(plan(150).gramsPerCue, 15);
      expect(plan(240).gramsPerCue, 20);
      expect(plan(300, Intensity.hard).gramsPerCue, 30);
      expect(plan(45).eats, isFalse);
    });

    test('a climb-heavy route counts as a harder ride', () {
      Intensity effective(Intensity chosen, double km, double climb) =>
          Targets.effectiveIntensity(chosen, distanceKm: km, climbM: climb);
      // 15 m of climbing per km is the threshold.
      expect(effective(Intensity.moderate, 60, 899), Intensity.moderate);
      expect(effective(Intensity.moderate, 60, 900), Intensity.hard);
      expect(effective(Intensity.easy, 60, 1200), Intensity.moderate);
      expect(effective(Intensity.hard, 60, 1200), Intensity.hard);
      expect(effective(Intensity.easy, 0, 500), Intensity.easy);
    });
  });

  group('drink target', () {
    FluidPlan fluid(HeatBand band, [List<SweatTest> tests = const []]) =>
        Targets.fluid(sweat: SweatProfile(tests), band: band);

    test('untested rider: one step up per heat band', () {
      expect(fluid(HeatBand.none).mlPerHour, 450);
      expect(fluid(HeatBand.caution).mlPerHour, 600);
      expect(fluid(HeatBand.extremeCaution).mlPerHour, 750);
      expect(fluid(HeatBand.danger).mlPerHour, 900);
      expect(
        fluid(HeatBand.extremeDanger).mlPerHour,
        1000,
        reason: '80% of 1.35 L/h is 1080 mL: the cap takes it to 1000',
      );
      expect(fluid(HeatBand.caution).sweat.measured, isFalse);
    });

    test('the rhythm tightens in Danger', () {
      expect(fluid(HeatBand.caution).interval, const Duration(minutes: 15));
      expect(fluid(HeatBand.danger).interval, const Duration(minutes: 10));
      expect(fluid(HeatBand.caution).mlPerCue, 150);
      expect(fluid(HeatBand.caution).sipsPerCue, 3, reason: '"three big sips"');
    });

    test('a tested rider replaces most of what they sweat', () {
      SweatTest test(double lostKg) => SweatTest(
        weightBeforeKg: 70,
        weightAfterKg: 70 - lostKg,
        fluidDrunkMl: 0,
        duration: const Duration(hours: 1),
        heatIndexC: 30,
      );
      final plan = fluid(HeatBand.caution, [test(1.0)]);
      expect(plan.sweat.measured, isTrue);
      expect(plan.mlPerHour, 800);

      // A light sweater is never told to drink more than they lose.
      final light = fluid(HeatBand.caution, [test(0.3)]);
      expect(light.mlPerHour, 250);
      expect(light.mlPerHour, lessThanOrEqualTo(300));

      // A heavy sweater hits the hard cap, not 80% of 2.5 L.
      expect(fluid(HeatBand.caution, [test(2.5)]).mlPerHour, 1000);
    });
  });

  group('safety caps', () {
    test('clamp every kind of bad input to something safe', () {
      CappedAmounts limit(double c, double f, {bool high = false}) =>
          SafetyCaps.limit(carbsG: c, fluidMl: f, highCarb: high);

      expect(limit(120, 3000).carbsG, 60);
      expect(limit(120, 3000).fluidMl, 1000);
      expect(limit(120, 0, high: true).carbsG, 90);
      expect(limit(-5, -5).carbsG, 0);
      expect(limit(-5, -5).fluidMl, 0);
      expect(limit(double.nan, double.nan).carbsG, 0);
      expect(limit(double.nan, double.nan).fluidMl, 0);
      expect(limit(double.infinity, double.infinity).carbsG, 0);
      expect(limit(double.infinity, double.infinity).fluidMl, 0);
    });

    test('count what was already taken this hour', () {
      final capped = SafetyCaps.limit(
        carbsG: 30,
        fluidMl: 300,
        highCarb: false,
        carbsAlreadyG: 45,
        fluidAlreadyMl: 900,
      );
      expect(capped.carbsG, 15);
      expect(capped.fluidMl, 100);

      final full = SafetyCaps.limit(
        carbsG: 30,
        fluidMl: 300,
        highCarb: false,
        carbsAlreadyG: 80,
        fluidAlreadyMl: 1400,
      );
      expect(full.carbsG, 0);
      expect(full.fluidMl, 0);
    });

    test('never ask for more than the rider sweats', () {
      final capped = SafetyCaps.limit(
        carbsG: 0,
        fluidMl: 900,
        highCarb: false,
        sweatLPerH: 0.5,
      );
      expect(capped.fluidMl, 500);
    });
  });
}
