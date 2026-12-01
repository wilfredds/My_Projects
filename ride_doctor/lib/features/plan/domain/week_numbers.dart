import 'package:ride_doctor/core/science/confidence.dart';
import 'package:ride_doctor/core/science/explained.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/profile/domain/rider_profile.dart';
import 'package:ride_doctor/features/race_prep/domain/countdown.dart';
import 'package:ride_doctor/features/race_prep/domain/race_event.dart';

/// docs/PLAN.md section 2. All of it is our own convention unless the doc
/// says otherwise; integer arithmetic throughout, so results cannot drift.

/// x rounded to the nearest 5, halves up: 362 -> 360, 363 -> 365.
int round5(num x) => ((x / 5) + 0.5).floor() * 5;

/// x rounded down to a multiple of 5.
int floor5(num x) => (x / 5).floor() * 5;

/// [percent]% of [value], rounded to 5. Integer maths: 110% of 350 is 385,
/// 65% of 350 is 230 (227.5 rounds up).
int percentRounded5(int value, int percent) =>
    ((value * percent * 2 + 500) ~/ 1000) * 5;

/// The most a week may hold before the plan stops adding: 12 hours.
const growthCeilingMinutes = 720;

/// Weekly growth when nothing holds it, in percent.
const growthPercent = 110;
const painFreeGrowthPercent = 105;
const recoveryWeekPercent = 70;
const returningPercent = 70;

/// Days without any record after which a rider counts as returning.
const returningAfterDays = 14;

/// Weeks before the plan may grow, and before a second quality day.
const settleInWeeks = 2;
const weeksForSecondQuality = 4;

/// The shortest easy ride. A rider with nothing to build on starts with one
/// of these on each of up to two days a week. Our own convention.
const starterRideMinutes = 30;

/// Riding minutes per week from the profile: what the rider says they do.
int profileBaseline(RiderProfile profile) =>
    profile.ridesPerWeek * profile.typicalRideMinutes;

/// Facts about the rider's history the week numbers need, worked out once.
final class History {
  new({
    required List<CompletedRide> rides,
    required List<DailyCheckIn> checkIns,
    required this._races,
    required this.startedOn,
    required this.today,
  }) : _rides = rides {
    for (final ride in rides) {
      _loggedDays.add(ride.day);
      _minutesByWeek.update(
        ride.day.weekStart,
        (m) => m + ride.minutes,
        ifAbsent: () => ride.minutes,
      );
    }
    for (final checkIn in checkIns) {
      _loggedDays.add(checkIn.day);
    }
  }

  final List<CompletedRide> _rides;
  final List<RaceEvent> _races;
  final CalendarDay startedOn;
  final CalendarDay today;
  final _loggedDays = <CalendarDay>{};
  final _minutesByWeek = <CalendarDay, int>{};

  /// Whole weeks from the week the plan started to [weekStart].
  int weekIndex(CalendarDay weekStart) =>
      startedOn.weekStart.daysUntil(weekStart) ~/ 7;

  WeekKind kindOf(CalendarDay weekStart) {
    final k = weekIndex(weekStart);
    if (k < settleInWeeks) return WeekKind.settleIn;
    return (k - settleInWeeks) % 4 == 3 ? WeekKind.recovery : WeekKind.normal;
  }

  int stepOf(CalendarDay weekStart) => switch (kindOf(weekStart)) {
    WeekKind.settleIn || WeekKind.recovery => 0,
    WeekKind.normal => (weekIndex(weekStart) - settleInWeeks) % 4 + 1,
  };

  bool isLogged(CalendarDay weekStart) =>
      [for (var d = 0; d < 7; d++) weekStart.addDays(d)]
          .any(_loggedDays.contains);

  /// A week with a race or taper day in it, or a recovery week. Such weeks
  /// are meant to be small, so they never set the baseline.
  bool isReduced(CalendarDay weekStart) {
    if (kindOf(weekStart) == WeekKind.recovery) return true;
    for (final race in _races) {
      final raceDay = CalendarDay.of(race.startsAt);
      final added = race.addedAt;
      final taper = added == null
          ? shortTaperDays
          : taperDaysFor(addedAt: added, raceStart: race.startsAt);
      final firstReduced = raceDay.addDays(-(taper > 7 ? taper : 7));
      final weekEnd = weekStart.addDays(6);
      if (!raceDay.isBefore(weekStart) && !firstReduced.isAfter(weekEnd)) {
        return true;
      }
    }
    return false;
  }

  int minutesIn(CalendarDay weekStart) => _minutesByWeek[weekStart] ?? 0;

  /// A week the app has only part of: the one in progress, and the one the
  /// plan started in when that was not its Monday (rides from before the
  /// app was set up were never logged). Counted as whole weeks they would
  /// pull the baseline down for no reason.
  bool isPartial(CalendarDay weekStart) =>
      weekStart == today.weekStart ||
      (weekStart == startedOn.weekStart && startedOn != weekStart);

  /// Median minutes of the latest (up to) 4 logged, whole, non-reduced
  /// weeks among the 6 before [weekStart]; null with fewer than 2.
  int? recentMedian(CalendarDay weekStart) {
    final weeks = <int>[];
    for (var back = 1; back <= 6 && weeks.length < 4; back++) {
      final week = weekStart.addDays(-7 * back);
      if (isLogged(week) && !isReduced(week) && !isPartial(week)) {
        weeks.add(minutesIn(week));
      }
    }
    if (weeks.length < 2) return null;
    weeks.sort();
    final mid = weeks.length ~/ 2;
    return weeks.length.isOdd
        ? weeks[mid]
        : round5((weeks[mid - 1] + weeks[mid]) / 2);
  }

  /// Logged weeks among the 6 before [weekStart].
  int loggedWeeksBefore(CalendarDay weekStart) =>
      [for (var back = 1; back <= 6; back++) weekStart.addDays(-7 * back)]
          .where(isLogged)
          .length;

  /// Has logged before, but nothing in the [returningAfterDays] before
  /// [day].
  bool isReturning(CalendarDay day) {
    final cutoff = day.addDays(-returningAfterDays);
    final logged = _loggedDays.where((d) => d.isBefore(day));
    return logged.isNotEmpty && logged.every((d) => d.isBefore(cutoff));
  }

  /// Whether the week starting [weekStart] is one of easing back in
  /// (docs/PLAN.md 2.5). Judged from the rider's first record of that week
  /// when there is one, so the week stays what it was on its first day: a
  /// check-in on Monday evening must not turn Tuesday's plan into a normal
  /// week with intervals in it.
  bool isReturningWeek(CalendarDay weekStart) {
    final firstDay = weekStart.isAfter(today) ? weekStart : today;
    var anchor = firstDay;
    for (final d in _loggedDays) {
      if (!d.isBefore(weekStart) && d.isBefore(anchor)) anchor = d;
    }
    return isReturning(anchor);
  }

  /// The longest ride in the 28 days before [day].
  int longestRecentRide(CalendarDay day) {
    var longest = 0;
    for (final ride in _rides) {
      if (ride.day.isBefore(day) && !ride.day.isBefore(day.addDays(-28))) {
        if (ride.minutes > longest) longest = ride.minutes;
      }
    }
    return longest;
  }
}

/// The baseline B for the week starting [weekStart] (docs/PLAN.md 2.1).
Explained<int> weeklyBaseline({
  required History history,
  required RiderProfile profile,
  required CalendarDay weekStart,
}) {
  final fromProfile = profileBaseline(profile);
  final recent = history.recentMedian(weekStart);
  if (recent == null) {
    return Explained(
      value: fromProfile,
      confidence: Confidence.rough,
      formula: Formula.planBaseline,
      inputs: [
        Input(Quantity.ridesPerWeek, profile.ridesPerWeek),
        Input(Quantity.typicalRideMinutes, profile.typicalRideMinutes),
      ],
      improvements: const [Improvement.logEveryRide],
    );
  }
  final previous = history.recentMedian(weekStart.addDays(-7)) ?? fromProfile;
  final capped = percentRounded5(previous, growthPercent);
  return Explained(
    value: recent < capped ? recent : capped,
    confidence: Confidence.estimated,
    formula: Formula.planBaseline,
    inputs: [
      Input(Quantity.weeklyMinutes, recent),
      Input(Quantity.loggedWeeks, history.loggedWeeksBefore(weekStart)),
    ],
  );
}

RiderLevel riderLevel({required int baseline, required double yearsRiding}) {
  if (baseline < 120 || yearsRiding < 0.25) return RiderLevel.starter;
  if (baseline < 240 || yearsRiding < 1) return RiderLevel.beginner;
  if (baseline < 480 || yearsRiding < 2) return RiderLevel.developing;
  return RiderLevel.experienced;
}

/// Quality sessions a week from the table in docs/PLAN.md 2.3, before
/// caps.
int qualityFromTable(RiderLevel level, int ridingDays) {
  final column = switch (ridingDays) {
    <= 1 => 0,
    2 => 1,
    3 || 4 => 2,
    _ => 3,
  };
  const table = {
    RiderLevel.starter: [0, 0, 0, 0],
    RiderLevel.beginner: [0, 1, 1, 1],
    RiderLevel.developing: [0, 1, 1, 2],
    RiderLevel.experienced: [0, 1, 2, 2],
  };
  return table[level]![column];
}

/// Everything about one week.
WeekPlan planWeek({
  required History history,
  required PlanInputs inputs,
  required CalendarDay weekStart,
  required bool holdGrowth,
}) {
  final profile = inputs.profile;
  final baseline = weeklyBaseline(
    history: history,
    profile: profile,
    weekStart: weekStart,
  );
  final b = baseline.value;
  final kind = history.kindOf(weekStart);
  final level = riderLevel(baseline: b, yearsRiding: profile.yearsRiding);
  final returning = history.isReturningWeek(weekStart);
  final fromProfile = baseline.confidence == Confidence.rough;
  final held = holdGrowth || fromProfile || returning;

  final cap = (profile.hoursPerWeek * 60).floor();
  int atMostCap(int minutes) => minutes < cap ? minutes : cap;
  final growth = profile.goal == RidingGoal.ridePainFree
      ? painFreeGrowthPercent
      : growthPercent;
  // Growth is rounded down to 5 minutes, so a week is never more than
  // the percentage above the baseline - or 5 minutes above it, where the
  // percentage comes to less than that: a rider on 30 minutes a week must
  // still be able to grow.
  final grownWeek = _max(b + 5, floor5(b * growth / 100));
  // The easier weeks take their share of what the rider's hours allow:
  // 70% of the baseline alone could equal a normal week under a low cap.
  var target = returning
      ? percentRounded5(atMostCap(b), returningPercent)
      : switch (kind) {
          WeekKind.settleIn => atMostCap(b),
          WeekKind.recovery => percentRounded5(
            atMostCap(b),
            recoveryWeekPercent,
          ),
          WeekKind.normal =>
            held || b >= growthCeilingMinutes
                ? atMostCap(b)
                : atMostCap(_min(growthCeilingMinutes, grownWeek)),
        };
  // A rider with nothing to build on (0 rides a week, or check-ins and no
  // rides) would get an empty plan for ever: the baseline only moves with
  // what is ridden. They start on one easy half-hour on each of up to two
  // days. Anyone else gets at least the one ride a week can hold.
  final ridingDayCount = inputs.settings.ridingDays.length;
  final smallestWeek = atMostCap(
    starterRideMinutes * (b == 0 ? ridingDayCount.clamp(1, 2) : 1),
  );
  if (target < smallestWeek) target = smallestWeek;

  // Quality allowance (docs/PLAN.md 2.3 and 5).
  var quality = qualityFromTable(level, ridingDayCount);
  if (quality > 1 &&
      (history.loggedWeeksBefore(weekStart) < weeksForSecondQuality ||
          kind == WeekKind.settleIn)) {
    quality = 1;
  }
  // Only the birth year is known: someone turning 18 this year may still
  // be 17 today.
  final age = inputs.today.year - profile.birthYear;
  if (age <= 18 && quality > 1) quality = 1;
  quality = switch (profile.goal) {
    RidingGoal.ridePainFree ||
    RidingGoal.buildEndurance ||
    RidingGoal.generalFitness => _min(quality, 1),
    RidingGoal.finishFirstRace || RidingGoal.raceFaster => quality,
  };
  if (kind == WeekKind.recovery) {
    quality = level == RiderLevel.starter || level == RiderLevel.beginner
        ? 0
        : _max(0, quality - 1);
  }
  if (returning) quality = 0;

  // Long-ride cap (docs/PLAN.md 2.6).
  final firstDay = weekStart.isAfter(inputs.today) ? weekStart : inputs.today;
  final longest = _max(
    profile.typicalRideMinutes,
    history.longestRecentRide(firstDay),
  );
  final growthStep = profile.goal == RidingGoal.ridePainFree ? 105 : 110;
  final grown = _max(longest + 5, floor5(longest * growthStep / 100));
  final share = _max(60, percentRounded5(target, 40));
  final longCap = _min(300, _min(grown, share));

  return WeekPlan(
    weekStart: weekStart,
    kind: returning ? WeekKind.settleIn : kind,
    step: returning ? 0 : history.stepOf(weekStart),
    level: level,
    quality: quality,
    baseline: baseline,
    target: Explained(
      value: target,
      confidence: baseline.confidence,
      formula: Formula.weeklyTarget,
      inputs: [
        Input(Quantity.weeklyMinutes, b),
        Input(Quantity.hoursPerWeek, profile.hoursPerWeek),
      ],
      improvements: baseline.improvements,
    ),
    longRideCap: longCap,
    growthHeld: held && kind == WeekKind.normal,
    returning: returning,
    qualityEarned:
        profile.goal != RidingGoal.ridePainFree || _painFreeQuality(inputs),
  );
}

/// ridePainFree rides its one quality day hard only after 10 check-ins in
/// the last 14 days, none with pain.
bool _painFreeQuality(PlanInputs inputs) {
  final from = inputs.today.addDays(-14);
  final recent = inputs.checkIns.where(
    (c) => !c.day.isBefore(from) && c.day.isBefore(inputs.today),
  );
  // Only an answer of "no pain" counts: a morning "slept badly" tap that
  // never asked about pain is not a pain-free day.
  return recent.where((c) => c.pain == PainLevel.none).length >= 10 &&
      !recent.any((c) => c.anyPain);
}

int _min(int a, int b) => a < b ? a : b;
int _max(int a, int b) => a > b ? a : b;
