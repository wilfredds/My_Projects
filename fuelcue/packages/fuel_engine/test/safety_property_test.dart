import 'dart:convert';
import 'dart:math';

import 'package:fuel_engine/fuel_engine.dart';
import 'package:test/test.dart';

import 'support/sim.dart';

/// Property tests: thousands of random rides with a random, badly behaved
/// rider. Whatever happens, the engine must stay inside its safety caps and
/// its own rules, and must give the same answer every time.
///
/// The seeds are fixed, so a failure is always reproducible.
void main() {
  const seeds = 400;

  test('no random ride ever breaks a safety cap or a live rule', () {
    for (var seed = 1; seed <= seeds; seed++) {
      runRide(seed);
    }
  });

  test('the same ride always produces the same cues', () {
    for (var seed = 1; seed <= 60; seed++) {
      final a = runRide(seed);
      final b = runRide(seed);
      expect(b.lines, a.lines, reason: 'seed $seed');
      expect(b.snapshot, a.snapshot, reason: 'seed $seed');
    }
  });

  test('a ride restored from its snapshot carries on identically', () {
    for (var seed = 1; seed <= 120; seed++) {
      final straight = runRide(seed);
      // Kill and restore the engine every few ticks, through real JSON.
      final interrupted = runRide(seed, restoreEvery: 1 + seed % 7);
      expect(interrupted.lines, straight.lines, reason: 'seed $seed');
      expect(interrupted.snapshot, straight.snapshot, reason: 'seed $seed');
    }
  });

  test('every plan the planner can produce respects the caps', () {
    final r = Random(99);
    for (var i = 0; i < 150; i++) {
      final hours = 0.5 + r.nextDouble() * 6.5;
      final highCarb = r.nextBool();
      final brief = RidePlanner.plan(
        PlanInput(
          riderMassKg: 45 + r.nextDouble() * 60,
          distanceKm: 10 + r.nextDouble() * 150,
          climbM: r.nextDouble() * 2500,
          plannedDuration: Duration(minutes: (hours * 60).round()),
          intensity: Intensity.values[r.nextInt(3)],
          bottles: r.nextInt(4),
          bottleMl: 500 + r.nextInt(6) * 50,
          highCarbEnabled: highCarb,
          sweatTests: _randomSweatTests(r),
          heat: _randomHeat(r, Duration(minutes: (hours * 60).round())),
        ),
      );
      final ceiling = SafetyCaps.carbCeilingGPerH(highCarb: highCarb);
      expect(brief.carb.gramsPerHour, lessThanOrEqualTo(ceiling));
      expect(brief.fluid.mlPerHour, lessThanOrEqualTo(1000));
      expect(brief.peakFluidMlPerHour, lessThanOrEqualTo(1000));
      expect(brief.totalCarbsG, lessThanOrEqualTo(ceiling * hours + 1e-6));
      expect(brief.totalFluidMl, lessThanOrEqualTo(1000 * hours + 1e-6));
      _expectNoHourOver(
        [
          for (final s in brief.schedule)
            (at: s.cue.wall, carbsG: s.cue.carbsG, fluidMl: s.cue.fluidMl),
        ],
        carbCeiling: ceiling,
        reason: 'plan $i',
      );
    }
  });
}

final class Outcome {
  Outcome(this.lines, this.snapshot);

  final List<String> lines;
  final String snapshot;
}

List<SweatTest> _randomSweatTests(Random r) => [
  for (var i = r.nextInt(4); i > 0; i--)
    SweatTest(
      weightBeforeKg: 70,
      // From a 0.4 kg gain to an absurd 6 kg loss: some are unusable.
      weightAfterKg: 70.4 - r.nextDouble() * 6.4 * r.nextDouble(),
      fluidDrunkMl: r.nextInt(900).toDouble(),
      urineMl: r.nextInt(3) == 0 ? r.nextInt(300).toDouble() : 0,
      duration: Duration(minutes: 10 + r.nextInt(110)),
      heatIndexC: r.nextBool() ? 24 + r.nextDouble() * 24 : null,
    ),
];

List<HeatPoint> _randomHeat(Random r, Duration length) {
  if (r.nextInt(4) == 0) return const [];
  final points = <HeatPoint>[];
  var at = Duration.zero;
  var hi = 24 + r.nextDouble() * 22;
  while (at <= length + const Duration(hours: 1)) {
    points.add(HeatPoint(at, hi));
    at += Duration(minutes: 20 + r.nextInt(70));
    // A random walk that can reach Extreme danger.
    hi = (hi + (r.nextDouble() - 0.4) * 9).clamp(22.0, 56.0);
  }
  return points;
}

RouteProfile? _randomRoute(Random r, double km) {
  if (r.nextInt(3) != 0) return null;
  final points = <RoutePoint>[];
  var elevation = 20 + r.nextDouble() * 200;
  for (var at = 0.0; at <= km; at += 0.5) {
    points.add(RoutePoint(at, elevation));
    elevation = max(0, elevation + (r.nextDouble() - 0.45) * 40);
  }
  return RouteProfile(points);
}

/// No rolling hour of the given amounts adds up to more than the caps.
void _expectNoHourOver(
  List<({Duration at, double carbsG, double fluidMl})> amounts, {
  required int carbCeiling,
  required String reason,
}) {
  for (var i = 0; i < amounts.length; i++) {
    final end = amounts[i].at;
    final start = end - const Duration(hours: 1);
    var carbs = 0.0;
    var fluid = 0.0;
    for (var j = i; j >= 0 && amounts[j].at > start; j--) {
      carbs += amounts[j].carbsG;
      fluid += amounts[j].fluidMl;
    }
    expect(
      carbs,
      lessThanOrEqualTo(carbCeiling + 1e-6),
      reason: '$reason: carbohydrate in the hour to ${Sim.clock(end)}',
    );
    expect(
      fluid,
      lessThanOrEqualTo(FuelConstants.fluidCapMlPerH + 1e-6),
      reason: '$reason: fluid in the hour to ${Sim.clock(end)}',
    );
  }
}

/// Rides one random ride, checking the invariants at every step.
///
/// With [restoreEvery] > 0 the engine is thrown away and rebuilt from its
/// JSON snapshot every that many ticks, as the phone would after killing
/// the app.
Outcome runRide(int seed, {int restoreEvery = 0}) {
  final r = Random(seed);
  final taps = Random(seed * 7919 + 13);
  final why = 'seed $seed';

  final duration = Duration(minutes: 20 + r.nextInt(380));
  final km = 5 + r.nextDouble() * 140;
  final setup = setupFor(
    duration: duration,
    distanceKm: km,
    intensity: Intensity.values[r.nextInt(3)],
    highCarb: r.nextBool(),
    bottleMl: r.nextInt(5) < 2 ? 0 : 400.0 + r.nextInt(1200),
    heat: _randomHeat(r, duration),
    pantry: [
      for (var i = r.nextInt(4); i > 0; i--)
        PackedFood(
          id: 'food$i',
          carbsPerPortionG: 8.0 + r.nextInt(40),
          quantity: (1 + r.nextInt(6)).toDouble(),
          sodiumPerPortionMg: r.nextInt(300).toDouble(),
        ),
    ],
    sweatTests: _randomSweatTests(r),
    route: _randomRoute(r, km),
    confirmation: r.nextBool()
        ? CueConfirmation.assumeDone
        : CueConfirmation.tapRequired,
    riderKg: 42.0 + r.nextInt(70),
  );
  final carbCeiling = SafetyCaps.carbCeilingGPerH(
    highCarb: setup.carb.highCarb,
  );

  var engine = RideEngine(setup);
  final lines = <String>[];
  Cue? previous;

  void check(List<EngineEvent> events, {required bool viaTick}) {
    final issued = [
      for (final e in events)
        if (e is CueIssued) e.cue,
    ];
    expect(issued.length, lessThanOrEqualTo(1), reason: '$why: one at a time');
    for (final cue in issued) {
      final line = Sim.describe(cue);
      lines.add(line);

      // Amounts are real numbers inside the hard limits.
      expect(cue.carbsG.isFinite && cue.carbsG >= 0, isTrue, reason: why);
      expect(cue.fluidMl.isFinite && cue.fluidMl >= 0, isTrue, reason: why);
      expect(cue.carbsG, lessThanOrEqualTo(carbCeiling), reason: '$why $line');
      expect(cue.fluidMl, lessThanOrEqualTo(1000), reason: '$why $line');

      // A cue says what its kind promises, and nothing else.
      expect(cue.fluidMl > 0, cue.kind.hasDrink, reason: '$why $line');
      expect(cue.carbsG > 0, cue.kind.hasEat, reason: '$why $line');
      final food = cue.food;
      if (food != null) {
        expect(food.carbsG, closeTo(cue.carbsG, 1e-9), reason: '$why $line');
        expect(food.portions * 2, food.portions * 2 ~/ 1, reason: 'halves');
      }

      final view = engine.view;
      expect(view.activeCue?.id, cue.id, reason: why);
      if (!cue.urgent) {
        expect(viaTick, isTrue, reason: '$why: only a tick issues $line');
        expect(view.descentHold, isFalse, reason: '$why: held on descents');
        // The card has the floor for what it says: no cue repeats it.
        final card = view.catchUp?.items.map((i) => i.kind).toSet() ?? {};
        expect(
          cue.kind.hasDrink && card.contains(CatchUpKind.drink) ||
              cue.kind.hasEat && card.contains(CatchUpKind.eat) ||
              cue.kind == CueKind.refill && card.contains(CatchUpKind.refill) ||
              cue.kind == CueKind.shadeStop && card.isNotEmpty,
          isFalse,
          reason: '$why: $line repeats the card ${card.toList()}',
        );
        final before = previous;
        if (before != null) {
          expect(
            cue.wall - before.wall,
            greaterThanOrEqualTo(FuelConstants.nagFloor),
            reason: '$why: nag floor before $line',
          );
        }
      }
      previous = cue;
    }
  }

  CueResponse? answer() => switch (taps.nextInt(100)) {
    < 50 => CueResponse.done,
    < 65 => CueResponse.later,
    < 80 => CueResponse.skip,
    _ => null,
  };

  var wall = Duration.zero;
  final end = duration + Duration(minutes: r.nextInt(50) - 15);
  var mode = 0;
  var modeLeft = Duration.zero;
  var kmh = 22.0;
  var grade = 0.0;
  var ticks = 0;

  while (wall < end) {
    if (modeLeft <= Duration.zero) {
      final pick = r.nextInt(100);
      if (pick < 68) {
        mode = 0; // riding
        modeLeft = Duration(seconds: 60 + r.nextInt(900));
        kmh = 8.0 + r.nextInt(38);
        grade = (r.nextDouble() - 0.5) * 0.2;
      } else if (pick < 84) {
        mode = 1; // stopped
        modeLeft = Duration(seconds: 10 + r.nextInt(600));
      } else if (pick < 94) {
        mode = 2; // no GPS fix
        modeLeft = Duration(seconds: 30 + r.nextInt(300));
      } else {
        mode = 3; // the phone slept
        modeLeft = Duration.zero;
      }
    }

    final Duration dt;
    if (mode == 3) {
      dt = Duration(seconds: 90 + r.nextInt(1200));
      mode = 0;
    } else {
      dt = Duration(milliseconds: 500 + r.nextInt(29500));
    }
    wall += dt;
    modeLeft -= dt;

    final events = engine.tick(
      RideTick(
        wall: wall,
        speedMps: switch (mode) {
          0 => kmh / 3.6,
          1 => r.nextDouble() * 0.5,
          _ => null,
        },
        grade: r.nextInt(50) == 0 ? double.nan : grade,
        distanceDeltaM: r.nextInt(40) == 0 ? -5 : null,
      ),
    );
    check(events, viaTick: true);

    // The rider reacts.
    for (final event in events) {
      if (event is! CueIssued) continue;
      final response = answer();
      if (response != null) {
        check(engine.respond(event.cue.id, response), viaTick: false);
      }
    }
    final showing = engine.view.activeCue;
    if (showing != null && taps.nextInt(40) == 0) {
      // A late tap on a cue that has been sitting there.
      check(engine.respond(showing.id, CueResponse.done), viaTick: false);
    }
    final card = engine.view.catchUp;
    if (card != null && taps.nextInt(4) == 0) {
      final item = card.items[taps.nextInt(card.items.length)];
      check(engine.completeCatchUp(item.kind), viaTick: false);
    }
    switch (taps.nextInt(400)) {
      case < 4:
        check(
          engine.logIntake(
            ManualIntake(
              carbsG: taps.nextInt(60).toDouble(),
              fluidMl: taps.nextInt(500).toDouble(),
              sodiumMg: taps.nextInt(400).toDouble(),
            ),
          ),
          viaTick: false,
        );
      case < 6:
        check(engine.refillBottles(), viaTick: false);
      case < 7:
        final symptom = engine.reportSymptom();
        check(symptom, viaTick: false);
        expect(
          symptom.whereType<CueIssued>().single.cue.kind,
          CueKind.coolDown,
          reason: '$why: a symptom always gets its card at once',
        );
      case < 8:
        // A stale tap on a cue that is no longer showing does nothing.
        expect(engine.respond('no-such-cue', CueResponse.done), isEmpty);
    }

    ticks++;
    if (restoreEvery > 0 && ticks % restoreEvery == 0) {
      final frozen = jsonEncode(engine.toJson());
      final thawedSetup = RideSetup.fromJson(
        (jsonDecode(jsonEncode(setup.toJson())) as Map).cast<String, Object?>(),
      );
      engine = RideEngine.restore(
        thawedSetup,
        (jsonDecode(frozen) as Map).cast<String, Object?>(),
      );
      expect(jsonEncode(engine.toJson()), frozen, reason: '$why: round trip');
    }
  }

  check(engine.finish(), viaTick: false);
  final summary = engine.summary;
  final view = engine.view;
  expect(view.finished, isTrue);
  expect(view.activeCue, isNull);
  expect(engine.tick(RideTick(wall: wall + const Duration(hours: 1))), isEmpty);

  // Nothing is left hanging, and the books balance.
  for (final record in summary.cues) {
    expect(record.status, isNot(CueStatus.pending), reason: why);
  }
  var carbs = 0.0;
  var fluid = 0.0;
  for (final record in summary.intake) {
    carbs += record.carbsG;
    fluid += record.fluidMl;
  }
  expect(summary.carbsG, closeTo(carbs, 1e-6), reason: why);
  expect(summary.fluidMl, closeTo(fluid, 1e-6), reason: why);
  expect(view.tankFraction, inInclusiveRange(0, 1), reason: why);
  expect(summary.workKJ.isFinite && summary.workKJ >= 0, isTrue, reason: why);
  expect(summary.distanceKm.isFinite, isTrue, reason: why);

  // The heart of it: whatever the rider did, what the engine itself asked
  // for and had confirmed never exceeds the caps in any rolling hour.
  _expectNoHourOver(
    [
      for (final record in summary.intake)
        if (record.source != IntakeSource.manual)
          (at: record.wall, carbsG: record.carbsG, fluidMl: record.fluidMl),
    ],
    carbCeiling: carbCeiling,
    reason: why,
  );

  // Packed food is never handed out twice: what the cues and the catch-up
  // card had the rider eat fits inside what was packed.
  final eaten = <String, double>{};
  for (final record in summary.intake) {
    final id = record.foodId;
    if (id == null || record.source == IntakeSource.manual) continue;
    final item = setup.pantry.firstWhere((f) => f.id == id);
    eaten[id] = (eaten[id] ?? 0) + record.carbsG / item.carbsPerPortionG;
  }
  for (final item in setup.pantry) {
    expect(
      eaten[item.id] ?? 0,
      lessThanOrEqualTo(item.quantity + 1e-9),
      reason: '$why: ${item.id}',
    );
  }

  // The review never crashes and never leaves its range.
  final review = Review.of(summary);
  expect(review.score, inInclusiveRange(0, 100), reason: why);
  expect(review.carbShare.isFinite && review.fluidShare.isFinite, isTrue);

  lines.addAll([
    for (final record in summary.cues)
      '${record.cue.id} ${record.status.name} ${record.assumed}',
  ]);
  return Outcome(lines, jsonEncode(engine.toJson()));
}
