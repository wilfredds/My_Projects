import 'dart:convert';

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

    test('a notice the card does not carry is not held behind it', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      // Two missed meals by 45:00; the flag waits out the nag floor.
      sim.ride(const Duration(minutes: 46), answer: (_) => null);
      expect(sim.transcript.where((l) => l.contains('missed_meals')), isEmpty);

      // A long stop. The card asks for food and water, but it does not
      // say "you have missed two meals", so that is still said, at a stop.
      sim.ride(const Duration(minutes: 10), kmh: 0, answer: (_) => null);
      final card = sim.events.whereType<CatchUpOpened>().single.card;
      expect(
        card.items.map((i) => i.kind),
        containsAll([CatchUpKind.drink, CatchUpKind.eat]),
      );
      final flag = sim.cues.singleWhere((c) => c.kind == CueKind.missedMeals);
      expect(flag.wall, const Duration(minutes: 50));
      expect(sim.engine.view.catchUp, isNotNull, reason: 'still stopped');
      // Nothing the card already asks for is said on top of it.
      expect(sim.cues.where((c) => c.wall > const Duration(minutes: 46)), [
        flag,
      ]);
    });

    test('a drink held behind the card is not asked again once done', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 2)));
      sim.ride(const Duration(minutes: 44));
      expect(sim.transcript.last, startsWith('030:00 drink_and_eat'));
      // The 45:00 sip check falls on a descent and is held...
      sim.ride(const Duration(minutes: 2), kmh: 35, grade: -0.08);
      expect(sim.cues.length, 2);
      // ...then the rider stops at the bottom. The card carries the drink.
      sim.ride(const Duration(minutes: 2), kmh: 0);
      final card = sim.engine.view.catchUp!;
      expect(card.items.map((i) => i.kind), [CatchUpKind.drink]);
      expect(sim.cues.length, 2, reason: 'the card says it; no cue on top');

      sim.apply(sim.engine.completeCatchUp(CatchUpKind.drink));
      sim.ride(const Duration(minutes: 10));
      // Rolling away does not bring the same drink back as a cue.
      expect(sim.cues.length, 2);
      expect(sim.engine.view.fluidLoggedMl, sim.engine.view.fluidPlannedMl);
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

  group('refilling', () {
    test('Done on the "bottles empty" cue refills the bottles', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), bottleMl: 600),
      );
      sim.ride(const Duration(hours: 3));
      final empty = sim.cues.firstWhere((c) => c.bottleEmpty);

      // Replay up to that cue to read the gauge just after Done.
      final replay = Sim(sim.setup);
      double? bottleAfterDone;
      replay.ride(
        empty.wall + const Duration(seconds: 30),
        answer: (cue) {
          if (cue.id == empty.id) {
            replay.apply(replay.engine.respond(cue.id, CueResponse.done));
            bottleAfterDone = replay.engine.view.bottleFraction;
            return null;
          }
          return CueResponse.done;
        },
      );
      expect(bottleAfterDone, 1);
      expect(replay.events.whereType<BottlesRefilled>(), hasLength(1));

      // "Stop and refill" answered Done means the rider stopped and
      // refilled, so the next sip check is a sip check again.
      final next = sim.cues
          .skip(sim.cues.indexOf(empty) + 1)
          .firstWhere((c) => c.kind.hasDrink || c.kind == CueKind.refill);
      expect(next.kind.hasDrink, isTrue, reason: Sim.describe(next));
      expect(next.fluidMl, greaterThan(0));
      // Drinks keep coming for the whole ride, not just the first hour.
      expect(
        sim.cues.where(
          (c) => c.kind.hasDrink && c.rideClock > const Duration(hours: 2),
        ),
        isNotEmpty,
      );
      expect(
        sim.events.whereType<BottlesRefilled>(),
        hasLength(sim.cues.where((c) => c.bottleEmpty).length),
      );
    });

    test('Done on the "nearly out, refill at the next store" cue is only '
        'a got-it', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), bottleMl: 600),
      );
      sim.ride(const Duration(minutes: 66));
      final low = sim.cues.lastWhere((c) => c.kind == CueKind.refill);
      expect(low.bottleEmpty, isFalse);
      expect(sim.engine.cueLog.last.status, CueStatus.done);

      // The rider has been told to refill later, not said they did: the
      // gauge keeps what is really left.
      expect(sim.events.whereType<BottlesRefilled>(), isEmpty);
      expect(sim.engine.view.bottleFraction, lessThan(1));
      sim.ride(const Duration(minutes: 10));
      expect(Sim.describe(sim.cues.last), '075:00 refill empty');
    });

    test('a refill cue nobody answered changes nothing in the bottles', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), bottleMl: 600),
      );
      sim.ride(
        const Duration(hours: 2),
        answer: (cue) => cue.kind == CueKind.refill ? null : CueResponse.done,
      );
      expect(sim.cues.where((c) => c.kind == CueKind.refill), isNotEmpty);
      expect(sim.events.whereType<BottlesRefilled>(), isEmpty);
      expect(sim.engine.view.bottleFraction, 0);
    });

    test('at a stop the card\'s refill line stands in for "bottles empty"', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), bottleMl: 600),
      );
      // The bottle runs dry at 60:00; the 65:00 reminder is left alone.
      sim.ride(
        const Duration(minutes: 72),
        answer: (cue) => cue.kind == CueKind.refill ? null : CueResponse.done,
      );
      // A cool-down at 72:00 holds the next cue until 77:00.
      sim.apply(sim.engine.reportSymptom());
      sim.apply(
        sim.engine.respond(sim.engine.view.activeCue!.id, CueResponse.done),
      );
      sim.ride(const Duration(minutes: 3));
      // The 75:00 sip check is half covered by a drink bought on the road,
      // too little for the card's drink line; then the rider stops.
      sim.apply(sim.engine.logIntake(const ManualIntake(fluidMl: 75)));
      final issued = sim.cues.length;
      sim.ride(const Duration(minutes: 4), kmh: 0, answer: (_) => null);
      final card = sim.engine.view.catchUp!.items.map((i) => i.kind);
      expect(card, [CatchUpKind.refill]);
      // Past 77:00 the sip check would only say "refill", which the card
      // already says.
      expect(sim.cues.skip(issued).map(Sim.describe), isEmpty);

      // Riding on without refilling, the reminder is said after all.
      sim.ride(const Duration(seconds: 30), answer: (_) => null);
      expect(sim.cues.skip(issued).map(Sim.describe), ['075:30 refill empty']);
    });

    test('the Refilled button closes the refill cue on screen once', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), bottleMl: 600),
      );
      sim.ride(
        const Duration(minutes: 66),
        answer: (cue) => cue.kind == CueKind.refill ? null : CueResponse.done,
      );
      expect(sim.engine.view.activeCue?.kind, CueKind.refill);

      final events = sim.engine.refillBottles();
      sim.apply(events);
      expect(events.whereType<BottlesRefilled>(), hasLength(1));
      expect(events.whereType<CueClosed>().single.status, CueStatus.done);
      expect(sim.engine.view.activeCue, isNull);
      expect(sim.engine.view.bottleFraction, 1);
    });
  });

  group('missed meals', () {
    test('no "missed two" warning right after eating a returned portion', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(
        const Duration(minutes: 70),
        // Skip the eat cues at 20:00, its return at 25:00 and 40:00; tap
        // Done on everything else, including 45:00, where the returning
        // portion rides along with the sip check.
        answer: (cue) =>
            cue.kind == CueKind.eat &&
                cue.rideClock <= const Duration(minutes: 40)
            ? CueResponse.skip
            : CueResponse.done,
      );
      final at45 = sim.cues.firstWhere(
        (c) => c.rideClock == const Duration(minutes: 45),
      );
      expect(at45.kind, CueKind.drinkAndEat);
      expect(sim.transcript.where((l) => l.contains('missed_meals')), isEmpty);
    });

    test('eating by hand cancels a warning that has not gone out yet', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      CueResponse? drinksOnly(Cue cue) =>
          cue.kind == CueKind.drink ? CueResponse.done : null;
      sim.ride(const Duration(minutes: 46), answer: drinksOnly);
      sim.apply(sim.engine.logIntake(const ManualIntake(carbsG: 25)));
      sim.ride(const Duration(minutes: 15), answer: drinksOnly);

      expect(sim.transcript.where((l) => l.contains('missed_meals')), isEmpty);
    });
  });

  group('Later and Skip', () {
    test('a skipped cue comes back once, even inside a merged cue', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(
        const Duration(minutes: 40),
        answer: (cue) =>
            cue.kind.hasDrink && cue.rideClock < const Duration(minutes: 30)
            ? CueResponse.skip
            : CueResponse.done,
      );
      // The 15:00 sip check is skipped, comes back once inside the 20:00
      // "drink and eat", and that skip ends it. Only the eating part, shown
      // for the first time at 20:00, gets its one return.
      expect(sim.transcript.take(3), [
        '015:00 drink 150ml x3',
        '020:00 drink_and_eat 150ml x3 15g first',
        '025:00 eat 15g returned',
      ]);
    });

    test('which parts already came back survives a restart', () {
      final setup = setupFor(duration: const Duration(hours: 3));
      final sim = Sim(setup);
      sim.ride(
        const Duration(minutes: 20, seconds: 30),
        answer: (cue) => cue.rideClock == const Duration(minutes: 15)
            ? CueResponse.skip
            : null,
      );
      final showing = sim.engine.view.activeCue!;
      expect(showing.kind, CueKind.drinkAndEat);

      final json =
          jsonDecode(jsonEncode(sim.engine.toJson())) as Map<String, Object?>;
      sim.engine = RideEngine.restore(setup, json);
      sim.apply(sim.engine.respond(showing.id, CueResponse.skip));
      sim.ride(const Duration(minutes: 6));
      expect(Sim.describe(sim.cues.last), '025:30 eat 15g returned');
    });

    test('Later brings the cue back five minutes after the tap', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      sim.ride(const Duration(minutes: 24, seconds: 30), answer: (_) => null);
      final eat = sim.engine.view.activeCue!;
      expect(Sim.describe(eat), '020:00 eat 15g first');
      sim.apply(sim.engine.respond(eat.id, CueResponse.later));

      sim.ride(const Duration(minutes: 10), answer: (_) => null);
      final back = sim.cues.firstWhere(
        (c) => c.slotId == eat.slotId && c != eat,
      );
      expect(
        back.rideClock,
        greaterThanOrEqualTo(const Duration(minutes: 29, seconds: 30)),
      );
    });

    test('Later on a cue that already came back lets it go', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(
        const Duration(minutes: 40),
        answer: (cue) {
          if (cue.rideClock == const Duration(minutes: 20)) {
            return CueResponse.skip;
          }
          if (cue.returned) return CueResponse.later;
          return CueResponse.done;
        },
      );
      final returned = sim.cues.where((c) => c.returned).toList();
      expect(returned.map(Sim.describe), ['025:00 eat 15g returned']);
      expect(
        sim.engine.cueLog[sim.cues.indexOf(returned.single)].status,
        CueStatus.skipped,
      );
      // Nothing from that slot is shown again.
      expect(
        sim.cues.where((c) => c.slotId == returned.single.slotId),
        hasLength(2),
      );
    });

    test('safety notices cannot be skipped or put off', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 2)));
      sim.ride(const Duration(minutes: 10));
      sim.apply(sim.engine.reportSymptom());
      final coolDown = sim.engine.view.activeCue!;
      expect(coolDown.kind, CueKind.coolDown);

      expect(sim.engine.respond(coolDown.id, CueResponse.skip), isEmpty);
      expect(sim.engine.respond(coolDown.id, CueResponse.later), isEmpty);
      expect(sim.engine.view.activeCue?.id, coolDown.id);

      final done = sim.engine.respond(coolDown.id, CueResponse.done);
      expect(done.whereType<CueClosed>().single.status, CueStatus.done);
    });
  });

  group('an urgent cue interrupting', () {
    const heatJump = [
      HeatPoint(Duration.zero, 36),
      HeatPoint(Duration(minutes: 20, seconds: 30), 43),
    ];

    test('puts the eating cue off instead of counting it as eaten', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), heat: heatJump),
      );
      sim.ride(const Duration(minutes: 40), answer: (_) => null);

      final eat = sim.cues.firstWhere((c) => c.kind.hasEat);
      expect(eat.rideClock, const Duration(minutes: 20));
      final warning = sim.cues.firstWhere((c) => c.kind == CueKind.heatWarning);
      expect(warning.rideClock, const Duration(minutes: 20, seconds: 30));

      final eatenThen = sim.events.whereType<IntakeLogged>().where(
        (e) => e.record.wall == warning.wall && e.record.carbsG > 0,
      );
      expect(eatenThen, isEmpty);
      expect(
        sim.engine.cueLog.firstWhere((r) => r.cue.id == eat.id).status,
        CueStatus.later,
      );
      expect(
        sim.cues.where(
          (c) =>
              c.slotId == eat.slotId && c.kind.hasEat && c.wall > warning.wall,
        ),
        isNotEmpty,
      );
    });

    test('in tap mode the interrupted cue is not marked missed', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          heat: heatJump,
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      sim.ride(const Duration(minutes: 21), answer: (_) => null);
      final eat = sim.cues.firstWhere((c) => c.kind.hasEat);
      final record = sim.engine.cueLog.firstWhere((r) => r.cue.id == eat.id);
      expect(record.status, CueStatus.later);

      // The warning is answered; the eating cue comes back after it and is
      // eaten.
      sim.apply(
        sim.engine.respond(sim.engine.view.activeCue!.id, CueResponse.done),
      );
      sim.ride(const Duration(minutes: 10));
      expect(
        sim.cues.where((c) => c.slotId == eat.slotId && c.id != eat.id),
        hasLength(1),
      );
      expect(sim.engine.view.carbsLoggedG, greaterThan(0));
    });
    test('a part that already came back stays spent when put off', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      // The 15:00 sip check is skipped; it comes back once inside the 20:00
      // "drink and eat", which a cool-down cuts into at 20:30.
      sim.ride(
        const Duration(minutes: 20, seconds: 30),
        answer: (cue) => cue.rideClock == const Duration(minutes: 15)
            ? CueResponse.skip
            : null,
      );
      final merged = sim.engine.view.activeCue!;
      expect(Sim.describe(merged), '020:00 drink_and_eat 150ml x3 15g first');
      sim.apply(sim.engine.reportSymptom());
      sim.apply(
        sim.engine.respond(sim.engine.view.activeCue!.id, CueResponse.done),
      );
      sim.ride(const Duration(minutes: 5), answer: (_) => null);
      final back = sim.cues.last;
      expect(back.slotId, merged.slotId);
      expect(back.kind, CueKind.drinkAndEat);

      // Skipping it ends the drink, which has had its one return; only the
      // eating part, put off but never skipped, comes back once more.
      sim.apply(sim.engine.respond(back.id, CueResponse.skip));
      final returns = (sim.engine.toJson()['returns']! as List)
          .cast<Map<String, Object?>>();
      expect(returns.map((r) => (r['part'], r['returned'])), [('eat', true)]);
    });

    test('a fresh part put off with a spent one can still be put off', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      // The 40:00 portion is skipped and comes back inside the 45:00 sip
      // check, which a cool-down cuts into at 45:30.
      sim.ride(
        const Duration(minutes: 45, seconds: 30),
        answer: (cue) {
          if (cue.rideClock == const Duration(minutes: 40)) {
            return CueResponse.skip;
          }
          if (cue.rideClock == const Duration(minutes: 45)) return null;
          return CueResponse.done;
        },
      );
      final merged = sim.engine.view.activeCue!;
      expect(Sim.describe(merged), '045:00 drink_and_eat 150ml x3 15g');
      sim.apply(sim.engine.reportSymptom());
      sim.apply(
        sim.engine.respond(sim.engine.view.activeCue!.id, CueResponse.done),
      );
      sim.ride(const Duration(minutes: 5), answer: (_) => null);
      final back = sim.cues.last;
      expect(back.slotId, merged.slotId);
      // The drink has never come back, so the cue is not a last call and
      // Later is a real Later for it...
      expect(back.returned, isFalse);
      sim.apply(sim.engine.respond(back.id, CueResponse.later));
      expect(sim.engine.cueLog.last.status, CueStatus.later);

      // ...while the portion, already returned once, is not offered again.
      sim.ride(const Duration(minutes: 6), answer: (_) => null);
      final again = sim.cues.where(
        (c) => c.slotId == merged.slotId && c.rideClock > back.rideClock,
      );
      expect(again.map(Sim.describe), ['055:30 drink 150ml x3 again']);
    });
  });

  group('GPS glitches', () {
    test('an impossible speed is treated as no speed', () {
      final setup = setupFor(duration: const Duration(hours: 3));
      final sim = Sim(setup, step: const Duration(seconds: 1));
      sim.ride(const Duration(minutes: 30), answer: (_) => null);
      final before = sim.engine.view.tankFraction;
      final workBefore = sim.engine.summary.workKJ;

      sim.wall += const Duration(seconds: 1);
      sim.tick(kmh: 100 * 3.6, answer: (_) => null);

      final view = sim.engine.view;
      expect(view.descentHold, isFalse);
      final oneSecondKJ = setup.plannedPowerW / 1000;
      expect(
        sim.engine.summary.workKJ - workBefore,
        closeTo(oneSecondKJ, 1e-9),
      );
      final oneSecondTank =
          Energy.carbsBurnedG(oneSecondKJ, setup.intensity) /
          Energy.tankCapacityG(setup.riderMassKg);
      expect(
        before - view.tankFraction,
        lessThanOrEqualTo(oneSecondTank + 1e-9),
      );
    });

    test('a bad speed on a steep road keeps the descent hold', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3)),
        step: const Duration(seconds: 1),
      );
      sim.ride(const Duration(minutes: 10), answer: (_) => null);
      expect(sim.engine.view.descentHold, isFalse);

      sim.wall += const Duration(seconds: 1);
      sim.tick(kmh: 100 * 3.6, grade: -0.08, answer: (_) => null);
      expect(sim.engine.view.descentHold, isTrue);
    });

    test('a bad speed in the middle of a fast descent keeps the hold', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3)),
        step: const Duration(seconds: 1),
      );
      sim.ride(const Duration(minutes: 14), answer: (_) => null);
      // Fast enough to hold on speed alone, on a gentle slope.
      sim.ride(
        const Duration(seconds: 50),
        kmh: 60,
        grade: -0.02,
        answer: (_) => null,
      );
      expect(sim.engine.view.descentHold, isTrue);

      // The 15:00 sip check falls due during a run of bad fixes; it still
      // waits for the descent to end.
      final issuedBefore = sim.cues.length;
      sim.ride(
        const Duration(seconds: 15),
        kmh: 120 * 3.6,
        grade: -0.02,
        answer: (_) => null,
      );
      expect(sim.engine.view.descentHold, isTrue);
      expect(sim.cues, hasLength(issuedBefore));
    });
  });

  group('food from the pocket', () {
    const twoBananas = [
      PackedFood(id: 'banana', carbsPerPortionG: 23, quantity: 2),
    ];

    test('food logged by hand from the pocket is not offered again', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), pantry: twoBananas),
      );
      sim.ride(const Duration(minutes: 5));
      for (var i = 0; i < 2; i++) {
        sim.apply(
          sim.engine.logIntake(
            const ManualIntake(carbsG: 23, foodId: 'banana', fromPocket: true),
          ),
        );
      }
      sim.ride(const Duration(minutes: 175));
      expect(sim.cues.where((c) => c.kind.hasEat), isNotEmpty);
      expect(sim.cues.where((c) => c.food?.foodId == 'banana'), isEmpty);
    });

    test('food bought on the road leaves the pocket alone', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), pantry: twoBananas),
      );
      sim.ride(const Duration(minutes: 5));
      for (var i = 0; i < 2; i++) {
        sim.apply(
          sim.engine.logIntake(
            const ManualIntake(carbsG: 23, foodId: 'banana'),
          ),
        );
      }
      sim.ride(const Duration(minutes: 175));
      expect(sim.cues.where((c) => c.food?.foodId == 'banana'), isNotEmpty);
    });
  });
}
