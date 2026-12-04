import 'dart:convert';

import 'package:fuel_engine/fuel_engine.dart';
import 'package:test/test.dart';

import 'support/sim.dart';

/// What happens to the parts of a cue that leaves the screen without being
/// done: the electrolyte line a sip check carries, and an eating portion
/// that comes back after Later.
void main() {
  group('the electrolyte line of a sip check that is put off', () {
    // Extreme caution all ride: electrolytes every hour, carried by the next
    // sip check. The 60:00 cue is "drink and eat" with the line on it.
    const hot36 = [HeatPoint(Duration.zero, 36)];
    RideSetup hot() =>
        setupFor(duration: const Duration(hours: 3), heat: hot36);

    /// Rides to 60:00 tapping Done, and returns the cue showing then.
    Cue rideToTheElectrolyteCue(Sim sim) {
      sim.ride(
        const Duration(minutes: 60),
        answer: (cue) => cue.rideClock < const Duration(minutes: 60)
            ? CueResponse.done
            : null,
      );
      final cue = sim.engine.view.activeCue!;
      expect(
        Sim.describe(cue),
        '060:00 drink_and_eat 188ml x4 15g +electrolytes',
      );
      return cue;
    }

    /// Every cue after [after] up to the next scheduled electrolyte time.
    List<String> before120(Sim sim, Duration after) => [
      for (final cue in sim.cues)
        if (cue.rideClock > after &&
            cue.rideClock < const Duration(minutes: 120))
          Sim.describe(cue),
    ];

    test('Later brings it back with the drink', () {
      final sim = Sim(hot());
      final cue = rideToTheElectrolyteCue(sim);
      sim.apply(sim.engine.respond(cue.id, CueResponse.later));
      sim.ride(const Duration(minutes: 10));
      expect(before120(sim, const Duration(minutes: 60)), [
        '065:00 drink_and_eat 188ml x4 15g +electrolytes again',
      ]);
      // Done on the return: the line is not repeated before the next hour.
      sim.ride(const Duration(minutes: 50));
      expect(
        before120(
          sim,
          const Duration(minutes: 65),
        ).where((l) => l.contains('+electrolytes')),
        isEmpty,
      );
    });

    test('a first Skip brings it back with the drink', () {
      final sim = Sim(hot());
      final cue = rideToTheElectrolyteCue(sim);
      sim.apply(sim.engine.respond(cue.id, CueResponse.skip));
      sim.ride(const Duration(minutes: 6));
      expect(before120(sim, const Duration(minutes: 60)), [
        '065:00 drink_and_eat 188ml x4 15g +electrolytes returned',
      ]);
    });

    test('a cool-down that cuts in brings it back with the drink', () {
      final sim = Sim(hot());
      rideToTheElectrolyteCue(sim);
      sim.ride(const Duration(minutes: 1), answer: (_) => null);
      sim.apply(sim.engine.reportSymptom());
      sim.ride(const Duration(minutes: 6));
      expect(before120(sim, const Duration(minutes: 60)), [
        '061:00 cool_down extreme_caution',
        '066:00 drink_and_eat 188ml x4 15g +electrolytes again',
      ]);
    });

    test('a cool-down that cuts in, then a stop: the card says it', () {
      final sim = Sim(hot());
      rideToTheElectrolyteCue(sim);
      sim.ride(const Duration(minutes: 1), answer: (_) => null);
      sim.apply(sim.engine.reportSymptom());
      sim.ride(const Duration(minutes: 2), kmh: 0, answer: (_) => null);
      final card = sim.engine.view.catchUp!;
      expect(card.items.map((i) => i.kind), contains(CatchUpKind.electrolytes));
    });

    test('a ride restored while the line is on its way back keeps it', () {
      final setup = hot();
      final sim = Sim(setup);
      final cue = rideToTheElectrolyteCue(sim);
      sim.apply(sim.engine.respond(cue.id, CueResponse.later));
      sim.ride(const Duration(minutes: 2));

      final json =
          jsonDecode(jsonEncode(sim.engine.toJson())) as Map<String, Object?>;
      sim.engine = RideEngine.restore(setup, json);
      expect(jsonEncode(sim.engine.toJson()), jsonEncode(json));
      sim.ride(const Duration(minutes: 4));
      expect(before120(sim, const Duration(minutes: 60)), [
        '065:00 drink_and_eat 188ml x4 15g +electrolytes again',
      ]);
    });
  });

  group('an eating portion put off, then eaten by hand', () {
    // The 40:00 portion is put off at 40:30 (back at 45:30), and the rider
    // eats a banana by hand at 41:00, so it is no longer owed. From 60:00
    // they skip every eating cue: one real missed meal (60:00 and its
    // return), never two.
    List<String> ride({required bool descentAt45}) {
      final sim = Sim(setupFor(duration: const Duration(hours: 3)));
      sim.ride(
        const Duration(minutes: 40),
        answer: (cue) => cue.rideClock < const Duration(minutes: 40)
            ? CueResponse.done
            : null,
      );
      expect(Sim.describe(sim.engine.view.activeCue!), '040:00 eat 15g');
      sim.ride(const Duration(seconds: 30), answer: (_) => null);
      sim.apply(
        sim.engine.respond(sim.engine.view.activeCue!.id, CueResponse.later),
      );
      sim.ride(const Duration(seconds: 30), answer: (_) => null);
      sim.apply(sim.engine.logIntake(const ManualIntake(carbsG: 23)));

      CueResponse rider(Cue cue) =>
          cue.kind.hasEat && cue.rideClock >= const Duration(minutes: 60)
          ? CueResponse.skip
          : CueResponse.done;
      sim.ride(const Duration(minutes: 3), answer: rider);
      if (descentAt45) {
        // A descent holds the 45:00 sip check until the returning portion
        // (due 45:30) has joined it.
        sim.ride(
          const Duration(minutes: 3),
          kmh: 35,
          grade: -0.08,
          answer: rider,
        );
      } else {
        sim.ride(const Duration(minutes: 3), answer: rider);
      }
      sim.ride(const Duration(minutes: 30), answer: rider);
      return sim.transcript;
    }

    test('is not a missed meal, descent or not', () {
      final plain = ride(descentAt45: false);
      final held = ride(descentAt45: true);
      expect(plain.where((l) => l.contains('missed_meals')), isEmpty);
      expect(held.where((l) => l.contains('missed_meals')), isEmpty);
      // The descent only moved the sip check; nothing else changed.
      expect(held.where((l) => !l.startsWith('04')), [
        for (final l in plain)
          if (!l.startsWith('04')) l,
      ]);
    });
  });

  group('an eating portion put off, then left no room under the cap', () {
    // Tap mode. The rider leaves every eating cue to 60:00 alone, so what
    // those cues asked for fills the hour's cap; they put off the 80:00
    // portion and eat 30 g by hand. The portion is still owed when it comes
    // back, but the cap has no room for it: it ends not done, and counts
    // once, whether it comes back alone (Later at 80:30, back at 85:30) or
    // beside the fresh 90:00 sip check (Later at 85:00, back at 90:00).
    ({int streak, List<String> after80}) ride({required Duration laterAt}) {
      final sim = Sim(
        setupFor(
          duration: const Duration(hours: 3),
          confirmation: CueConfirmation.tapRequired,
        ),
      );
      CueResponse? rider(Cue cue) =>
          cue.kind.hasEat && cue.rideClock <= const Duration(minutes: 80)
          ? null
          : CueResponse.done;
      sim.ride(const Duration(minutes: 80, seconds: 30), answer: rider);
      final portion = sim.engine.view.activeCue!;
      expect(Sim.describe(portion), '080:00 eat 15g');
      sim.apply(sim.engine.logIntake(const ManualIntake(carbsG: 30)));
      sim.ride(laterAt - sim.wall, answer: rider);
      sim.apply(sim.engine.respond(portion.id, CueResponse.later));
      sim.ride(const Duration(minutes: 96) - sim.wall, answer: rider);
      return (
        streak: sim.engine.toJson()['missStreak']! as int,
        after80: [
          for (final cue in sim.cues)
            if (cue.rideClock > const Duration(minutes: 80)) Sim.describe(cue),
        ],
      );
    }

    test('counts the same, alone or beside a sip check', () {
      final alone = ride(laterAt: const Duration(minutes: 80, seconds: 30));
      final beside = ride(laterAt: const Duration(minutes: 85));
      expect(alone.after80, ['090:00 drink 150ml x3']);
      expect(beside.after80, ['090:00 drink 150ml x3']);
      expect(alone.streak, 1);
      expect(beside.streak, 1);
    });
  });
}
