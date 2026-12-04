// Golden rides.
//
// Each test rides the real engine through a fixed scenario and compares
// every cue it issued, in order, with a transcript written by hand from the
// rules in docs/blueprint.md. They are the engine's contract: if a change to
// the engine changes one of these transcripts, the change altered what a
// rider is told on the road, and the transcript must be re-derived by a
// person, not regenerated.
//
// Reading a line:  "060:00 drink_and_eat 150ml x3 15g +electrolytes"
//   ride clock, cue kind, fluid (and the spoken sip count), carbohydrate,
//   then flags.
//
// Unless a test says otherwise the rider is 70 kg, has not run a sweat test,
// rides at a steady 20 km/h with no forecast (so the engine assumes an
// ordinary warm day: the Caution band, 600 mL/h), carries no tracked
// bottles, and taps Done on every cue at once.

import 'package:fuel_engine/fuel_engine.dart';
import 'package:test/test.dart';

import 'support/sim.dart';

void main() {
  group('golden rides', () {
    test('1. the blueprint example: a 3 hour ride at 45 g/h', () {
      // "a 3 hour ride at 45 g/h must produce the first eat cue at minute
      // 20 and one every 20 minutes after it."
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      expect(sim.setup.carb.gramsPerHour, 45);
      sim.ride(const Duration(hours: 3));

      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '020:00 eat 15g first',
        '030:00 drink 150ml x3',
        '040:00 eat 15g',
        '045:00 drink 150ml x3',
        // Due together, so they merge.
        '060:00 drink_and_eat 150ml x3 15g',
        '075:00 drink 150ml x3',
        '080:00 eat 15g',
        '090:00 drink 150ml x3',
        '100:00 eat 15g',
        '105:00 drink 150ml x3',
        // Caution band: the electrolyte prompt arrives when the ride passes
        // two hours, riding along with the drink cue.
        '120:00 drink_and_eat 150ml x3 15g +electrolytes',
        '135:00 drink 150ml x3',
        '140:00 eat 15g',
        '150:00 drink 150ml x3',
        '160:00 eat 15g',
        '165:00 drink 150ml x3',
        // Nothing at 180: the ride is over.
      ]);

      final eats = sim.cues.where((c) => c.kind.hasEat).toList();
      expect(eats.first.rideClock, const Duration(minutes: 20));
      for (var i = 1; i < eats.length; i++) {
        expect(
          eats[i].rideClock - eats[i - 1].rideClock,
          const Duration(minutes: 20),
        );
      }
    });

    test('2. under an hour: water only, no eating cues', () {
      final sim = Sim(setupFor(duration: const Duration(minutes: 45)));
      expect(sim.setup.carb.gramsPerHour, 0);
      sim.ride(const Duration(minutes: 45));

      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '030:00 drink 150ml x3',
      ]);
    });

    test('3. ninety minutes: 30 g/h, one small portion every 30 minutes', () {
      final sim = Sim(setupFor(duration: const Duration(minutes: 90)));
      expect(sim.setup.carb.gramsPerHour, 30);
      sim.ride(const Duration(minutes: 90));

      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '030:00 drink_and_eat 150ml x3 15g first',
        '045:00 drink 150ml x3',
        '060:00 drink_and_eat 150ml x3 15g',
        '075:00 drink 150ml x3',
      ]);
    });

    test('4. four hours: 60 g/h, 20 g every 20 minutes', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 4)));
      expect(sim.setup.carb.gramsPerHour, 60);
      sim.ride(const Duration(hours: 4));

      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '020:00 eat 20g first',
        '030:00 drink 150ml x3',
        '040:00 eat 20g',
        '045:00 drink 150ml x3',
        '060:00 drink_and_eat 150ml x3 20g',
        '075:00 drink 150ml x3',
        '080:00 eat 20g',
        '090:00 drink 150ml x3',
        '100:00 eat 20g',
        '105:00 drink 150ml x3',
        '120:00 drink_and_eat 150ml x3 20g +electrolytes',
        '135:00 drink 150ml x3',
        '140:00 eat 20g',
        '150:00 drink 150ml x3',
        '160:00 eat 20g',
        '165:00 drink 150ml x3',
        '180:00 drink_and_eat 150ml x3 20g',
        '195:00 drink 150ml x3',
        '200:00 eat 20g',
        '210:00 drink 150ml x3',
        '220:00 eat 20g',
        '225:00 drink 150ml x3',
      ]);
    });

    test('5. gut-trained, hard, five hours: 90 g/h', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 5),
          intensity: Intensity.hard,
          highCarb: true,
        ),
      );
      expect(sim.setup.carb.gramsPerHour, 90);
      sim.ride(const Duration(hours: 5));

      final hourOne = sim.transcript.take(6).toList();
      expect(hourOne, [
        '015:00 drink 150ml x3',
        '020:00 eat 30g first',
        '030:00 drink 150ml x3',
        '040:00 eat 30g',
        '045:00 drink 150ml x3',
        '060:00 drink_and_eat 150ml x3 30g',
      ]);

      // Past four hours the rider is told once not to force plain water. It
      // waits its turn behind the cue that was due at 240.
      expect(sim.transcript.where((l) => l.contains('24')).toList(), [
        '240:00 drink_and_eat 150ml x3 30g +electrolytes',
        '245:00 plain_water',
      ]);

      final eaten = sim.cues.fold<double>(0, (sum, c) => sum + c.carbsG);
      // 20, 40 ... 280: fourteen portions of 30 g.
      expect(eaten, 14 * 30);
    });

    test('6. Extreme caution: more to drink, electrolytes from the first '
        'hour, shade stops', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          heat: const [HeatPoint(Duration.zero, 36)],
        ),
      );
      // Up one step from the normal 600 mL/h.
      expect(sim.engine.view.fluid.mlPerHour, 750);
      sim.ride(const Duration(hours: 3));

      expect(sim.transcript, [
        '015:00 drink 188ml x4',
        '020:00 eat 15g first',
        '030:00 drink 188ml x4',
        '040:00 eat 15g',
        '045:00 drink 188ml x4',
        '060:00 drink_and_eat 188ml x4 15g +electrolytes',
        '075:00 drink 188ml x4',
        '080:00 eat 15g',
        // Due at 75, but information waits for drink and eat to go first.
        '085:00 shade_stop',
        '090:00 drink 188ml x4',
        '100:00 eat 15g',
        '105:00 drink 188ml x4',
        '120:00 drink_and_eat 188ml x4 15g +electrolytes',
        '135:00 drink 188ml x4',
        '140:00 eat 15g',
        '150:00 drink 188ml x4',
        // The second shade stop, 75 minutes after the first fell due.
        '155:00 shade_stop',
        '160:00 eat 15g',
        '165:00 drink 188ml x4',
      ]);
    });

    test('7. Danger from the start: sip checks every 10 minutes', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 2),
          heat: const [HeatPoint(Duration.zero, 43)],
        ),
      );
      expect(sim.engine.view.fluid.mlPerHour, 900);
      sim.ride(const Duration(hours: 2));

      expect(sim.transcript, [
        '010:00 drink 150ml x3',
        '020:00 drink 150ml x3',
        '030:00 drink_and_eat 150ml x3 15g first',
        '040:00 drink 150ml x3',
        '050:00 drink 150ml x3',
        // In Danger the shade stop outranks drink and eat.
        '060:00 shade_stop danger',
        '065:00 drink_and_eat 150ml x3 15g +electrolytes',
        '070:00 drink 150ml x3',
        '080:00 drink 150ml x3',
        '090:00 drink_and_eat 150ml x3 15g',
        '100:00 drink 150ml x3',
        '110:00 drink 150ml x3',
      ]);
    });

    test('8. the heat band rises to Danger mid-ride', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(minutes: 150),
          heat: const [
            HeatPoint(Duration.zero, 36),
            HeatPoint(Duration(minutes: 60), 43),
          ],
        ),
      );
      sim.ride(const Duration(minutes: 150));

      expect(sim.transcript, [
        '015:00 drink 188ml x4',
        '020:00 eat 15g first',
        '030:00 drink 188ml x4',
        '040:00 eat 15g',
        '045:00 drink 188ml x4',
        // "It is very hot. Slow down, find shade in the next 10 minutes."
        '060:00 heat_warning danger',
        '065:00 drink_and_eat 150ml x3 15g +electrolytes',
        // From here the rhythm is the Danger one: every 10 minutes.
        '070:00 drink 150ml x3',
        '075:00 shade_stop danger',
        '080:00 drink_and_eat 150ml x3 15g',
        '090:00 drink 150ml x3',
        '100:00 drink_and_eat 150ml x3 15g',
        '110:00 drink 150ml x3',
        // The safety cap at work. The 60:00 sip check was pushed to 65:00
        // by the heat warning, which squeezes seven drink cues into the
        // hour ending here. Seven times 150 mL would be 1050 mL, so the last
        // one is cut to keep the rolling hour at the 1000 mL ceiling.
        '120:00 drink_and_eat 100ml x2 15g +electrolytes',
        '130:00 drink 150ml x3',
        '135:00 shade_stop danger',
        '140:00 drink_and_eat 150ml x3 15g',
      ]);
    });

    test('9. cues are held on a descent and released on the flat', () {
      final sim = Sim(setupFor(duration: const Duration(minutes: 150)));
      sim.ride(const Duration(minutes: 14));
      // Three fast minutes downhill, straight through the 15:00 sip check.
      sim.ride(const Duration(minutes: 3) - sim.step, kmh: 45, grade: -0.06);
      expect(sim.cues, isEmpty);
      expect(sim.engine.view.descentHold, isTrue);
      sim.ride(const Duration(minutes: 20));

      expect(sim.transcript.take(3).toList(), [
        // Released the moment the road levelled out.
        '017:00 drink 150ml x3',
        // The 20:00 eating cue then has to respect the five minute floor.
        '022:00 eat 15g first',
        '030:00 drink 150ml x3',
      ]);
    });

    test('10. a skipped cue returns once, then is let go', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(
        const Duration(minutes: 45),
        answer: (cue) => cue.kind == CueKind.eat && cue.rideClock.inMinutes < 30
            ? CueResponse.skip
            : CueResponse.done,
      );

      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '020:00 eat 15g first',
        // Skipped at 20, back once at 25.
        '025:00 eat 15g returned',
        '030:00 drink 150ml x3',
        // Skipped again, so it did not come back a second time. The next
        // portion is a little larger to start making up the gap.
        '040:00 eat 22.5g',
        '045:00 drink 150ml x3',
      ]);

      final statuses = [
        for (final r in sim.engine.cueLog)
          if (r.cue.kind == CueKind.eat) r.status,
      ];
      expect(statuses, [CueStatus.skipped, CueStatus.skipped, CueStatus.done]);
      // Both showings belong to one instruction.
      expect(sim.cues[2].slotId, sim.cues[1].slotId);
    });

    test('11. Later brings the cue back after five minutes', () {
      var asked = 0;
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(
        const Duration(minutes: 40),
        answer: (cue) {
          if (cue.kind == CueKind.drink && cue.rideClock.inMinutes == 30) {
            asked++;
            return CueResponse.later;
          }
          return CueResponse.done;
        },
      );

      expect(asked, 1);
      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '020:00 eat 15g first',
        '030:00 drink 150ml x3',
        '035:00 drink 150ml x3 again',
        '040:00 eat 15g',
      ]);
    });

    test('12. bottles: the refill warning at 20%, then "empty"', () {
      final sim = Sim(
        setupFor(duration: const Duration(hours: 3), bottleMl: 600),
      );
      // The rider taps Done on everything except the refill cues: Done on
      // "bottles empty, stop and refill" means "I refilled", and this rider
      // has not found a store yet.
      sim.ride(
        const Duration(minutes: 91),
        answer: (cue) => cue.kind == CueKind.refill ? null : CueResponse.done,
      );

      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '020:00 eat 15g first',
        '030:00 drink 150ml x3',
        '040:00 eat 15g',
        '045:00 drink 150ml x3',
        // The fourth 150 mL empties a 600 mL bottle.
        '060:00 drink_and_eat 150ml x3 15g',
        '065:00 refill',
        // Nothing left to sip: the drink cue becomes a refill reminder.
        '075:00 refill empty',
        '080:00 eat 15g',
        '090:00 refill empty',
      ]);
      expect(sim.engine.view.bottleFraction, 0);
      expect(sim.engine.summary.ranDryAt, const Duration(minutes: 60));
      // 60 km planned, 21.67 km ridden by 65:00.
      expect(sim.cues[6].remainingKm, closeTo(38.3, 0.1));
    });

    test('13. the phone suspends the app: one cue, not a backlog', () {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(const Duration(minutes: 10));
      // Twenty-two minutes of silence, across the 15, 20 and 30 minute cues.
      sim.wall += const Duration(minutes: 22);
      sim.tick();
      sim.ride(const Duration(minutes: 15));

      expect(sim.transcript, [
        '032:00 drink_and_eat 150ml x3 15g first',
        '037:00 watchdog',
        '042:00 eat 15g',
        '047:00 drink 150ml x3',
      ]);
      expect(sim.engine.summary.stalls, 1);
    });

    test('14. a climb ahead pulls the next portion onto the flat', () {
      // Flat for 20.1 km, then 5 km at 6%.
      final route = RouteProfile(const [
        RoutePoint(0, 10),
        RoutePoint(20.1, 10),
        RoutePoint(25.1, 310),
        RoutePoint(50, 310),
      ]);
      expect(route.climbs, hasLength(1));
      final sim = Sim(
        setupFor(duration: const Duration(minutes: 150), route: route),
      );
      sim.ride(const Duration(minutes: 100));

      expect(sim.transcript, [
        '015:00 drink 150ml x3',
        '020:00 eat 15g first',
        '030:00 drink 150ml x3',
        '040:00 eat 15g',
        '045:00 drink 150ml x3',
        // 18.17 km: the climb starts in under 2 km.
        '054:30 eat 15g climbAhead',
        // The 60:00 portion was the one brought forward, so only a drink.
        '060:00 drink 150ml x3',
        '075:00 drink 150ml x3',
        '080:00 eat 15g',
        '090:00 drink 150ml x3',
        '100:00 eat 15g',
      ]);
    });

    test('15. a low tank brings each next portion forward', () {
      // Two hard hours at 32 km/h burn far more than 45 g/h puts back.
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 2),
          distanceKm: 64,
          intensity: Intensity.hard,
        ),
      );
      expect(sim.setup.carb.gramsPerHour, 45);
      sim.ride(const Duration(hours: 2), kmh: 32);

      final eats = [
        for (final cue in sim.cues)
          if (cue.kind.hasEat)
            '${Sim.clock(cue.rideClock)} ${Sim.grams(cue.carbsG)}g '
                '${cue.eatReason!.name}',
      ];
      expect(eats, [
        '020:00 15g first',
        '040:00 15g scheduled',
        '060:00 15g scheduled',
        // The tank is now projected to hit its floor within half an hour,
        // so the 80:00 portion comes as soon as the five minute floor
        // allows...
        '065:00 15g tankLow',
        // ...and while it stays low, each following portion is taken one
        // slot early: 100:00's at 80:00, 120:00's at 100:00.
        '080:00 15g tankLow',
        '100:00 15g tankLow',
      ]);
      // Early, never extra: 90 g over two hours is the 45 g/h plan exactly,
      // and no rolling hour went over the 60 g ceiling.
      expect(sim.engine.summary.carbsG, 90);
      expect(sim.engine.view.tankFraction, lessThan(0.3));
    });

    test('16. packed food: portions in halves that add up to the plan', () {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          pantry: const [
            PackedFood(id: 'banana', carbsPerPortionG: 23, quantity: 3),
          ],
        ),
      );
      sim.ride(const Duration(hours: 3));

      final eats = [
        for (final line in sim.transcript)
          if (line.contains('g')) line.replaceAll(' 150ml x3', ''),
      ];
      expect(eats, [
        // "First bite. Half a banana now."
        '020:00 eat 11.5g [0.5 banana] first',
        // Half a banana is under the 15 g plan, so the next is a whole one.
        '040:00 eat 23g [1.0 banana]',
        '060:00 drink_and_eat 11.5g [0.5 banana]',
        '080:00 eat 11.5g [0.5 banana]',
        // Only half a banana left.
        '100:00 eat 11.5g [0.5 banana]',
        // Out of bananas: the cue falls back to grams.
        '120:00 drink_and_eat 21g +electrolytes',
        '140:00 eat 15g',
        '160:00 eat 15g',
      ]);
      // Whatever the mix, the hour never goes over the plan's total.
      expect(sim.engine.summary.carbsG, 120);
    });
  });
}
