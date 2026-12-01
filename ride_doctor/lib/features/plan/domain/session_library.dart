import 'package:meta/meta.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/race_prep/domain/race_event.dart';

/// docs/PLAN.md section 4. The structures and doses are our own coaching
/// conventions, to be reviewed by a qualified coach before release.

/// The main effort of each session type.
EffortRange baseEffort(SessionType type) => switch (type) {
  SessionType.rest => const EffortRange(0, 0),
  SessionType.recoverySpin => const EffortRange(1, 2),
  SessionType.easyEndurance ||
  SessionType.longRide ||
  SessionType.skills ||
  SessionType.openers => const EffortRange(2, 3),
  SessionType.tempo => const EffortRange(4, 5),
  SessionType.threshold => const EffortRange(6, 6),
  SessionType.hillRepeats => const EffortRange(7, 7),
  SessionType.raceAccelerations => const EffortRange(8, 8),
  SessionType.sharpener => const EffortRange(6, 8),
  SessionType.race => const EffortRange(0, 10),
};

/// Highest planned effort outside a race (docs/PLAN.md section 9, rule 5).
const maxPlannedEffort = 8;

/// Minutes each type may last.
({int min, int max}) typeBounds(SessionType type) => switch (type) {
  SessionType.rest => (min: 0, max: 0),
  SessionType.recoverySpin => (min: 20, max: 45),
  SessionType.easyEndurance => (min: 30, max: 120),
  SessionType.longRide => (min: 60, max: 300),
  SessionType.skills => (min: 40, max: 75),
  SessionType.tempo ||
  SessionType.threshold ||
  SessionType.hillRepeats => (min: 45, max: 90),
  SessionType.raceAccelerations => (min: 45, max: 75),
  SessionType.sharpener => (min: 40, max: 60),
  SessionType.openers => (min: 30, max: 40),
  SessionType.race => (min: 0, max: 24 * 60),
};

/// Repeats x seconds, with rest, at each dose step 0-3.
@immutable
final class Dose {
  const new(this.reps, this.seconds, {this.sets = 1});

  final int reps;
  final int seconds;
  final int sets;
}

Dose doseFor(SessionType type, int step) {
  final s = step.clamp(0, 3);
  return switch (type) {
    SessionType.tempo => const [
      Dose(2, 600),
      Dose(2, 720),
      Dose(2, 900),
      Dose(2, 1200),
    ][s],
    SessionType.threshold => const [
      Dose(3, 360),
      Dose(3, 480),
      Dose(3, 600),
      Dose(2, 900),
    ][s],
    SessionType.hillRepeats => const [
      Dose(4, 180),
      Dose(5, 180),
      Dose(5, 240),
      Dose(6, 240),
    ][s],
    SessionType.raceAccelerations => const [
      Dose(6, 15),
      Dose(8, 15),
      Dose(6, 15, sets: 2),
      Dose(8, 15, sets: 2),
    ][s],
    _ => const Dose(0, 0),
  };
}

/// Rest between reps, in seconds.
int restFor(SessionType type, int repSeconds) => switch (type) {
  SessionType.tempo => 300,
  SessionType.threshold => repSeconds ~/ 2 < 180 ? 180 : repSeconds ~/ 2,
  SessionType.hillRepeats => repSeconds,
  SessionType.raceAccelerations => 45,
  _ => 120,
};

int stridesFor(int step) => step == 0 ? 4 : 6;

/// How a session is to be shaped beyond its type and length.
@immutable
final class SessionShape {
  const new({
    this.step = 1,
    this.maxEffort = maxPlannedEffort,
    this.stridesAllowed = true,
    this.oneRepFewer = false,
    this.extraRestSeconds = 0,
    this.halveReps = false,
    this.indoor = false,
    this.raceType,
    this.canUseHeartRate = false,
    this.canUsePower = false,
  });

  final int step;

  /// Readiness hold: 4.
  final int maxEffort;
  final bool stridesAllowed;

  /// Heat at extreme caution.
  final bool oneRepFewer;
  final int extraRestSeconds;

  /// First taper week.
  final bool halveReps;
  final bool indoor;

  /// The race the session prepares for, or the latest raced: picks the
  /// sharpener's and openers' sets.
  final RaceType? raceType;
  final bool canUseHeartRate;
  final bool canUsePower;
}

/// A session of [type] lasting [minutes].
PlannedSession buildSession(
  SessionType type,
  int minutes, {
  SessionShape shape = const SessionShape(),
}) {
  final cap = shape.maxEffort;
  EffortRange capped(EffortRange e) => e.capped(cap);
  if (type == SessionType.race) {
    return PlannedSession(
      type: type,
      minutes: minutes,
      effort: baseEffort(type),
      steps: const [],
    );
  }

  final warmUpMinutes = switch (type) {
    SessionType.recoverySpin => 5,
    SessionType.easyEndurance || SessionType.openers => 10,
    _ => 15,
  };
  final coolDownMinutes = switch (type) {
    SessionType.recoverySpin ||
    SessionType.easyEndurance ||
    SessionType.longRide ||
    SessionType.openers => 5,
    _ => 10,
  };
  final easy = capped(const EffortRange(2, 3));
  final main = <SessionStep>[];

  switch (type) {
    case SessionType.tempo ||
        SessionType.threshold ||
        SessionType.hillRepeats ||
        SessionType.raceAccelerations:
      main.addAll(
        _fittedIntervals(
          type,
          minutes - warmUpMinutes - coolDownMinutes,
          shape,
        ),
      );
    case SessionType.skills:
      // Drills first (at least 5 minutes, at most 30); strides only where
      // they fit, never fewer than 2.
      final room = (minutes - warmUpMinutes - coolDownMinutes) * 60;
      var strides = shape.stridesAllowed ? stridesFor(shape.step) : 0;
      int stridesSeconds(int n) => n == 0 ? 0 : n * 8 + (n - 1) * 120;
      while (strides > 2 && room - stridesSeconds(strides) < 300) {
        strides -= 1;
      }
      if (strides > 0 && room - stridesSeconds(strides) < 300) strides = 0;
      final drills = ((room - stridesSeconds(strides)) ~/ 60).clamp(5, 30);
      main.add(
        SessionStep(kind: StepKind.drills, seconds: drills * 60, effort: easy),
      );
      if (strides > 0) {
        main.add(
          SessionStep(
            kind: StepKind.strides,
            seconds: 8,
            repeats: strides,
            restSeconds: 120,
            effort: capped(const EffortRange(6, 7)),
          ),
        );
      }
    case SessionType.sharpener:
      main.addAll(_heatTrimmed(_sharpenerSet(shape.raceType, capped), shape));
    case SessionType.openers:
      if (shape.stridesAllowed) {
        main.addAll(_openersSet(shape.raceType, capped));
      }
    case SessionType.recoverySpin ||
        SessionType.easyEndurance ||
        SessionType.longRide ||
        SessionType.rest ||
        SessionType.race:
      break;
  }

  _trimToFit(main, (minutes - warmUpMinutes - coolDownMinutes) * 60);
  final mainSeconds = main.fold(0, (sum, step) => sum + step.totalSeconds);
  final fillSeconds =
      minutes * 60 - (warmUpMinutes + coolDownMinutes) * 60 - mainSeconds;
  final steadyEffort = switch (type) {
    SessionType.recoverySpin => capped(const EffortRange(1, 2)),
    _ => easy,
  };
  final steps = [
    if (type != SessionType.rest)
      SessionStep(
        kind: StepKind.warmUp,
        seconds: warmUpMinutes * 60,
        effort: capped(const EffortRange(1, 2)),
      ),
    ...main,
    if (fillSeconds > 0)
      SessionStep(
        kind: StepKind.steady,
        seconds: fillSeconds,
        effort: steadyEffort,
      ),
    if (type != SessionType.rest)
      SessionStep(
        kind: StepKind.coolDown,
        seconds: coolDownMinutes * 60,
        effort: capped(const EffortRange(1, 2)),
      ),
  ];

  // The sharpener's set depends on the race, from 15 s sprints at 8 to
  // 6-minute efforts at 6: its effort and targets are read from the set it
  // actually has, not from the type's widest range.
  final sharpenerSet = type == SessionType.sharpener && main.isNotEmpty;
  final longest = main.isEmpty
      ? null
      : main.reduce((a, b) => a.seconds >= b.seconds ? a : b);
  final effort = sharpenerSet
      ? EffortRange(
          main.map((s) => s.effort.low).reduce((a, b) => a < b ? a : b),
          main.map((s) => s.effort.high).reduce((a, b) => a > b ? a : b),
        )
      : capped(baseEffort(type));
  final targetEffort = sharpenerSet ? longest!.effort.high : effort.high;
  // Heart rate lags short efforts: only for main work of 2 minutes or more
  // (docs/PLAN.md 4, targets).
  final longestWork = longest?.seconds ?? minutes * 60;
  return PlannedSession(
    type: type,
    minutes: minutes,
    effort: effort,
    steps: steps,
    indoor: shape.indoor,
    heartRateZone: shape.canUseHeartRate && longestWork >= 120
        ? zoneForEffort(targetEffort)
        : null,
    powerLevel: shape.canUsePower ? powerLevelForEffort(targetEffort) : null,
  );
}

/// The heat's trim on a fixed set (docs/PLAN.md 7.3): one rep fewer where
/// there are more than 2, and longer rests.
List<SessionStep> _heatTrimmed(List<SessionStep> steps, SessionShape shape) {
  if (!shape.oneRepFewer && shape.extraRestSeconds == 0) return steps;
  return [
    for (final step in steps)
      SessionStep(
        kind: step.kind,
        seconds: step.seconds,
        effort: step.effort,
        repeats: shape.oneRepFewer && step.repeats > 2
            ? step.repeats - 1
            : step.repeats,
        restSeconds: step.restSeconds + shape.extraRestSeconds,
        sets: step.sets,
        restBetweenSetsSeconds: step.restBetweenSetsSeconds,
      ),
  ];
}

/// Heart-rate zone (5-zone systems) for a main effort; null above 7, where
/// efforts are too short for heart rate (docs/PLAN.md 4).
int? zoneForEffort(int effort) => switch (effort) {
  <= 2 => 1,
  3 => 2,
  4 || 5 => 3,
  6 => 4,
  7 => 5,
  _ => null,
};

/// Coggan power level for a main effort.
int powerLevelForEffort(int effort) => switch (effort) {
  <= 2 => 1,
  3 => 2,
  4 || 5 => 3,
  6 => 4,
  7 => 5,
  _ => 6,
};

/// The type's intervals at the shape's dose, trimmed until they fit in
/// [roomMinutes]: one set fewer, then fewer reps (never under 2), then the
/// shorter reps of a lower step, then shorter reps still - so a session is
/// never longer than its minutes.
List<SessionStep> _fittedIntervals(
  SessionType type,
  int roomMinutes,
  SessionShape shape,
) {
  final room = roomMinutes * 60;
  const betweenSets = 300;
  for (var step = shape.step.clamp(0, 3); step >= 0; step--) {
    final dose = doseFor(type, step);
    var reps = dose.reps;
    var sets = dose.sets;
    if (shape.halveReps) reps = (reps / 2).ceil();
    if (reps < 2) reps = 2;
    final seconds = dose.seconds;
    final rest = restFor(type, seconds) + shape.extraRestSeconds;
    int total(int r, int s) =>
        s * (r * seconds + (r - 1) * rest) + (s - 1) * betweenSets;
    while (total(reps, sets) > room && (sets > 1 || reps > 2)) {
      if (sets > 1) {
        sets -= 1;
      } else {
        reps -= 1;
      }
    }
    if (total(reps, sets) <= room) {
      // The heat's "one rep fewer" comes off what fits. Taken off the dose
      // first, a session already trimmed to its minutes would lose nothing.
      if (shape.oneRepFewer && reps > 2) reps -= 1;
      return [_intervals(type, seconds, reps, rest, sets, shape)];
    }
  }
  // Even 2 of the shortest reps do not fit: shorten them, to whole 30 s.
  final rest = restFor(type, doseFor(type, 0).seconds) + shape.extraRestSeconds;
  final fitted = ((room - rest) ~/ 2) ~/ 30 * 30;
  final seconds = fitted < 30 ? 30 : fitted;
  final fittedRest = room - 2 * seconds;
  return [
    _intervals(
      type,
      seconds,
      2,
      fittedRest < 0 ? 0 : (fittedRest < rest ? fittedRest : rest),
      1,
      shape,
    ),
  ];
}

/// Fewer repeats of the last steps (then fewer steps) until [steps] fit in
/// [room] seconds. Only fixed sets (sharpener, openers) can need this.
void _trimToFit(List<SessionStep> steps, int room) {
  int total() => steps.fold(0, (sum, step) => sum + step.totalSeconds);
  while (steps.isNotEmpty && total() > room) {
    final last = steps.last;
    if (last.repeats > 1) {
      steps[steps.length - 1] = SessionStep(
        kind: last.kind,
        seconds: last.seconds,
        effort: last.effort,
        repeats: last.repeats - 1,
        restSeconds: last.restSeconds,
        sets: last.sets,
        restBetweenSetsSeconds: last.restBetweenSetsSeconds,
      );
    } else {
      steps.removeLast();
    }
  }
}

SessionStep _intervals(
  SessionType type,
  int seconds,
  int reps,
  int rest,
  int sets,
  SessionShape shape,
) => SessionStep(
  kind: StepKind.intervals,
  seconds: seconds,
  repeats: reps,
  restSeconds: rest,
  sets: sets,
  restBetweenSetsSeconds: sets > 1 ? 300 : 0,
  effort: baseEffort(type).capped(shape.maxEffort),
);

List<SessionStep> _sharpenerSet(
  RaceType? race,
  EffortRange Function(EffortRange) capped,
) => switch (race ?? RaceType.criterium) {
  RaceType.criterium => [
    SessionStep(
      kind: StepKind.intervals,
      seconds: 15,
      repeats: 4,
      restSeconds: 45,
      effort: capped(const EffortRange(8, 8)),
    ),
    SessionStep(
      kind: StepKind.intervals,
      seconds: 120,
      repeats: 2,
      restSeconds: 180,
      effort: capped(const EffortRange(6, 6)),
    ),
  ],
  RaceType.roadRace => [
    SessionStep(
      kind: StepKind.intervals,
      seconds: 180,
      repeats: 3,
      restSeconds: 180,
      effort: capped(const EffortRange(6, 7)),
    ),
  ],
  RaceType.timeTrial => [
    SessionStep(
      kind: StepKind.intervals,
      seconds: 360,
      repeats: 2,
      restSeconds: 240,
      effort: capped(const EffortRange(6, 6)),
    ),
  ],
  RaceType.gravel => [
    SessionStep(
      kind: StepKind.intervals,
      seconds: 180,
      repeats: 3,
      restSeconds: 180,
      effort: capped(const EffortRange(6, 6)),
    ),
  ],
  RaceType.mtbXc => [
    SessionStep(
      kind: StepKind.intervals,
      seconds: 60,
      repeats: 4,
      restSeconds: 120,
      effort: capped(const EffortRange(7, 7)),
    ),
  ],
};

List<SessionStep> _openersSet(
  RaceType? race,
  EffortRange Function(EffortRange) capped,
) => race == RaceType.timeTrial
    ? [
        SessionStep(
          kind: StepKind.intervals,
          seconds: 120,
          repeats: 2,
          restSeconds: 120,
          effort: capped(const EffortRange(6, 7)),
        ),
      ]
    : [
        SessionStep(
          kind: StepKind.intervals,
          seconds: 30,
          repeats: 3,
          restSeconds: 120,
          effort: capped(const EffortRange(7, 7)),
        ),
        SessionStep(
          kind: StepKind.strides,
          seconds: 10,
          repeats: 2,
          restSeconds: 120,
          effort: capped(const EffortRange(8, 8)),
        ),
      ];
