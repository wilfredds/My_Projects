import 'package:fuel_engine/fuel_engine.dart';
import 'package:test/test.dart';

import 'support/sim.dart';

const hot36 = [HeatPoint(Duration.zero, 36)];

void main() {
  group('confirming cues', () {
    test('assume done: an untouched cue counts, and is marked assumed', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(const Duration(hours: 3), answer: (_) => null);
      sim.apply(sim.engine.finish());

      final summary = sim.engine.summary;
      // Eight portions of 15 g (minutes 20 to 160) and eleven sip checks of
      // 150 mL (minutes 15 to 165): the same totals as a rider who taps.
      expect(summary.carbsG, 120);
      expect(summary.fluidMl, 1650);
      for (final record in summary.cues) {
        expect(record.status, CueStatus.done);
        expect(record.assumed, isTrue);
      }
    });

    test('tap required: an unanswered cue is missed and nothing is logged', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      sim.ride(const Duration(hours: 3), answer: (_) => null);
      sim.apply(sim.engine.finish());

      final summary = sim.engine.summary;
      expect(summary.carbsG, 0);
      expect(summary.fluidMl, 0);
      for (final record in summary.cues.where((r) => r.cue.kind.isIntake)) {
        expect(record.status, CueStatus.missed);
      }
    });

    test('two missed meals in a row raise one flag', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      sim.ride(const Duration(hours: 3), answer: (_) => null);

      // The 20:00 portion is replaced (missed) by the 30:00 sip check, the
      // 40:00 portion by the 45:00 one. That is two; the flag waits out the
      // five-minute nag floor and shows at 50:00. It is said once.
      expect(sim.transcript.where((l) => l.contains('missed_meals')), [
        '050:00 missed_meals',
      ]);
    });

    test('eating again clears the flag, so it can be raised again', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      sim.ride(
        const Duration(hours: 3),
        // The rider answers exactly one cue all ride: the one at the hour.
        answer: (cue) => cue.rideClock == const Duration(minutes: 60)
            ? CueResponse.done
            : null,
      );

      // After eating at 60:00 the portions at 80:00 and 100:00 are missed
      // (replaced at 90:00 and 105:00), so the flag returns at 110:00.
      expect(sim.transcript.where((l) => l.contains('missed_meals')), [
        '050:00 missed_meals',
        '110:00 missed_meals',
      ]);
    });

    test('a rider who never taps is still never asked past the caps', () {
      for (final highCarb in [false, true]) {
        final sim = Sim(
          setupFor(
            duration: const Duration(hours: 5),
            intensity: Intensity.hard,
            highCarb: highCarb,
            confirmation: CueConfirmation.tapRequired,
          ),
        );
        sim.ride(const Duration(hours: 5), answer: (_) => null);

        final ceiling = highCarb ? 90 : 60;
        for (final cue in sim.cues) {
          final from = cue.wall - const Duration(hours: 1);
          var carbs = 0.0;
          var fluid = 0.0;
          for (final other in sim.cues) {
            if (other.wall > from && other.wall <= cue.wall) {
              carbs += other.carbsG;
              fluid += other.fluidMl;
            }
          }
          expect(carbs, lessThanOrEqualTo(ceiling), reason: Sim.describe(cue));
          // An untested rider at 30 C is assumed to sweat 0.75 L/h, and is
          // never asked to drink more than that.
          expect(fluid, lessThanOrEqualTo(750), reason: Sim.describe(cue));
        }
      }
    });

    test('a tap on a cue that is no longer showing is ignored', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 2)));
      sim.ride(const Duration(minutes: 16), answer: (_) => null);
      final first = sim.cues.single;
      sim.ride(const Duration(minutes: 20), answer: (_) => null);

      expect(sim.engine.respond(first.id, CueResponse.skip), isEmpty);
      expect(sim.engine.cueLog.first.status, CueStatus.done);
    });
  });

  group('logging by hand', () {
    test('what the rider already drank is not asked for again', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 2)));
      sim.ride(const Duration(minutes: 10));
      sim.apply(sim.engine.logIntake(const ManualIntake(fluidMl: 150)));
      sim.ride(const Duration(minutes: 22));

      // No sip check at 15:00: the plan was already met.
      expect(sim.transcript, ['030:00 drink_and_eat 150ml x3 15g first']);
    });

    test('a big snack silences the eating cues it covers', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 2)));
      sim.ride(const Duration(minutes: 25));
      sim.apply(
        sim.engine.logIntake(const ManualIntake(carbsG: 60, foodId: 'turon')),
      );
      sim.ride(const Duration(minutes: 95));
      sim.apply(sim.engine.finish());

      expect(sim.cues.where((c) => c.kind.hasEat), isEmpty);
      expect(sim.engine.summary.carbsG, 60);
      expect(sim.engine.summary.intake.first.source, IntakeSource.cue);
      expect(
        sim.engine.summary.intake.where((r) => r.foodId == 'turon'),
        hasLength(1),
      );
    });

    test('nonsense amounts are dropped', () {
      final engine = RideEngine(setupFor(duration: const Duration(hours: 2)));
      expect(
        engine.logIntake(const ManualIntake(carbsG: double.nan, fluidMl: -200)),
        isEmpty,
      );
      expect(engine.summary.carbsG, 0);
      expect(engine.summary.fluidMl, 0);
    });
  });

  group('the catch-up card at a stop', () {
    test('asks only for what the cue on screen does not cover', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 2),
          bottleMl: 600,
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      // The rider ignores the 15:00 sip check and the 30:00 "drink and eat".
      sim.ride(const Duration(minutes: 40), answer: (_) => null);
      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '030:00 drink_and_eat 150ml x3 15g first',
      ]);

      // They stop. Thirty seconds later the card opens.
      sim.ride(const Duration(seconds: 30), kmh: 0);
      final card = sim.events.whereType<CatchUpOpened>().single.card;
      // 300 mL planned, none drunk, 150 mL of it is the cue still showing:
      // the card asks for the other 150. The 15 g is on the cue already.
      expect(card.items.map((i) => i.kind), [CatchUpKind.drink]);
      expect(card.items.single.fluidMl, 150);
      expect(card.items.single.sips, 3);

      sim.apply(sim.engine.completeCatchUp(CatchUpKind.drink));
      expect(sim.events.whereType<CatchUpClosed>(), hasLength(1));
      expect(sim.engine.view.catchUp, isNull);
      expect(sim.engine.view.bottleFraction, 0.75);
      final logged = sim.events.whereType<IntakeLogged>().single.record;
      expect(logged.source, IntakeSource.catchUp);
      expect(logged.fluidMl, 150);

      // The cue is still there to be confirmed; together they make the plan.
      final showing = sim.engine.view.activeCue!;
      sim.apply(sim.engine.respond(showing.id, CueResponse.done));
      expect(sim.engine.view.fluidLoggedMl, 300);
      expect(sim.engine.view.carbsLoggedG, 15);
      expect(sim.engine.view.fluidPlannedMl, 300);
    });

    test('offers a refill when the bottles are under half', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 2), bottleMl: 600),
      );
      sim.ride(const Duration(minutes: 50));
      expect(sim.engine.view.bottleFraction, 0.25);

      sim.ride(const Duration(minutes: 1), kmh: 0);
      final card = sim.events.whereType<CatchUpOpened>().single.card;
      expect(card.items.map((i) => i.kind), [CatchUpKind.refill]);

      sim.apply(sim.engine.completeCatchUp(CatchUpKind.refill));
      expect(sim.events.whereType<BottlesRefilled>(), hasLength(1));
      expect(sim.engine.view.bottleFraction, 1);
      expect(sim.engine.view.catchUp, isNull);
    });

    test('stays away when there is nothing to do', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 2)));
      sim.ride(const Duration(minutes: 50));
      sim.ride(const Duration(minutes: 4), kmh: 0);
      sim.ride(const Duration(minutes: 10));

      expect(sim.events.whereType<CatchUpOpened>(), isEmpty);
      // The clock stopped with the bike: 60 minutes of riding, 64 elapsed.
      expect(sim.engine.view.rideClock, const Duration(minutes: 60));
      expect(sim.engine.view.wall, const Duration(minutes: 64));
    });

    test('opens once per stop and closes when the rider rolls away', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 2), bottleMl: 600),
      );
      sim.ride(const Duration(minutes: 50));
      sim.ride(const Duration(minutes: 5), kmh: 0);
      expect(sim.events.whereType<CatchUpOpened>(), hasLength(1));
      expect(sim.engine.view.catchUp, isNotNull);

      sim.ride(const Duration(minutes: 1));
      expect(sim.events.whereType<CatchUpClosed>(), hasLength(1));
      expect(sim.engine.view.catchUp, isNull);
    });

    test('no cue talks over the card', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 2), bottleMl: 600),
      );
      sim.ride(const Duration(minutes: 50));
      final before = sim.cues.length;
      // A twenty-minute cafe stop with the card open and unanswered.
      sim.ride(const Duration(minutes: 20), kmh: 0);
      expect(sim.cues.length, before);
    });

    test('in the heat it says cool down, and a real stop resets shade', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 4), heat: hot36),
      );
      sim.ride(const Duration(minutes: 50));
      sim.ride(const Duration(minutes: 5), kmh: 0);
      final card = sim.events.whereType<CatchUpOpened>().single.card;
      expect(card.items.map((i) => i.kind), [CatchUpKind.coolDown]);
      sim.apply(sim.engine.completeCatchUp(CatchUpKind.coolDown));

      sim.ride(const Duration(minutes: 150));
      final shade = sim.cues.firstWhere((c) => c.kind == CueKind.shadeStop);
      // Without the stop the first shade cue lands at 85:00 (golden ride 6).
      // The five-minute stop at 50:00 was the shade stop, so the next one
      // is due 75 minutes of riding later.
      expect(
        shade.rideClock,
        greaterThanOrEqualTo(const Duration(minutes: 125)),
      );
    });
  });

  group('heat safety', () {
    test('cramps or dizziness: the card appears at once, whatever else', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 2)));
      sim.ride(const Duration(minutes: 15));
      expect(sim.transcript, ['015:00 drink 150ml x3']);

      // One minute later, on a fast descent, inside the nag floor.
      sim.ride(const Duration(minutes: 1), kmh: 50, grade: -0.07);
      expect(sim.engine.view.descentHold, isTrue);
      sim.apply(sim.engine.reportSymptom());

      final cue = sim.cues.last;
      expect(cue.kind, CueKind.coolDown);
      expect(cue.urgent, isTrue);
      expect(cue.priority, CuePriority.heat);
      expect(sim.engine.view.activeCue!.id, cue.id);

      sim.apply(sim.engine.finish());
      expect(sim.engine.summary.symptomReports, 1);
      expect(Review.of(sim.engine.summary).lesson, Lesson.heatSymptoms);
    });

    test('Extreme danger: the warning never leaves the screen', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 2),
          heat: const [HeatPoint(Duration.zero, 53)],
        ),
      );
      sim.ride(const Duration(minutes: 30));
      final view = sim.engine.view;
      expect(view.band, HeatBand.extremeDanger);
      expect(view.persistentHeatWarning, isTrue);
      expect(view.heatKnown, isTrue);
      expect(view.fluid.mlPerHour, 1000);
      expect(view.fluid.interval, const Duration(minutes: 10));
    });

    test('rising into Extreme danger interrupts with a warning', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          heat: const [
            HeatPoint(Duration.zero, 40),
            HeatPoint(Duration(minutes: 47), 53),
          ],
        ),
      );
      sim.ride(const Duration(minutes: 46));
      expect(sim.engine.view.persistentHeatWarning, isFalse);
      sim.ride(const Duration(minutes: 2));

      final warning = sim.cues.last;
      // 47:00 is two minutes after the 45:00 sip check: the nag floor does
      // not hold back a heat warning.
      expect(Sim.describe(warning), '047:00 heat_warning extreme_danger');
      expect(warning.urgent, isTrue);
      expect(sim.engine.view.persistentHeatWarning, isTrue);
      expect(sim.engine.summary.peakBand, HeatBand.extremeDanger);
    });

    test('with no forecast the ride is planned as an ordinary warm day', () {
      final view = RideEngine(
        setupFor(duration: const Duration(hours: 2)),
      ).view;
      expect(view.heatKnown, isFalse);
      expect(view.heatIndexC, 30);
      expect(view.band, HeatBand.caution);
    });
  });

  group('timekeeping', () {
    test('a ride that runs long keeps coaching', () {
      // Planned for one hour, ridden for two.
      final sim = Sim(setupFor(duration: const Duration(hours: 1)));
      sim.ride(const Duration(hours: 2));
      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '030:00 drink_and_eat 150ml x3 15g first',
        '045:00 drink 150ml x3',
        // 60:00 is the planned finish: nothing is asked on the doorstep.
        // Five minutes past it the engine accepts the ride is going on.
        '075:00 drink 150ml x3',
        '090:00 drink_and_eat 150ml x3 15g',
        '105:00 drink 150ml x3',
        // Two hours in the heat: electrolytes ride along with the drink.
        '120:00 drink_and_eat 150ml x3 15g +electrolytes',
      ]);
    });

    test('a clock that jumps backwards changes nothing', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 2)));
      sim.ride(const Duration(minutes: 20));
      final before = sim.engine.view;

      final events = sim.engine.tick(
        const RideTick(wall: Duration(minutes: 3), speedMps: 6),
      );
      expect(events, isEmpty);
      expect(sim.engine.view.rideClock, before.rideClock);
      expect(sim.engine.view.wall, before.wall);
      expect(sim.engine.view.distanceKm, before.distanceKm);
    });

    test('without GPS it is a timer at the planned pace', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 2), distanceKm: 50),
      );
      sim.ride(const Duration(minutes: 30), kmh: null);
      final view = sim.engine.view;
      expect(view.moving, isTrue);
      expect(view.rideClock, const Duration(minutes: 30));
      expect(view.distanceKm, closeTo(12.5, 1e-6));
      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '030:00 drink_and_eat 150ml x3 15g first',
      ]);
    });

    test('measured distance is used when the phone gives it', () {
      final engine = RideEngine(setupFor(duration: const Duration(hours: 2)));
      engine.tick(
        const RideTick(
          wall: Duration(seconds: 10),
          speedMps: 5,
          distanceDeltaM: 80,
        ),
      );
      expect(engine.view.distanceKm, closeTo(0.080, 1e-9));
    });

    test('after finish the engine is inert', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 2)));
      sim.ride(const Duration(minutes: 31));
      sim.apply(sim.engine.finish());
      final engine = sim.engine;

      expect(engine.view.finished, isTrue);
      expect(engine.finish(), isEmpty);
      expect(
        engine.tick(const RideTick(wall: Duration(hours: 1), speedMps: 6)),
        isEmpty,
      );
      expect(engine.logIntake(const ManualIntake(carbsG: 20)), isEmpty);
      expect(engine.reportSymptom(), isEmpty);
      expect(engine.refillBottles(), isEmpty);
      expect(engine.view.rideClock, const Duration(minutes: 31));
    });
  });

  group('the gauges', () {
    test('the tank drains with work and refills with food', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), intensity: Intensity.hard),
      );
      expect(sim.engine.view.tankFraction, 1);
      sim.ride(const Duration(minutes: 19), answer: (_) => null);
      final drained = sim.engine.view.tankFraction;
      expect(drained, lessThan(1));
      expect(drained, greaterThan(0.5));

      sim.apply(sim.engine.logIntake(const ManualIntake(carbsG: 30)));
      expect(sim.engine.view.tankFraction, greaterThan(drained));
      expect(sim.engine.view.tankFraction, lessThanOrEqualTo(1));
    });

    test('energy is a range, and grows with the ride', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(const Duration(minutes: 30), kmh: 25);
      final early = sim.engine.view.energy;
      sim.ride(const Duration(minutes: 60), kmh: 25);
      final later = sim.engine.view.energy;

      expect(early.lowKcal, lessThan(early.highKcal));
      expect(later.lowKcal, greaterThan(early.lowKcal));
      // 25 km/h on the flat is about 116 W for an 82 kg system: 626 kJ in
      // 90 minutes, shown as 450 to 800 kcal.
      expect(later.lowKcal, 450);
      expect(later.highKcal, 800);
    });

    test(
      'bottles are not tracked unless the rider says how much they carry',
      () {
        final sim = Sim(setupFor(duration: const Duration(hours: 2)));
        sim.ride(const Duration(minutes: 100));
        expect(sim.engine.view.bottleFraction, isNull);
        expect(sim.cues.where((c) => c.kind == CueKind.refill), isEmpty);
        expect(sim.engine.summary.ranDryAt, isNull);
      },
    );
  });
}
