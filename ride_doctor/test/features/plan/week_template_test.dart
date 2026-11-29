import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/domain/week_template.dart';
import 'package:ride_doctor/features/profile/domain/rider_profile.dart';

WeekTemplate template({
  Set<int> days = const {2, 4, 6, 7},
  int? longDay = 7,
  int quality = 1,
  RiderLevel level = RiderLevel.developing,
  RidingGoal goal = RidingGoal.raceFaster,
  bool race = false,
  int minutes = 360,
  int longCap = 95,
}) => buildTemplate(
  ridingDays: days,
  longDay: longDay,
  quality: quality,
  level: level,
  goal: goal,
  raceOnCalendar: race,
  targetMinutes: minutes,
  longCap: longCap,
);

void main() {
  test("France's week: skills Tue, quality Thu, easy Sat, long Sun", () {
    final t = template();
    expect(t.roles, {
      1: DayRole.rest,
      2: DayRole.skills,
      3: DayRole.rest,
      4: DayRole.quality,
      5: DayRole.rest,
      6: DayRole.easy,
      7: DayRole.long,
    });
    // 360 shared: skills capped at 75, long at 95, quality at 90; Sat 100.
    expect(t.minutes, {1: 0, 2: 75, 3: 0, 4: 90, 5: 0, 6: 100, 7: 95});
    // Strength on Mon and Fri; Wed comes before the quality day.
    expect(t.routines, {
      1: Routine.strength,
      3: Routine.mobility,
      5: Routine.strength,
    });
    expect(t.qualityPlaced, 1);
  });

  test('never the day before or after the long ride', () {
    // Only Sat and Sun: Sat is next to the long Sunday, and with 2 days
    // there is no long ride anyway.
    final two = template(days: {6, 7});
    expect(two.roles.values.where((r) => r == DayRole.long), isEmpty);
    expect(
      two.roles[6] == DayRole.quality || two.roles[7] == DayRole.quality,
      isTrue,
    );

    // Fri, Sat, Sun with a long Sunday: Fri is 2 away, Sat 1 away.
    final three = template(days: {5, 6, 7});
    expect(three.roles[5], DayRole.quality);
    expect(three.roles[6], isNot(DayRole.quality));
  });

  test('lowers quality when the days leave no room', () {
    // Sat, Sun and Mon with a long Sunday: Sat and Mon are both next to
    // it, so there is no room for a quality day.
    final t = template(days: {6, 7, 1});
    expect(t.qualityPlaced, 0);
    expect(t.roles.values.where((r) => r == DayRole.quality), isEmpty);
  });

  test('two quality days are at least 2 apart and from the long ride', () {
    final t = template(
      days: {1, 2, 3, 4, 5, 6, 7},
      quality: 2,
      minutes: 600,
      longCap: 150,
    );
    final keys = [
      for (var d = 1; d <= 7; d++)
        if (isKeyRole(t.roles[d]!)) d,
    ];
    for (final a in keys) {
      for (final b in keys) {
        if (a != b) expect(weekdayDistance(a, b), greaterThanOrEqualTo(2));
      }
    }
    // 5+ days: a recovery spin follows a key day.
    expect(t.roles.values, contains(DayRole.recovery));
  });

  test('a starter gets no skills day; ridePainFree none either', () {
    expect(
      template(level: RiderLevel.starter, quality: 0).roles.values,
      isNot(contains(DayRole.skills)),
    );
    expect(
      template(goal: RidingGoal.ridePainFree, quality: 0).roles.values,
      isNot(contains(DayRole.skills)),
    );
    expect(
      template(goal: RidingGoal.generalFitness).roles.values,
      isNot(contains(DayRole.skills)),
    );
    expect(
      template(goal: RidingGoal.generalFitness, race: true).roles.values,
      contains(DayRole.skills),
    );
  });

  test('too few minutes: the latest easy days become rest', () {
    // 70 minutes cannot cover 4 riding days of at least 30-60.
    final t = template(minutes: 70);
    final riding = t.minutes.values.where((m) => m > 0);
    expect(riding.fold(0, (a, b) => a + b), lessThanOrEqualTo(70));
    for (final d in t.minutes.keys) {
      if (t.minutes[d] == 0) expect(t.roles[d], DayRole.rest);
    }
  });

  test('buildEndurance weights the long ride more', () {
    final normal = template(longCap: 200, minutes: 400);
    final endurance = template(
      goal: RidingGoal.buildEndurance,
      longCap: 200,
      minutes: 400,
    );
    expect(endurance.minutes[7], greaterThan(normal.minutes[7]!));
  });

  test('properties over many weeks: within target, bounds and 5s', () {
    final random = Random(7);
    for (var i = 0; i < 500; i++) {
      final days = {
        for (var d = 1; d <= 7; d++)
          if (random.nextBool()) d,
      };
      if (days.isEmpty) continue;
      final level = RiderLevel.values[random.nextInt(4)];
      final minutes = 30 + random.nextInt(800);
      final longCap = 60 + random.nextInt(240);
      final t = template(
        days: days,
        longDay: days.contains(7) ? 7 : days.first,
        quality: random.nextInt(3),
        level: level,
        minutes: minutes,
        longCap: longCap,
      );
      final total = t.minutes.values.fold(0, (a, b) => a + b);
      expect(total, lessThanOrEqualTo(minutes), reason: '$days $minutes');
      for (var d = 1; d <= 7; d++) {
        final role = t.roles[d]!;
        final m = t.minutes[d]!;
        expect(m % 5, 0);
        if (!days.contains(d)) expect(role, DayRole.rest);
        if (role == DayRole.rest) {
          expect(m, 0);
        } else {
          final b = boundsFor(role, level: level, longCap: longCap);
          expect(m, inInclusiveRange(b.min, b.max), reason: '$d $role $t');
        }
      }
      // No two key days next to each other.
      for (var d = 1; d <= 7; d++) {
        final next = d == 7 ? 1 : d + 1;
        expect(
          isKeyRole(t.roles[d]!) && isKeyRole(t.roles[next]!),
          isFalse,
          reason: '$days',
        );
      }
    }
  });
}
