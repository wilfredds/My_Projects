import 'package:meta/meta.dart';
import 'package:ride_doctor/core/science/explained.dart';
import 'package:ride_doctor/core/science/training_load.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/weather/domain/ride_window.dart';

/// How hard a day is, weakest first. Rules only ever lower it.
enum SessionClass { rest, recovery, easy, moderate, hard }

/// The session library (docs/PLAN.md section 4).
enum SessionType {
  rest(SessionClass.rest),
  recoverySpin(SessionClass.recovery),
  easyEndurance(SessionClass.easy),
  longRide(SessionClass.easy),
  skills(SessionClass.easy),
  tempo(SessionClass.moderate),
  threshold(SessionClass.hard),
  hillRepeats(SessionClass.hard),
  raceAccelerations(SessionClass.hard),
  sharpener(SessionClass.hard),
  openers(SessionClass.easy),
  race(SessionClass.hard);

  new(this.sessionClass);

  final SessionClass sessionClass;

  bool get isQuality =>
      sessionClass == SessionClass.moderate ||
      sessionClass == SessionClass.hard;
}

/// An effort range on the 0-10 scale.
@immutable
final class EffortRange {
  const new(this.low, this.high) : assert(low <= high, 'low > high');

  final int low;
  final int high;

  EffortRange capped(int max) =>
      EffortRange(low > max ? max : low, high > max ? max : high);

  @override
  bool operator ==(Object other) =>
      other is EffortRange && other.low == low && other.high == high;

  @override
  int get hashCode => Object.hash(low, high);

  @override
  String toString() => low == high ? '$low' : '$low-$high';
}

enum StepKind {
  warmUp,

  /// Repeated efforts: [SessionStep.repeats] x [SessionStep.seconds], with
  /// [SessionStep.restSeconds] easy between.
  intervals,

  /// Short fast efforts inside an easy ride.
  strides,

  /// Skills practice at low speed.
  drills,
  steady,
  coolDown,
}

/// One part of a session.
@immutable
final class SessionStep {
  const new({
    required this.kind,
    required this.seconds,
    required this.effort,
    this.repeats = 1,
    this.restSeconds = 0,
    this.sets = 1,
    this.restBetweenSetsSeconds = 0,
  });

  final StepKind kind;

  /// Length of one effort (or of the whole step when [repeats] is 1).
  final int seconds;
  final EffortRange effort;
  final int repeats;
  final int restSeconds;
  final int sets;
  final int restBetweenSetsSeconds;

  int get totalSeconds {
    final perSet = repeats * seconds + (repeats - 1) * restSeconds;
    return sets * perSet + (sets - 1) * restBetweenSetsSeconds;
  }

  @override
  bool operator ==(Object other) =>
      other is SessionStep &&
      other.kind == kind &&
      other.seconds == seconds &&
      other.effort == effort &&
      other.repeats == repeats &&
      other.restSeconds == restSeconds &&
      other.sets == sets &&
      other.restBetweenSetsSeconds == restBetweenSetsSeconds;

  @override
  int get hashCode => Object.hash(
    kind,
    seconds,
    effort,
    repeats,
    restSeconds,
    sets,
    restBetweenSetsSeconds,
  );

  @override
  String toString() =>
      '${kind.name} ${sets > 1 ? '$sets x ' : ''}'
      '${repeats > 1 ? '$repeats x ' : ''}${seconds}s @$effort';
}

@immutable
final class PlannedSession {
  const new({
    required this.type,
    required this.minutes,
    required this.effort,
    required this.steps,
    this.indoor = false,
    this.heartRateZone,
    this.powerLevel,
  });

  final SessionType type;
  final int minutes;

  /// The target for the main part. The final ceiling whatever else is shown.
  final EffortRange effort;
  final List<SessionStep> steps;
  final bool indoor;

  /// Shown only when the rider can measure it (docs/PLAN.md 4, targets):
  /// a zone of the rider's own heart-rate zones, a Coggan power level. The
  /// screen turns them into bpm and watts with their confidence.
  final int? heartRateZone;
  final int? powerLevel;

  SessionClass get sessionClass => type.sessionClass;

  /// The hardest effort anywhere in the session.
  int get peakEffort => steps.fold(
    effort.high,
    (peak, step) => step.effort.high > peak ? step.effort.high : peak,
  );
}

enum Routine { none, mobility, shortStrength, strength }

/// Why a day is the way it is - one entry per rule that changed it, or
/// that explains it. The first one in [PlanDay.reasons] is the headline.
enum PlanReason {
  medicalStop,
  medicalCleared,
  painStop,
  ill,
  returnAfterIllness,
  painYesterday,
  painRecurring,
  painFreeFirst,
  coldYesterday,
  readinessHold,
  raceDay,
  raceAdvice,
  afterRace,
  raceWeek,
  taper,
  twoRacesClose,
  stormAllDay,
  heatExtremeDanger,
  heatDanger,
  bigWeek,
  poorSleep,
  twoPoorNights,
  verySore,
  harderThanPlanned,
  hardYesterday,
  qualityDone,
  heatExtremeCaution,
  notAcclimatised,
  rainLikely,
  windowMoved,
  noWindowLeft,
  noForecast,
  staleForecast,
  madeEasier,
  skipped,
  moved,
  moveIgnored,
  returning,
  settleIn,
  recoveryWeek,
}

/// Advice attached to a session (docs/PLAN.md section 4, notes).
enum SessionNote {
  heatWarningSigns,
  drink,
  electrolytes,
  fuel,
  uv,
  uvExtra,
  wetRoads,
  cramps,
  indoorHeat,
  rideBeforeTen,
  pacingFirstRace,
  timeTrialPacing,
}

/// What the race card should add on race day (docs/PLAN.md 6).
enum RaceAdvice {
  doNotRaceSeekCare,
  adviseNotRacingPain,
  noRacingWithFever,
  adviseNotStartingHeat,
  dangerHeatOnlyIfUsedToIt,
  thunderFollowOrganiser,
}

enum DayKind { training, rest, medicalStop, painStop, ill, race }

/// One day of the plan.
@immutable
final class PlanDay {
  const new({
    required this.day,
    required this.kind,
    required this.routine,
    required this.reasons,
    this.session,
    this.window,
    this.windowMovedFromUsual = false,
    this.notes = const [],
    this.raceId,
    this.raceAdvice = const [],
    this.moveSuggestion,
    this.provisional = false,
  });

  final CalendarDay day;
  final DayKind kind;

  /// Null on rest, stop, illness and race days without a session.
  final PlannedSession? session;
  final Routine routine;

  /// Headline first. Empty for an ordinary day.
  final List<PlanReason> reasons;

  /// The suggested time to ride, when there is a forecast.
  final RideWindow? window;

  /// The suggested window is outside the rider's usual time, because it is
  /// cooler or storm-free.
  final bool windowMovedFromUsual;

  /// Ranked: the card shows the first two.
  final List<SessionNote> notes;
  final String? raceId;
  final List<RaceAdvice> raceAdvice;

  /// A later day the rider may move today's lowered session to.
  final CalendarDay? moveSuggestion;

  /// From the day after tomorrow: assumes no new check-in.
  final bool provisional;
}

enum WeekKind { settleIn, normal, recovery }

enum RiderLevel { starter, beginner, developing, experienced }

/// The numbers behind one Monday-to-Sunday week.
@immutable
final class WeekPlan {
  const new({
    required this.weekStart,
    required this.kind,
    required this.step,
    required this.level,
    required this.quality,
    required this.baseline,
    required this.target,
    required this.longRideCap,
    required this.growthHeld,
    required this.returning,
    this.qualityEarned = true,
  });

  final CalendarDay weekStart;
  final WeekKind kind;

  /// Interval dose step, 0-3.
  final int step;
  final RiderLevel level;

  /// Quality sessions the week is laid out with.
  final int quality;

  /// False while a `ridePainFree` rider has not yet shown 10 check-ins
  /// without pain: the week keeps its layout, and its quality days are
  /// ridden easy. Kept apart from [quality] on purpose - the layout must
  /// not depend on what a check-in says, or a worse answer could move
  /// minutes onto another day.
  final bool qualityEarned;

  /// Usual weekly minutes, and where they came from.
  final Explained<int> baseline;

  /// This week's riding minutes.
  final Explained<int> target;
  final int longRideCap;
  final bool growthHeld;
  final bool returning;
}

/// Today and the next 6 days.
@immutable
final class DailyPlan {
  const new({required this.days, required this.weeks, required this.load});

  final List<PlanDay> days;

  /// The weeks [days] fall in, earliest first.
  final List<WeekPlan> weeks;
  final Explained<LoadTrend> load;

  PlanDay get today => days.first;

  /// The week [day] falls in, or null when it is outside this plan (a day
  /// sheet left open while the week turned over).
  WeekPlan? weekOf(CalendarDay day) =>
      weeks.where((week) => week.weekStart == day.weekStart).firstOrNull;
}
