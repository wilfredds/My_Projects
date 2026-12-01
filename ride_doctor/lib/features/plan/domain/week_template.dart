import 'package:meta/meta.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/domain/week_numbers.dart';
import 'package:ride_doctor/features/profile/domain/rider_profile.dart';

/// What a weekday is for in the template (docs/PLAN.md section 3).
enum DayRole { rest, recovery, easy, skills, quality, long }

bool isKeyRole(DayRole role) => role == DayRole.quality || role == DayRole.long;

/// Minutes allowed for each role, before the session's own bounds.
@immutable
final class RoleBounds {
  const new(this.min, this.max);

  final int min;
  final int max;
}

RoleBounds boundsFor(
  DayRole role, {
  required RiderLevel level,
  required int longCap,
}) => switch (role) {
  DayRole.rest => const RoleBounds(0, 0),
  DayRole.recovery => const RoleBounds(20, 45),
  DayRole.easy => RoleBounds(30, switch (level) {
    RiderLevel.starter => 45,
    RiderLevel.beginner => 75,
    RiderLevel.developing => 105,
    RiderLevel.experienced => 120,
  }),
  DayRole.skills => const RoleBounds(40, 75),
  DayRole.quality => const RoleBounds(45, 90),
  DayRole.long => RoleBounds(60, longCap < 60 ? 60 : floor5(longCap)),
};

/// One week's layout: a role and minutes for each weekday (1-7), and the
/// routine on rest days.
@immutable
final class WeekTemplate {
  const new({
    required this.roles,
    required this.minutes,
    required this.routines,
    required this.qualityPlaced,
  });

  final Map<int, DayRole> roles;
  final Map<int, int> minutes;
  final Map<int, Routine> routines;

  /// May be lower than the week's allowance when the riding days leave no
  /// room for spacing.
  final int qualityPlaced;
}

/// Cyclic distance between weekdays: Sunday and Monday are 1 apart.
int weekdayDistance(int a, int b) {
  final d = (a - b).abs();
  return d < 7 - d ? d : 7 - d;
}

WeekTemplate buildTemplate({
  required Set<int> ridingDays,
  required int? longDay,
  required int quality,
  required RiderLevel level,
  required RidingGoal goal,
  required bool raceOnCalendar,
  required int targetMinutes,
  required int longCap,
}) {
  final days = ridingDays.toList()..sort();
  final roles = {for (var d = 1; d <= 7; d++) d: DayRole.rest};

  // 1. Long ride - only when an hour is within both the long-ride cap and
  // the week's minutes. A rider whose longest ride is 20 minutes does not
  // get a 60-minute one because "long rides start at 60"; that day is an
  // easy day.
  final longMin = boundsFor(DayRole.long, level: level, longCap: longCap).min;
  final long =
      days.length >= 3 && longCap >= longMin && targetMinutes >= longMin
      ? longDay
      : null;
  if (long != null) roles[long] = DayRole.long;

  // 2. Quality days, as far apart as possible.
  final candidates = [
    for (final d in days)
      if (d != long && (long == null || weekdayDistance(d, long) >= 2)) d,
  ];
  // Nested: the days of a week with fewer quality sessions are always
  // among those of a fuller week. Chosen week by week, a Q=2 week could
  // end on a Sunday session and the Q=1 recovery week after it start on a
  // Monday one - two key days on consecutive dates.
  List<int>? fullest;
  for (var q = quality < 2 ? 2 : quality; q > 0 && fullest == null; q--) {
    fullest = _bestSpread(candidates, q, long);
  }
  var placedQuality = <int>[];
  if (fullest != null && quality > 0) {
    placedQuality = quality >= fullest.length
        ? fullest
        : _bestSpread(fullest, quality, long) ?? const [];
  }
  for (final d in placedQuality) {
    roles[d] = DayRole.quality;
  }
  final keyDays = [?long, ...placedQuality];

  // 3. Recovery spins after key days, with 5 or more riding days.
  if (days.length >= 5) {
    for (final d in days) {
      if (roles[d] != DayRole.rest) continue;
      final previous = d == 1 ? 7 : d - 1;
      if (keyDays.contains(previous)) roles[d] = DayRole.recovery;
    }
  }

  // 5 (first): every other riding day is easy.
  for (final d in days) {
    if (roles[d] == DayRole.rest) roles[d] = DayRole.easy;
  }

  // 4. A skills day.
  final wantsSkills =
      (goal == RidingGoal.finishFirstRace ||
          goal == RidingGoal.raceFaster ||
          raceOnCalendar) &&
      level != RiderLevel.starter &&
      goal != RidingGoal.ridePainFree;
  if (wantsSkills) {
    int? best;
    var bestDistance = -1;
    for (final d in days) {
      if (roles[d] != DayRole.easy) continue;
      final previous = d == 1 ? 7 : d - 1;
      if (keyDays.contains(previous)) continue;
      final distance = keyDays.isEmpty
          ? 7
          : keyDays.map((k) => weekdayDistance(d, k)).reduce(_min);
      if (distance > bestDistance) {
        best = d;
        bestDistance = distance;
      }
    }
    if (best != null) roles[best] = DayRole.skills;
  }

  // 7. Minutes.
  final minutes = _shareMinutes(
    roles: roles,
    target: targetMinutes,
    level: level,
    longCap: longCap,
    longWeight: goal == RidingGoal.buildEndurance ? 4 : 3,
  );
  // Days the minutes could not cover become rest.
  for (final d in minutes.keys) {
    if (minutes[d] == 0 && roles[d] != DayRole.rest) roles[d] = DayRole.rest;
  }

  // 6. Strength and mobility on rest days.
  final restDays = [
    for (var d = 1; d <= 7; d++)
      if (roles[d] == DayRole.rest) d,
  ];
  final strengthCandidates = [
    for (final d in restDays)
      if (!isKeyRole(roles[d == 7 ? 1 : d + 1]!)) d,
  ];
  final strengthDays =
      _bestSpread(strengthCandidates, 2, null) ??
      (strengthCandidates.isEmpty ? <int>[] : [strengthCandidates.first]);
  final routines = {
    for (final d in restDays)
      d: strengthDays.contains(d) ? Routine.strength : Routine.mobility,
  };

  return WeekTemplate(
    roles: roles,
    minutes: minutes,
    routines: routines,
    qualityPlaced: placedQuality
        .where((d) => roles[d] == DayRole.quality)
        .length,
  );
}

/// [count] of [candidates] at least 2 apart from each other (and from
/// [anchor]), with the largest minimum distance, then the largest total,
/// then the earliest. Null when impossible.
List<int>? _bestSpread(List<int> candidates, int count, int? anchor) {
  List<int>? best;
  var bestMin = -1;
  var bestSum = -1;
  void search(int from, List<int> chosen) {
    if (chosen.length == count) {
      final points = [...chosen, ?anchor];
      var minimum = 7;
      var sum = 0;
      for (var i = 0; i < points.length; i++) {
        for (var j = i + 1; j < points.length; j++) {
          final d = weekdayDistance(points[i], points[j]);
          if (d < minimum) minimum = d;
          sum += d;
        }
      }
      if (points.length > 1 && minimum < 2) return;
      if (minimum > bestMin || (minimum == bestMin && sum > bestSum)) {
        best = [...chosen];
        bestMin = minimum;
        bestSum = sum;
      }
      return;
    }
    for (var i = from; i < candidates.length; i++) {
      search(i + 1, [...chosen, candidates[i]]);
    }
  }

  search(0, []);
  return best;
}

/// Shares [target] minutes across riding days by weight, within bounds
/// (docs/PLAN.md section 3, step 7). Weights are in halves: recovery 1,
/// others 2, long 3 (4 for buildEndurance). Returns minutes per weekday; a
/// riding day that cannot get its minimum gets 0.
Map<int, int> _shareMinutes({
  required Map<int, DayRole> roles,
  required int target,
  required RiderLevel level,
  required int longCap,
  required int longWeight,
}) {
  int weight(DayRole role) => switch (role) {
    DayRole.rest => 0,
    DayRole.recovery => 1,
    DayRole.long => longWeight,
    DayRole.easy || DayRole.skills || DayRole.quality => 2,
  };
  RoleBounds bounds(DayRole role) =>
      boundsFor(role, level: level, longCap: longCap);

  // Drop the latest easy/recovery/skills days, then quality, until the
  // minimums fit; the long ride goes last.
  final riding = [
    for (var d = 1; d <= 7; d++)
      if (roles[d] != DayRole.rest) d,
  ];
  int minimums(List<int> list) =>
      list.fold(0, (sum, d) => sum + bounds(roles[d]!).min);
  int dropPriority(int d) => switch (roles[d]!) {
    DayRole.recovery => 0,
    DayRole.easy => 1,
    DayRole.skills => 2,
    DayRole.quality => 3,
    DayRole.long => 4,
    DayRole.rest => 5,
  };
  while (riding.isNotEmpty && minimums(riding) > target) {
    final order = [...riding]
      ..sort((a, b) {
        final byPriority = dropPriority(a).compareTo(dropPriority(b));
        return byPriority != 0 ? byPriority : b.compareTo(a); // latest first
      });
    riding.remove(order.first);
  }

  final result = {for (var d = 1; d <= 7; d++) d: 0};
  if (riding.isEmpty) return result;

  // Share by weight, fixing days that hit a bound, until stable.
  final fixed = <int, int>{};
  while (true) {
    final free = [
      for (final d in riding)
        if (!fixed.containsKey(d)) d,
    ];
    if (free.isEmpty) break;
    final left = target - fixed.values.fold(0, (a, b) => a + b);
    final totalWeight = free.fold(0, (sum, d) => sum + weight(roles[d]!));
    var changed = false;
    for (final d in free) {
      final share = left * weight(roles[d]!) / totalWeight;
      final b = bounds(roles[d]!);
      if (share < b.min) {
        fixed[d] = b.min;
        changed = true;
      } else if (share > b.max) {
        fixed[d] = b.max;
        changed = true;
      }
    }
    if (!changed) {
      for (final d in free) {
        result[d] = floor5(left * weight(roles[d]!) / totalWeight);
      }
      break;
    }
  }
  for (final entry in fixed.entries) {
    result[entry.key] = entry.value;
  }

  // Close the rounding gap 5 minutes at a time: easy and skills days
  // first, earliest first, within bounds.
  var gap = target - result.values.fold(0, (a, b) => a + b);
  final fillOrder = [
    for (final d in riding)
      if (roles[d] == DayRole.easy || roles[d] == DayRole.skills) d,
    for (final d in riding)
      if (roles[d] != DayRole.easy && roles[d] != DayRole.skills) d,
  ];
  var progress = true;
  while (gap >= 5 && progress) {
    progress = false;
    for (final d in fillOrder) {
      if (gap < 5) break;
      if (result[d]! + 5 <= bounds(roles[d]!).max) {
        result[d] = result[d]! + 5;
        gap -= 5;
        progress = true;
      }
    }
  }
  // One day fixed at its maximum and others at their minimum in the same
  // pass can add up to more than the week. Take it back 5 minutes at a
  // time, the long ride first: the total never exceeds the target.
  final trimOrder = [
    for (final d in riding)
      if (roles[d] == DayRole.long) d,
    for (final d in riding.reversed)
      if (roles[d] != DayRole.long) d,
  ];
  progress = true;
  while (gap < 0 && progress) {
    progress = false;
    for (final d in trimOrder) {
      if (gap >= 0) break;
      if (result[d]! - 5 >= bounds(roles[d]!).min) {
        result[d] = result[d]! - 5;
        gap += 5;
        progress = true;
      }
    }
  }
  return result;
}

int _min(int a, int b) => a < b ? a : b;
