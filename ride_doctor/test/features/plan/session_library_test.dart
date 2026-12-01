import 'package:flutter_test/flutter_test.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/domain/session_library.dart';
import 'package:ride_doctor/features/race_prep/domain/race_event.dart';

int totalSeconds(PlannedSession s) =>
    s.steps.fold(0, (sum, step) => sum + step.totalSeconds);

SessionStep mainSet(PlannedSession s) =>
    s.steps.firstWhere((step) => step.kind == StepKind.intervals);

void main() {
  test('every session adds up to its minutes exactly', () {
    for (final type in SessionType.values) {
      if (type == SessionType.rest || type == SessionType.race) continue;
      final bounds = typeBounds(type);
      for (var m = bounds.min; m <= bounds.max && m <= 180; m += 5) {
        for (var step = 0; step <= 3; step++) {
          final s = buildSession(type, m, shape: SessionShape(step: step));
          expect(totalSeconds(s), m * 60, reason: '$type $m step $step');
          expect(s.peakEffort, lessThanOrEqualTo(maxPlannedEffort));
        }
      }
    }
  });

  test('tempo at each step', () {
    expect(
      mainSet(
        buildSession(SessionType.tempo, 60, shape: const SessionShape(step: 0)),
      ).repeats,
      2,
    );
    final step3 = mainSet(
      buildSession(SessionType.tempo, 90, shape: const SessionShape(step: 3)),
    );
    expect(step3.seconds, 1200);
    expect(step3.restSeconds, 300);
    expect(step3.effort, const EffortRange(4, 5));
  });

  test('a dose that does not fit loses reps, never below 2', () {
    // Hill repeats step 3 (6 x 4 min, 4 min back down) need 44 min; in a
    // 45-minute session there are 20 minutes of room: 3 x 4 min fits.
    final hills = mainSet(
      buildSession(
        SessionType.hillRepeats,
        45,
        shape: const SessionShape(step: 3),
      ),
    );
    expect(hills.repeats, 3);
    // Accelerations step 2 (2 sets) drop to 1 set first.
    final sprints = mainSet(
      buildSession(
        SessionType.raceAccelerations,
        45,
        shape: const SessionShape(step: 3),
      ),
    );
    expect(sprints.sets, 2); // 2 x 8 x 15 s fits in 20 minutes
  });

  test('heat at extreme caution: one rep fewer and a minute more rest', () {
    final normal = mainSet(
      buildSession(
        SessionType.hillRepeats,
        90,
        shape: const SessionShape(step: 2),
      ),
    );
    final hot = mainSet(
      buildSession(
        SessionType.hillRepeats,
        90,
        shape: const SessionShape(
          step: 2,
          oneRepFewer: true,
          extraRestSeconds: 60,
        ),
      ),
    );
    expect(hot.repeats, normal.repeats - 1);
    expect(hot.restSeconds, normal.restSeconds + 60);
  });

  test('the heat takes a rep off what fits, not off the dose', () {
    // At 65 minutes the step-3 dose (6 x 4 min) is already cut to 5 to fit.
    // Taken off the dose first, the heat would cost nothing.
    SessionStep hills({required bool hot}) => mainSet(
      buildSession(
        SessionType.hillRepeats,
        65,
        shape: SessionShape(
          step: 3,
          oneRepFewer: hot,
          extraRestSeconds: hot ? 60 : 0,
        ),
      ),
    );
    final hot = hills(hot: true);
    final normal = hills(hot: false);
    expect(hot.repeats, lessThan(normal.repeats));
    expect(hot.restSeconds, normal.restSeconds + 60);

    // The sharpener's fixed set is trimmed too.
    SessionStep sprints({required bool hot}) => mainSet(
      buildSession(
        SessionType.sharpener,
        45,
        shape: SessionShape(
          raceType: RaceType.criterium,
          oneRepFewer: hot,
          extraRestSeconds: hot ? 60 : 0,
        ),
      ),
    );
    expect(sprints(hot: false).repeats, 4);
    expect(sprints(hot: true).repeats, 3);
    expect(
      sprints(hot: true).restSeconds,
      sprints(hot: false).restSeconds + 60,
    );
  });

  test('a sharpener is labelled by the set it has', () {
    PlannedSession sharpener(RaceType race) => buildSession(
      SessionType.sharpener,
      45,
      shape: SessionShape(
        raceType: race,
        canUseHeartRate: true,
        canUsePower: true,
      ),
    );
    // Time trial: 2 x 6 minutes at 6. Not "effort 6-8, power level 6".
    final timeTrial = sharpener(RaceType.timeTrial);
    expect(timeTrial.effort.toString(), '6');
    expect(timeTrial.powerLevel, 4);
    expect(timeTrial.heartRateZone, 4);
    // Criterium: sprints at 8 and 2-minute efforts at 6. The targets
    // follow the longer work.
    final criterium = sharpener(RaceType.criterium);
    expect(criterium.effort.toString(), '6-8');
    expect(criterium.powerLevel, 4);
  });

  test('the first taper week halves the reps', () {
    final s = mainSet(
      buildSession(
        SessionType.threshold,
        75,
        shape: const SessionShape(step: 2, halveReps: true),
      ),
    );
    expect(s.repeats, 2);
  });

  test('the readiness hold caps every effort at 4 and removes strides', () {
    final skills = buildSession(
      SessionType.skills,
      60,
      shape: const SessionShape(maxEffort: 4, stridesAllowed: false),
    );
    expect(skills.steps.where((s) => s.kind == StepKind.strides), isEmpty);
    expect(skills.peakEffort, lessThanOrEqualTo(4));
    final tempo = buildSession(
      SessionType.tempo,
      60,
      shape: const SessionShape(maxEffort: 4),
    );
    expect(tempo.effort, const EffortRange(4, 4));
  });

  test('skills: drills, then strides at 6-7 with 2 minutes between', () {
    final s = buildSession(SessionType.skills, 75);
    final strides = s.steps.singleWhere((x) => x.kind == StepKind.strides);
    expect(strides.repeats, 6);
    expect(strides.seconds, 8);
    expect(strides.effort, const EffortRange(6, 7));
    expect(s.steps.any((x) => x.kind == StepKind.drills), isTrue);
    expect(
      buildSession(
        SessionType.skills,
        60,
        shape: const SessionShape(step: 0),
      ).steps.singleWhere((x) => x.kind == StepKind.strides).repeats,
      4,
    );
  });

  test('openers and sharpeners follow the race type', () {
    final tt = buildSession(
      SessionType.openers,
      35,
      shape: const SessionShape(raceType: RaceType.timeTrial),
    );
    expect(mainSet(tt).seconds, 120);
    final crit = buildSession(
      SessionType.sharpener,
      45,
      shape: const SessionShape(raceType: RaceType.criterium),
    );
    expect(crit.steps.where((s) => s.kind == StepKind.intervals), hasLength(2));
  });

  test(
    'heart rate only with a sensor and for efforts of 2 minutes or more',
    () {
      final easy = buildSession(
        SessionType.easyEndurance,
        60,
        shape: const SessionShape(canUseHeartRate: true),
      );
      expect(easy.heartRateZone, 2);
      final sprints = buildSession(
        SessionType.raceAccelerations,
        60,
        shape: const SessionShape(canUseHeartRate: true, canUsePower: true),
      );
      expect(sprints.heartRateZone, isNull); // 15-second efforts
      expect(sprints.powerLevel, 6);
      final noSensor = buildSession(SessionType.easyEndurance, 60);
      expect(noSensor.heartRateZone, isNull);
      expect(noSensor.powerLevel, isNull);
    },
  );

  test('zone mappings', () {
    expect(
      [for (var e = 1; e <= 8; e++) zoneForEffort(e)],
      [1, 1, 2, 3, 3, 4, 5, null],
    );
    expect(
      [for (var e = 1; e <= 9; e++) powerLevelForEffort(e)],
      [1, 1, 2, 3, 3, 4, 5, 6, 6],
    );
  });

  test('the race has no structure of its own: the timeline covers it', () {
    final race = buildSession(SessionType.race, 60);
    expect(race.steps, isEmpty);
    expect(race.sessionClass, SessionClass.hard);
  });

  test('EffortRange and SessionStep describe themselves', () {
    expect(const EffortRange(4, 5).toString(), '4-5');
    expect(const EffortRange(6, 6).toString(), '6');
    final step = mainSet(buildSession(SessionType.tempo, 60));
    expect(step.toString(), contains('intervals'));
    expect(step, mainSet(buildSession(SessionType.tempo, 60)));
  });
}
