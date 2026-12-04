import 'dart:math' as math;

import 'package:fuel_engine/fuel_engine.dart';
import 'package:test/test.dart';

import 'support/sim.dart';

const banana = PackedFood(id: 'banana', carbsPerPortionG: 23, quantity: 3);

/// The Baon list's everyday foods, as the app hands them to the planner.
/// Their quantity means nothing here.
const baon = [
  PackedFood(id: 'banana', carbsPerPortionG: 23, quantity: 0),
  PackedFood(id: 'suman', carbsPerPortionG: 35, quantity: 0),
];

/// The brief's eat cues that ask for grams instead of a food, leaving out
/// the ones no packing could fix: an amount the safety cap has cut below
/// half a portion of anything in the pantry ("about 5 g").
List<String> eatsWithoutFood(RideBrief brief) {
  var smallest = double.infinity;
  for (final food in brief.setup.pantry) {
    if (food.isDrink || food.carbsPerPortionG <= 0) continue;
    smallest = math.min(smallest, food.carbsPerPortionG / 2);
  }
  return [
    for (final s in brief.schedule)
      if (s.cue.kind.hasEat && s.cue.food == null && s.cue.carbsG >= smallest)
        Sim.describe(s.cue),
  ];
}

double carbsIn(List<PackedFood> foods) =>
    foods.fold(0.0, (sum, food) => sum + food.carbsPerPortionG * food.quantity);

PlanInput input({
  int minutes = 180,
  double km = 60,
  double climb = 300,
  Intensity intensity = Intensity.moderate,
  int bottles = 2,
  double bottleMl = 600,
  List<PackedFood> packed = const [],
  List<HeatPoint> heat = const [],
  List<SweatTest> sweatTests = const [],
  bool highCarb = false,
  List<PackedFood> defaults = const [],
}) => PlanInput(
  riderMassKg: 70,
  distanceKm: km,
  climbM: climb,
  plannedDuration: Duration(minutes: minutes),
  intensity: intensity,
  bottles: bottles,
  bottleMl: bottleMl,
  packed: packed,
  heat: heat,
  sweatTests: sweatTests,
  highCarbEnabled: highCarb,
  defaultFoods: defaults,
);

CueRecord slot(int minute, CueKind kind, CueStatus status, {String? slotId}) =>
    CueRecord(
      Cue(
        id: 'c$minute-${status.name}',
        slotId: slotId ?? 'c$minute',
        presentation: 1,
        kind: kind,
        priority: kind.hasDrink ? CuePriority.drink : CuePriority.eat,
        rideClock: Duration(minutes: minute),
        wall: Duration(minutes: minute),
      ),
      status: status,
    );

RideSummary summary({
  double carbs = 120,
  double fluid = 1650,
  double carbTarget = 120,
  double fluidTarget = 1650,
  List<CueRecord> cues = const [],
  int minutes = 180,
  Duration? ranDryAt,
  int symptoms = 0,
}) => RideSummary(
  rideClock: Duration(minutes: minutes),
  wall: Duration(minutes: minutes),
  distanceKm: 60,
  workKJ: 1000,
  carbGramsPerHour: carbTarget > 0 ? 45 : 0,
  carbTargetG: carbTarget,
  fluidTargetMl: fluidTarget,
  carbsG: carbs,
  fluidMl: fluid,
  sodiumMg: 0,
  cues: cues,
  intake: const [],
  ranDryAt: ranDryAt,
  peakBand: HeatBand.caution,
  symptomReports: symptoms,
  stalls: 0,
);

/// Eight eating slots and nothing else, with the given outcomes.
List<CueRecord> eats(List<CueStatus> statuses) => [
  for (var i = 0; i < statuses.length; i++)
    slot(20 * (i + 1), CueKind.eat, statuses[i]),
];

const done = CueStatus.done;
const skipped = CueStatus.skipped;
const missed = CueStatus.missed;

void main() {
  group('the pre-ride brief', () {
    test('the blueprint example: 60 km, three hours, two bottles', () {
      final brief = RidePlanner.plan(input());

      expect(brief.intensity, Intensity.moderate);
      expect(brief.raisedForClimbing, isFalse);
      expect(brief.carb.gramsPerHour, 45);
      expect(brief.fluid.mlPerHour, 600);
      expect(brief.peakFluidMlPerHour, 600);

      // What the ride will actually ask for: 8 portions and 11 sip checks.
      expect(brief.totalCarbsG, 120);
      expect(brief.totalFluidMl, 1650);
      expect(brief.packedCarbsG, 0);
      expect(brief.carbShortfallG, 120);

      // 1200 mL carried, 1650 mL needed: one refill, when the bottles are
      // down to 150 mL after the seventh sip check at 105:00.
      expect(brief.carriedFluidMl, 1200);
      expect(brief.refills, hasLength(1));
      expect(brief.refills.single.at, const Duration(minutes: 110));
      expect(brief.refills.single.km, closeTo(36.67, 0.05));

      // Sweating 0.75 L/h for 3 h and drinking 1.65 L leaves 0.6 kg: 0.86%.
      expect(brief.projectedBodyMassLossFraction, closeTo(0.0086, 0.0002));
      // In the Caution band the electrolyte prompt starts after two hours.
      expect(brief.electrolyteServings, 1);

      // About 750 kJ on the flat plus 250 kJ of climbing.
      expect(brief.energy.lowKcal, 750);
      expect(brief.energy.highKcal, 1250);

      expect(brief.heatKnown, isFalse);
      expect(brief.peakBand, HeatBand.caution);
      expect(brief.warnings, {
        BriefWarning.noForecast,
        BriefWarning.sweatUntested,
        BriefWarning.needsRefill,
        BriefWarning.carbShortfall,
      });
      expect(brief.earlierStartBy, isNull);
    });

    test('a fast plan is planned on the flat, not held as a descent', () {
      // 108 km in three hours averages 36 km/h, above the descent-hold
      // speed. The plan is an average pace, so the brief must still list
      // every cue, the totals and the refill.
      final brief = RidePlanner.plan(input(km: 108, climb: 0));
      expect(brief.schedule, isNotEmpty);
      expect(brief.totalCarbsG, greaterThan(0));
      expect(brief.totalFluidMl, 1650);
      expect(brief.refills, isNotEmpty);
      // The refill is placed at the real pace: 36 km/h for 110 minutes.
      expect(brief.refills.first.km, closeTo(66, 0.5));
      expect(brief.warnings, contains(BriefWarning.needsRefill));
      expect(brief.warnings, contains(BriefWarning.carbShortfall));
    });

    test('the schedule is the ride: the first bite is at minute 20', () {
      final brief = RidePlanner.plan(input());
      final lines = [for (final s in brief.schedule) Sim.describe(s.cue)];
      expect(lines.take(4), [
        '015:00 drink 150ml x3',
        '020:00 eat 15g first',
        '030:00 drink 150ml x3',
        '040:00 eat 15g',
      ]);
      expect(lines, contains('110:00 refill'));
      expect(brief.schedule.first.at, const Duration(minutes: 15));

      // The live ride, ridden as planned, issues exactly the same cues.
      final sim = Sim(brief.setup, step: const Duration(minutes: 1));
      sim.ride(
        const Duration(hours: 3),
        answer: (cue) {
          if (cue.kind == CueKind.refill) {
            sim.engine.refillBottles();
            return null;
          }
          return CueResponse.done;
        },
      );
      expect(sim.transcript, lines);
    });

    test('packed food is counted against the plan', () {
      final brief = RidePlanner.plan(input(packed: [banana]));
      expect(brief.packedCarbsG, 69);
      expect(brief.totalCarbsG, closeTo(120, 12));
      expect(brief.carbShortfallG, closeTo(brief.totalCarbsG - 69, 1e-9));
      expect(brief.warnings, contains(BriefWarning.carbShortfall));

      // The ride offers the three bananas packed and the ones the brief
      // says to bring as well, and never more than that.
      final bring = brief.moreFood.single.quantity;
      expect(bring, greaterThan(0));
      var portions = 0.0;
      for (final s in brief.schedule) {
        portions += s.cue.food?.portions ?? 0;
      }
      expect(portions, lessThanOrEqualTo(3 + bring));
      expect(portions, greaterThan(3));

      final enough = RidePlanner.plan(
        input(
          packed: const [
            PackedFood(id: 'banana', carbsPerPortionG: 23, quantity: 6),
          ],
        ),
      );
      expect(enough.carbShortfallG, 0);
      expect(enough.warnings, isNot(contains(BriefWarning.carbShortfall)));
    });

    test('nothing packed: the brief packs whole foods and the ride names '
        'them', () {
      // [BLUEPRINT] The brief says what to pack ("3 bananas"), and every
      // eat cue speaks food, never grams.
      final brief = RidePlanner.plan(input(defaults: baon));
      expect(brief.suggestedFood, isNotEmpty);
      for (final food in brief.suggestedFood) {
        expect(food.quantity, greaterThan(0));
        expect(food.quantity, food.quantity.roundToDouble(), reason: food.id);
      }
      // Enough for the whole plan, and less than one portion over.
      final carbs = carbsIn(brief.suggestedFood);
      expect(carbs, greaterThanOrEqualTo(brief.totalCarbsG));
      expect(carbs - brief.totalCarbsG, lessThan(35));
      // What the brief says to pack is what the ride offers.
      expect(brief.setup.pantry, brief.suggestedFood);
      final eats = brief.schedule.where((s) => s.cue.kind.hasEat).toList();
      expect(eats, isNotEmpty);
      for (final s in eats) {
        expect(s.cue.food, isNotNull, reason: Sim.describe(s.cue));
      }
      // The rider packed nothing themselves.
      expect(brief.packedCarbsG, 0);
      expect(brief.moreFood, isEmpty);
    });

    test('a short ride is packed with one kind of food', () {
      final brief = RidePlanner.plan(
        input(minutes: 100, km: 33, climb: 100, defaults: baon),
      );
      expect(brief.totalCarbsG, greaterThan(0));
      expect(brief.suggestedFood, hasLength(1));
      expect(brief.suggestedFood.single.id, 'banana');
      expect(
        brief.suggestedFood.single.quantity,
        (brief.totalCarbsG / 23).ceil(),
      );
    });

    test('a long ride mixes the Baon foods instead of a pile of one', () {
      final brief = RidePlanner.plan(
        input(minutes: 360, km: 120, defaults: baon),
      );
      expect([for (final f in brief.suggestedFood) f.id], ['banana', 'suman']);
      final bananas = brief.suggestedFood.first.quantity;
      final suman = brief.suggestedFood.last.quantity;
      expect((bananas - suman).abs(), lessThanOrEqualTo(1));
    });

    test('packed but short: bring more of the rider\'s own food', () {
      final brief = RidePlanner.plan(input(packed: [banana], defaults: baon));
      expect(brief.suggestedFood, isEmpty);
      expect(brief.moreFood, hasLength(1));
      expect(brief.moreFood.single.id, 'banana');
      // Whole bananas that, with the three packed, cover the plan's eat
      // cues, less than one banana over.
      final bring = brief.moreFood.single.quantity;
      expect(bring, bring.roundToDouble());
      expect(69 + 23 * bring, greaterThanOrEqualTo(brief.totalCarbsG));
      expect(69 + 23 * bring - brief.totalCarbsG, lessThan(23));
      // What the brief says to bring is what the ride offers: the bananas
      // packed and the ones to add, so no eat cue falls back to grams once
      // the first three are gone.
      expect(brief.setup.pantry, hasLength(1));
      expect(brief.setup.pantry.single.id, 'banana');
      expect(
        brief.setup.pantry.single.quantity,
        3 + brief.moreFood.single.quantity,
      );
      expect(eatsWithoutFood(brief), isEmpty);
    });

    test('packed only a drink: the shortfall comes from the Baon list', () {
      const drink = PackedFood(
        id: 'sports',
        carbsPerPortionG: 30,
        fluidPerPortionMl: 500,
        quantity: 1,
        isDrink: true,
      );
      final brief = RidePlanner.plan(input(packed: [drink], defaults: baon));
      expect(brief.moreFood, isNotEmpty);
      expect(
        carbsIn(brief.moreFood),
        greaterThanOrEqualTo(brief.carbShortfallG),
      );
      expect(brief.moreFood.first.id, 'banana');
      // The drink stays in the pantry, the Baon food joins it, and every
      // eat cue names a food.
      expect(brief.setup.pantry.first, drink);
      expect(
        [for (final f in brief.setup.pantry.skip(1)) f.id],
        [for (final f in brief.moreFood) f.id],
      );
      expect(eatsWithoutFood(brief), isEmpty);
    });

    test('whatever is packed, no eat cue falls back to grams', () {
      // From one to eight hours at every intensity: nothing packed, only a
      // drink, and too little of the rider's own food.
      const drink = PackedFood(
        id: 'sports',
        carbsPerPortionG: 30,
        fluidPerPortionMl: 500,
        quantity: 1,
        isDrink: true,
      );
      const packs = <List<PackedFood>>[
        [],
        [drink],
        [banana],
        [drink, banana],
        [PackedFood(id: 'gel', carbsPerPortionG: 22, quantity: 1)],
      ];
      for (var minutes = 60; minutes <= 480; minutes += 30) {
        for (final intensity in Intensity.values) {
          for (final packed in packs) {
            final brief = RidePlanner.plan(
              input(
                minutes: minutes,
                km: minutes / 3,
                intensity: intensity,
                packed: packed,
                defaults: baon,
              ),
            );
            expect(
              eatsWithoutFood(brief),
              isEmpty,
              reason:
                  '$minutes min, ${intensity.name}, '
                  '${[for (final f in packed) f.id]}',
            );
          }
        }
      }
    });

    test('enough packed: nothing more to bring', () {
      final brief = RidePlanner.plan(
        input(
          packed: const [
            PackedFood(id: 'banana', carbsPerPortionG: 23, quantity: 6),
          ],
          defaults: baon,
        ),
      );
      expect(brief.carbShortfallG, 0);
      expect(brief.moreFood, isEmpty);
      expect(brief.suggestedFood, isEmpty);
    });

    test('with no Baon list there is nothing to suggest', () {
      final brief = RidePlanner.plan(input());
      expect(brief.suggestedFood, isEmpty);
      expect(brief.moreFood, isEmpty);
      expect(brief.setup.pantry, isEmpty);
    });

    test('a short spin needs water and nothing else', () {
      final brief = RidePlanner.plan(
        input(minutes: 45, km: 15, climb: 50, bottles: 1),
      );
      expect(brief.carb.eats, isFalse);
      expect(brief.totalCarbsG, 0);
      expect(brief.schedule.where((s) => s.cue.kind.hasEat), isEmpty);
      expect(brief.refills, isEmpty);
      expect(brief.warnings, isNot(contains(BriefWarning.carbShortfall)));
      expect(brief.warnings, isNot(contains(BriefWarning.needsRefill)));
    });

    test('a climb-heavy route is planned one step harder', () {
      final brief = RidePlanner.plan(input(climb: 1200));
      expect(brief.raisedForClimbing, isTrue);
      expect(brief.intensity, Intensity.hard);
      expect(brief.carb.gramsPerHour, 60);
    });

    test('no bottles: say so, and do not pretend to track them', () {
      final brief = RidePlanner.plan(input(bottles: 0));
      expect(brief.warnings, contains(BriefWarning.noBottles));
      expect(brief.refills, isEmpty);
      expect(brief.carriedFluidMl, 0);
    });

    test('a measured sweat rate replaces the guess', () {
      final brief = RidePlanner.plan(
        input(
          sweatTests: const [
            SweatTest(
              weightBeforeKg: 70,
              weightAfterKg: 69.2,
              fluidDrunkMl: 500,
              duration: Duration(hours: 1),
              heatIndexC: 30,
            ),
          ],
        ),
      );
      // 1.3 L/h measured: replace 80%, rounded to 50 mL.
      expect(brief.fluid.sweat.measured, isTrue);
      expect(brief.fluid.mlPerHour, 1000);
      expect(brief.warnings, isNot(contains(BriefWarning.sweatUntested)));
    });

    test('a heavy sweater on a long ride is warned about body-mass loss', () {
      final brief = RidePlanner.plan(
        input(
          minutes: 300,
          km: 100,
          sweatTests: const [
            SweatTest(
              weightBeforeKg: 70,
              weightAfterKg: 68,
              fluidDrunkMl: 0,
              duration: Duration(hours: 1),
              heatIndexC: 30,
            ),
          ],
        ),
      );
      // Sweating 2 L/h but capped at 1 L/h of drinking: about 5 kg down
      // over five hours, far past the 2% guard.
      expect(brief.fluid.mlPerHour, 1000);
      expect(brief.projectedBodyMassLossFraction, greaterThan(0.02));
      expect(brief.warnings, contains(BriefWarning.bodyMassLoss));
      expect(brief.warnings, contains(BriefWarning.plainWaterLongRide));
    });

    test('Danger at midday: suggest the earlier start that avoids it', () {
      List<HeatPoint> hourly(Map<int, double> byHour) => [
        for (final e in byHour.entries)
          HeatPoint(Duration(hours: e.key), e.value),
      ];
      final brief = RidePlanner.plan(
        input(
          heat: hourly({
            -4: 30,
            -3: 31,
            -2: 33,
            -1: 36,
            0: 38,
            1: 42,
            2: 44,
            3: 45,
          }),
        ),
      );

      expect(brief.heatKnown, isTrue);
      expect(brief.peakHeatIndexC, 45);
      expect(brief.peakBand, HeatBand.danger);
      expect(brief.warnings, contains(BriefWarning.heatDanger));
      expect(brief.warnings, isNot(contains(BriefWarning.noForecast)));

      // Starting one or two hours earlier still runs into the 42 C hour.
      // Three hours earlier the whole ride stays in Extreme caution.
      expect(brief.earlierStartBy, const Duration(hours: 3));
      expect(brief.earlierStartPeakC, 38);

      // The plan starts at Extreme caution (750 mL/h) and rises to the
      // Danger target (900 mL/h) when the band does.
      expect(brief.fluid.mlPerHour, 750);
      expect(brief.peakFluidMlPerHour, 900);
      expect(
        brief.schedule.where((s) => s.cue.kind == CueKind.heatWarning),
        hasLength(1),
      );
    });

    test(
      'Extreme danger is its own warning, and no earlier start is invented',
      () {
        final brief = RidePlanner.plan(
          input(heat: const [HeatPoint(Duration.zero, 53)]),
        );
        expect(brief.peakBand, HeatBand.extremeDanger);
        expect(brief.warnings, contains(BriefWarning.heatExtremeDanger));
        expect(brief.warnings, isNot(contains(BriefWarning.heatDanger)));
        expect(
          brief.earlierStartBy,
          isNull,
          reason: 'the forecast does not reach back before the start',
        );
      },
    );

    test('90 g/h comes with the advice to use a drink mix', () {
      final brief = RidePlanner.plan(
        input(minutes: 300, km: 110, intensity: Intensity.hard, highCarb: true),
      );
      expect(brief.carb.gramsPerHour, 90);
      expect(brief.warnings, contains(BriefWarning.highCarbNeedsMix));
    });
  });

  group('the post-ride review', () {
    test('a ride done to plan scores 100', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(const Duration(hours: 3));
      sim.apply(sim.engine.finish());
      final review = Review.of(sim.engine.summary);

      expect(review.carbShare, 1);
      expect(review.fluidShare, 1);
      expect(review.cueCompletion, 1);
      expect(review.slotsTotal, 17, reason: '19 instructions, 2 merged');
      expect(review.score, 100);
      expect(review.fullyFueled, isTrue);
      expect(review.lesson, Lesson.fullyFueled);
    });

    test('a ride with every cue ignored scores 0', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      sim.ride(const Duration(hours: 3), answer: (_) => null);
      sim.apply(sim.engine.finish());
      final review = Review.of(sim.engine.summary);

      expect(review.score, 0);
      expect(review.fullyFueled, isFalse);
      expect(review.lesson, Lesson.skippedFirstBite);
    });

    test('the score weighs eating, then drinking, then answering', () {
      // Ate everything, drank 80%, answered everything: 50 + 28 + 15.
      final review = Review.of(
        summary(fluid: 1320, cues: eats(List.filled(8, done))),
      );
      expect(review.score, 93);
      expect(review.fullyFueled, isTrue);
      expect(review.lesson, Lesson.fullyFueled);
    });

    test('a ride with no eating plan is not marked down for not eating', () {
      final review = Review.of(
        summary(carbs: 0, carbTarget: 0, fluid: 450, fluidTarget: 450),
      );
      expect(review.carbShare, 1);
      expect(review.score, 100);
      expect(review.lesson, Lesson.fullyFueled);
    });

    test('drinking far past the plan costs points and is the lesson', () {
      // 25% over is fine: no penalty.
      expect(
        Review.of(
          summary(fluid: 1650 * 1.2, cues: eats(List.filled(8, done))),
        ).score,
        100,
      );
      // 65% over: fluid points fall to 0.6, so 50 + 21 + 15.
      final review = Review.of(
        summary(fluid: 1650 * 1.65, cues: eats(List.filled(8, done))),
      );
      expect(review.score, 86);
      expect(review.lesson, Lesson.drankTooMuch);
    });

    test('one lesson, safety first', () {
      final all = eats(List.filled(8, done));
      expect(
        Review.of(
          summary(
            cues: all,
            symptoms: 1,
            ranDryAt: const Duration(minutes: 30),
          ),
        ).lesson,
        Lesson.heatSymptoms,
      );
      expect(
        Review.of(
          summary(cues: all, ranDryAt: const Duration(minutes: 30)),
        ).lesson,
        Lesson.ranDry,
      );
      expect(
        Review.of(
          summary(cues: all, ranDryAt: const Duration(minutes: 170)),
        ).lesson,
        Lesson.fullyFueled,
        reason: 'running dry ten minutes from home is not a lesson',
      );
    });

    test('skipping the first bite is the lesson, unless it was made up', () {
      final skippedFirst = eats([skipped, ...List.filled(7, done)]);
      expect(
        Review.of(summary(carbs: 84, cues: skippedFirst)).lesson,
        Lesson.skippedFirstBite,
      );
      expect(
        Review.of(summary(carbs: 110, cues: skippedFirst)).lesson,
        Lesson.fullyFueled,
      );
    });

    test('eating or drinking too little', () {
      final patchy = eats([
        done,
        missed,
        done,
        missed,
        done,
        missed,
        done,
        missed,
      ]);
      expect(
        Review.of(summary(carbs: 48, cues: patchy)).lesson,
        Lesson.ateTooLittle,
      );
      expect(
        Review.of(summary(fluid: 800, cues: eats(List.filled(8, done)))).lesson,
        Lesson.drankTooLittle,
      );
    });

    test('fading in the second half', () {
      final faded = eats([
        done,
        done,
        done,
        done,
        done,
        missed,
        missed,
        missed,
      ]);
      // 75% eaten, 70% drunk: neither is the headline. The pattern is.
      final review = Review.of(summary(carbs: 90, fluid: 1155, cues: faded));
      expect(review.lesson, Lesson.fadedLate);
      expect(review.fullyFueled, isFalse);
    });

    test('decent but not complete', () {
      final patchy = eats([done, done, missed, done, done, missed, done, done]);
      // 70% eaten, 80% drunk, 6 of 8 answered: 35 + 28 + 11.25.
      final review = Review.of(summary(carbs: 84, fluid: 1320, cues: patchy));
      expect(review.score, 74);
      expect(review.lesson, Lesson.almostThere);
      expect(review.fullyFueled, isFalse);
    });

    test('an instruction shown twice is one instruction', () {
      final review = Review.of(
        summary(
          cues: [
            slot(20, CueKind.eat, CueStatus.later, slotId: 'a'),
            slot(25, CueKind.eat, done, slotId: 'a'),
            slot(40, CueKind.eat, skipped, slotId: 'b'),
            slot(45, CueKind.eat, skipped, slotId: 'b'),
          ],
        ),
      );
      expect(review.slotsTotal, 2);
      expect(review.slotsDone, 1);
      expect(review.cueCompletion, 0.5);
    });

    test('lesson names survive storage', () {
      for (final lesson in Lesson.values) {
        expect(Lesson.fromWire(lesson.wire), lesson);
        expect(RegExp(r'^[a-z_]+$').hasMatch(lesson.wire), isTrue);
      }
      expect(Lesson.fromWire('nope'), isNull);
    });
  });

  group('history', () {
    PastRide ride({
      int gPerH = 45,
      double share = 1,
      bool fueled = true,
      bool? stomach,
    }) => PastRide(
      carbGramsPerHour: gPerH,
      carbShare: share,
      fullyFueled: fueled,
      stomachTrouble: stomach,
    );

    test('the streak counts back from the latest ride', () {
      expect(Review.streak([]), 0);
      expect(Review.streak([ride(), ride(), ride(fueled: false), ride()]), 2);
      expect(Review.streak([ride(fueled: false), ride(), ride()]), 0);
    });

    test('three eating rides in a row under half raises the flag', () {
      final low = ride(share: 0.4, fueled: false);
      expect(Review.underFueling([low, low, low]), isTrue);
      expect(Review.underFueling([low, low]), isFalse);
      expect(Review.underFueling([low, ride(), low, low]), isFalse);
      // A water-only spin in between neither counts nor breaks the run.
      expect(Review.underFueling([low, ride(gPerH: 0), low, low]), isTrue);
    });

    test('90 g/h unlocks after three clean rides at 60', () {
      final clean = ride(gPerH: 60, share: 0.95, stomach: false);
      expect(Review.highCarbEligible([clean, clean, clean]), isTrue);
      expect(Review.highCarbEligible([clean, clean]), isFalse);
      // Not asked about their stomach, upset, under-eaten, or at 45 g/h:
      // none of those count.
      expect(
        Review.highCarbEligible([
          clean,
          clean,
          ride(gPerH: 60, share: 0.95),
          ride(gPerH: 60, share: 0.95, stomach: true),
          ride(gPerH: 60, share: 0.7, stomach: false),
          ride(gPerH: 45, share: 1, stomach: false),
        ]),
        isFalse,
      );
    });

    test('weight is shown as a seven-day average', () {
      final today = DateTime.utc(2026, 5, 10);
      WeightEntry on(int daysAgo, double kg) =>
          WeightEntry(today.subtract(Duration(days: daysAgo)), kg);

      expect(WeightTrend.average([], today), isNull);
      expect(
        WeightTrend.average([on(0, 70), on(3, 71), on(6, 72)], today),
        closeTo(71, 1e-9),
      );
      // Day 7 is outside the window; tomorrow has not happened.
      expect(
        WeightTrend.average([on(0, 70), on(7, 90), on(-1, 50)], today),
        70,
      );
      expect(WeightTrend.average([on(9, 80)], today), isNull);
    });
  });

  group('stored names', () {
    test('every cue kind and setting round-trips', () {
      for (final kind in CueKind.values) {
        expect(CueKind.fromWire(kind.wire), kind);
        expect(RegExp(r'^[a-z_]{1,32}$').hasMatch(kind.wire), isTrue);
      }
      for (final mode in CueConfirmation.values) {
        expect(CueConfirmation.fromWire(mode.wire), mode);
      }
      expect(CueConfirmation.fromWire(null), CueConfirmation.assumeDone);
      for (final intensity in Intensity.values) {
        expect(Intensity.fromWire(intensity.wire), intensity);
      }
      expect(Intensity.fromWire('sprint'), Intensity.moderate);
    });

    test('a ride setup survives storage', () {
      final brief = RidePlanner.plan(
        input(packed: [banana], heat: const [HeatPoint(Duration.zero, 34)]),
      );
      final copy = RideSetup.fromJson(brief.setup.toJson());
      expect(copy.toJson(), brief.setup.toJson());
      expect(copy.carb.gramsPerHour, 45);
      expect(copy.bottleCapacityMl, 1200);
      // The three bananas packed and the ones the brief says to add.
      expect(copy.pantry.single.quantity, 3 + brief.moreFood.single.quantity);
      expect(copy.confirmation, CueConfirmation.assumeDone);
    });
  });
}
