import 'package:flutter_test/flutter_test.dart';
import 'package:ride_doctor/core/science/confidence.dart';
import 'package:ride_doctor/core/science/explained.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/domain/week_numbers.dart';
import 'package:ride_doctor/features/profile/domain/rider_profile.dart';
import 'package:ride_doctor/features/race_prep/domain/race_event.dart';

import 'plan_fixtures.dart';

History historyOf({
  List<CompletedRide> rides = const [],
  List<DailyCheckIn> checkIns = const [],
  List<RaceEvent> races = const [],
  CalendarDay? startedOn,
  CalendarDay? today,
}) => History(
  rides: rides,
  checkIns: checkIns,
  races: races,
  startedOn: startedOn ?? monday.addDays(-28),
  today: today ?? monday,
);

WeekPlan week({
  List<CompletedRide> rides = const [],
  List<DailyCheckIn> checkIns = const [],
  CalendarDay? startedOn,
  bool hold = false,
}) {
  final start = startedOn ?? monday.addDays(-28);
  final inputs = inputsFor(
    rides: rides,
    checkIns: checkIns,
    settings: settingsFor(startedOn: start),
  );
  return planWeek(
    history: historyOf(rides: rides, checkIns: checkIns, startedOn: start),
    inputs: inputs,
    weekStart: monday,
    holdGrowth: hold,
  );
}

void main() {
  group('rounding', () {
    test('round5 rounds halves up; floor5 rounds down', () {
      expect(round5(362), 360);
      expect(round5(362.5), 365);
      expect(round5(363), 365);
      expect(floor5(99), 95);
      expect(floor5(100), 100);
    });

    test('percentRounded5 is integer arithmetic', () {
      expect(percentRounded5(350, 110), 385);
      expect(percentRounded5(350, 65), 230); // 227.5 rounds up
      expect(percentRounded5(360, 70), 250); // 252
      expect(percentRounded5(0, 110), 0);
    });
  });

  group('baseline', () {
    test('from the profile, Rough, with no logs: 4 x 90 = 360', () {
      final b = weeklyBaseline(
        history: historyOf(),
        profile: france,
        weekStart: monday,
      );
      expect(b.value, 360);
      expect(b.confidence, Confidence.rough);
      expect(b.formula, Formula.planBaseline);
      expect(b.inputs, const [
        Input(Quantity.ridesPerWeek, 4),
        Input(Quantity.typicalRideMinutes, 90),
      ]);
    });

    test('from logs: the median of the last 4 logged weeks, Estimated', () {
      final b = weeklyBaseline(
        history: historyOf(rides: loggedWeeks(4, minutes: 80)),
        profile: france,
        weekStart: monday,
      );
      expect(b.value, 320);
      expect(b.confidence, Confidence.estimated);
    });

    test('rises at most 10% above the week before', () {
      // 4 weeks of 4 x 120 = 480, after a profile of 360: the week before
      // also had a median of 480, so this week is capped at 110% of 480.
      final b = weeklyBaseline(
        history: historyOf(rides: loggedWeeks(5, minutes: 120)),
        profile: france,
        weekStart: monday,
      );
      expect(b.value, 480);
      // The first week that has 2 logged weeks is capped against the
      // profile: 110% of 360 = 395.
      final early = weeklyBaseline(
        history: historyOf(rides: loggedWeeks(2, minutes: 120)),
        profile: france,
        weekStart: monday,
      );
      expect(early.value, 395);
    });

    test('one odd week does not move the median', () {
      final rides = [
        ...loggedWeeks(4),
        // a huge Saturday two weeks ago
        rideOn(monday.addDays(-9), minutes: 300),
      ];
      final b = weeklyBaseline(
        history: historyOf(rides: rides),
        profile: france,
        weekStart: monday,
      );
      expect(b.value, 360);
    });

    test('falls at once to what was ridden', () {
      final b = weeklyBaseline(
        history: historyOf(rides: loggedWeeks(4, minutes: 30)),
        profile: france,
        weekStart: monday,
      );
      expect(b.value, 120);
    });

    test('race and taper weeks are left out', () {
      final race = RaceEvent(
        id: 'r',
        name: 'Crit',
        type: RaceType.criterium,
        startsAt: monday.addDays(-8).at(7), // last Sunday but one
        addedAt: monday.addDays(-60).at(9),
      );
      final rides = [
        ...loggedWeeks(4),
        // That race week was short.
        for (final r in loggedWeeks(2)) r,
      ];
      final history = historyOf(rides: rides, races: [race]);
      expect(history.isReduced(monday.addDays(-14)), isTrue);
      expect(history.isReduced(monday.addDays(-21)), isTrue); // taper
      expect(history.isReduced(monday.addDays(-28)), isFalse);
    });

    test('a week with only a check-in counts as a logged week of 0', () {
      final history = historyOf(
        checkIns: [DailyCheckIn(day: monday.addDays(-5))],
      );
      expect(history.isLogged(monday.addDays(-7)), isTrue);
      expect(history.minutesIn(monday.addDays(-7)), 0);
    });
  });

  group('level and quality', () {
    test('France: 360 min, 1.5 years -> developing, 1 quality day', () {
      expect(
        riderLevel(baseline: 360, yearsRiding: 1.5),
        RiderLevel.developing,
      );
      expect(qualityFromTable(RiderLevel.developing, 4), 1);
    });

    test('the level table', () {
      expect(riderLevel(baseline: 100, yearsRiding: 5), RiderLevel.starter);
      expect(riderLevel(baseline: 600, yearsRiding: 0.2), RiderLevel.starter);
      expect(riderLevel(baseline: 200, yearsRiding: 5), RiderLevel.beginner);
      expect(riderLevel(baseline: 600, yearsRiding: 0.5), RiderLevel.beginner);
      expect(riderLevel(baseline: 600, yearsRiding: 3), RiderLevel.experienced);
    });

    test('the quality table', () {
      expect(qualityFromTable(RiderLevel.starter, 7), 0);
      expect(qualityFromTable(RiderLevel.beginner, 2), 1);
      expect(qualityFromTable(RiderLevel.developing, 5), 2);
      expect(qualityFromTable(RiderLevel.experienced, 3), 2);
      expect(qualityFromTable(RiderLevel.experienced, 1), 0);
    });
  });

  group('week kind and step', () {
    test('two settle-in weeks, then three building weeks and one easier', () {
      final history = historyOf(startedOn: monday);
      final kinds = [
        for (var w = 0; w < 10; w++) history.kindOf(monday.addDays(7 * w)),
      ];
      expect(kinds, [
        WeekKind.settleIn,
        WeekKind.settleIn,
        WeekKind.normal,
        WeekKind.normal,
        WeekKind.normal,
        WeekKind.recovery,
        WeekKind.normal,
        WeekKind.normal,
        WeekKind.normal,
        WeekKind.recovery,
      ]);
      expect(
        [for (var w = 0; w < 7; w++) history.stepOf(monday.addDays(7 * w))],
        [0, 0, 1, 2, 3, 0, 1],
      );
    });
  });

  group('the week', () {
    test('first week: settle-in at the profile baseline, no growth', () {
      final w = week(startedOn: monday);
      expect(w.kind, WeekKind.settleIn);
      expect(w.target.value, 360);
      expect(w.target.confidence, Confidence.rough);
      expect(w.quality, 1);
      // Long ride: 90 + 10% = 99 -> 95.
      expect(w.longRideCap, 95);
    });

    test('hours available are a ceiling, never a target', () {
      final inputs = inputsFor(
        profile: france.copyWith(hoursPerWeek: 20),
        settings: settingsFor(startedOn: monday),
      );
      final w = planWeek(
        history: historyOf(startedOn: monday),
        inputs: inputs,
        weekStart: monday,
        holdGrowth: false,
      );
      expect(w.target.value, 360);

      final short = planWeek(
        history: historyOf(startedOn: monday),
        inputs: inputsFor(
          profile: france.copyWith(hoursPerWeek: 3),
          settings: settingsFor(startedOn: monday),
        ),
        weekStart: monday,
        holdGrowth: false,
      );
      expect(short.target.value, 180);
    });

    test('a building week grows 10% on a logged baseline', () {
      final w = week(rides: loggedWeeks(6));
      expect(w.kind, WeekKind.normal);
      expect(w.baseline.value, 360);
      expect(w.target.value, 395);
      expect(w.growthHeld, isFalse);
    });

    test('a hold keeps the building week at the baseline', () {
      final w = week(rides: loggedWeeks(6), hold: true);
      expect(w.target.value, 360);
      expect(w.growthHeld, isTrue);
    });

    test('a recovery week is about 30% easier', () {
      // Started 5 weeks before this one: week index 5 is a recovery week.
      final w = week(rides: loggedWeeks(6), startedOn: monday.addDays(-35));
      expect(w.kind, WeekKind.recovery);
      expect(w.target.value, 250);
    });

    test('back after 2+ weeks with nothing logged: 70%, no quality', () {
      final old = [
        for (final r in loggedWeeks(6))
          if (r.day.isBefore(monday.addDays(-15))) r,
      ];
      final w = week(rides: old);
      expect(w.returning, isTrue);
      expect(w.quality, 0);
      expect(w.target.value, lessThan(w.baseline.value));
    });

    test('the easing-back week lasts the week, not until the first '
        'check-in', () {
      // Away for over two weeks, back on Monday, checked in that evening.
      // On Tuesday the week is still the easing-back week.
      final old = [
        for (final r in loggedWeeks(6))
          if (r.day.isBefore(monday.addDays(-15))) r,
      ];
      final tuesday = monday.addDays(1);
      final checkIns = [DailyCheckIn(day: monday, sleep: SleepQuality.good)];
      WeekPlan weekOn(CalendarDay weekStart) => planWeek(
        history: historyOf(rides: old, checkIns: checkIns, today: tuesday),
        inputs: inputsFor(
          now: tuesday.at(5),
          rides: old,
          checkIns: checkIns,
          settings: settingsFor(startedOn: monday.addDays(-28)),
        ),
        weekStart: weekStart,
        holdGrowth: false,
      );
      final w = weekOn(monday);
      expect(w.returning, isTrue);
      expect(w.quality, 0);
      expect(w.target.value, lessThan(w.baseline.value));
      // Next week the rider is back.
      expect(weekOn(monday.addDays(7)).returning, isFalse);
    });

    test('nothing to build on: two easy half-hours, not an empty plan', () {
      WeekPlan weekFor({
        required Set<int> days,
        double hours = 8,
        List<DailyCheckIn> checkIns = const [],
      }) => planWeek(
        history: historyOf(checkIns: checkIns),
        inputs: inputsFor(
          profile: france.copyWith(
            ridesPerWeek: 0,
            typicalRideMinutes: 30,
            hoursPerWeek: hours,
          ),
          settings: settingsFor(
            startedOn: monday.addDays(-28),
            ridingDays: days,
          ),
          checkIns: checkIns,
        ),
        weekStart: monday,
        holdGrowth: false,
      );
      expect(weekFor(days: {3, 7}).baseline.value, 0);
      expect(weekFor(days: {3, 7}).target.value, 60);
      expect(weekFor(days: {1, 2, 3, 5, 7}).target.value, 60);
      expect(weekFor(days: {7}).target.value, 30);
      // Still under the hours the rider has.
      expect(weekFor(days: {3, 7}, hours: 0.5).target.value, 30);
      // Two weeks of check-ins and no rides: the baseline is a logged 0,
      // and the plan still offers the starter week.
      final checkedIn = [
        for (var d = 1; d <= 14; d++)
          DailyCheckIn(day: monday.addDays(-d), sleep: SleepQuality.good),
      ];
      expect(weekFor(days: {3, 7}, checkIns: checkedIn).target.value, 60);
    });

    test('a week the app only has part of does not set the baseline', () {
      // Set up on a Saturday: that week holds Saturday's and Sunday's rides
      // only. Then one whole week as planned.
      final saturday = monday.addDays(-9);
      final rides = [
        rideOn(saturday),
        rideOn(saturday.addDays(1)),
        for (final d in [1, 3, 5, 6]) rideOn(monday.addDays(-7 + d)),
      ];
      final started = weeklyBaseline(
        history: historyOf(rides: rides, startedOn: saturday),
        profile: france,
        weekStart: monday,
      );
      // One whole week is not enough for a median: the profile still
      // stands, where counting the half week gave 270.
      expect(started.value, 360);

      // The week in progress is left out of next week's baseline.
      final wednesday = monday.addDays(2);
      final soFar = [...loggedWeeks(3), rideOn(monday.addDays(1))];
      final next = weeklyBaseline(
        history: historyOf(rides: soFar, today: wednesday),
        profile: france,
        weekStart: monday.addDays(7),
      );
      expect(next.value, 360);
    });

    test('a recovery week is easier even under a low hours ceiling', () {
      // Rides 8 hours a week but says only 5 are available.
      WeekPlan weekAt(CalendarDay startedOn) => planWeek(
        history: historyOf(
          rides: loggedWeeks(6, minutes: 120),
          startedOn: startedOn,
        ),
        inputs: inputsFor(
          profile: france.copyWith(hoursPerWeek: 5),
          rides: loggedWeeks(6, minutes: 120),
          settings: settingsFor(startedOn: startedOn),
        ),
        weekStart: monday,
        holdGrowth: false,
      );
      final normal = weekAt(monday.addDays(-28));
      final recovery = weekAt(monday.addDays(-35));
      expect(normal.kind, WeekKind.normal);
      expect(normal.target.value, 300);
      expect(recovery.kind, WeekKind.recovery);
      expect(recovery.target.value, 210);
    });

    test('a building week is never over 10% up, or 5 minutes', () {
      for (var b = 30; b <= 430; b += 5) {
        final rides = [
          for (var w = 1; w <= 4; w++)
            rideOn(monday.addDays(-7 * w + 1), minutes: b),
        ];
        final w = week(rides: rides);
        expect(w.baseline.value, b);
        final ceiling = b + 5 > b * 110 ~/ 100 ? b + 5 : b * 110 ~/ 100;
        expect(w.target.value, greaterThan(b), reason: '$b');
        expect(w.target.value, lessThanOrEqualTo(ceiling), reason: '$b');
      }
    });

    test('unknown is never counted as fine', () {
      // ridePainFree earns its one quality day with 10 check-ins that say
      // "no pain" - not with 10 that never asked.
      WeekPlan weekWith(List<DailyCheckIn> checkIns) => planWeek(
        history: historyOf(rides: loggedWeeks(5), checkIns: checkIns),
        inputs: inputsFor(
          profile: france.copyWith(goal: RidingGoal.ridePainFree),
          rides: loggedWeeks(5),
          checkIns: checkIns,
          settings: settingsFor(startedOn: monday.addDays(-28)),
        ),
        weekStart: monday,
        holdGrowth: false,
      );
      final sleptBadly = [
        for (var d = 1; d <= 12; d++)
          DailyCheckIn(day: monday.addDays(-d), sleep: SleepQuality.poor),
      ];
      final painFree = [
        for (var d = 1; d <= 12; d++)
          DailyCheckIn(day: monday.addDays(-d), pain: PainLevel.none),
      ];
      // The week is laid out with its quality day either way - the layout
      // must not depend on what a check-in says - and it is ridden easy
      // until it is earned.
      expect(weekWith(sleptBadly).quality, 1);
      expect(weekWith(sleptBadly).qualityEarned, isFalse);
      expect(weekWith(painFree).qualityEarned, isTrue);
    });

    test('a rider who may still be 17 gets one quality day at most', () {
      WeekPlan weekBorn(int year) => planWeek(
        history: historyOf(rides: loggedWeeks(5)),
        inputs: inputsFor(
          profile: france.copyWith(birthYear: year),
          settings: settingsFor(ridingDays: {1, 2, 3, 4, 5, 6}),
        ),
        weekStart: monday,
        holdGrowth: false,
      );
      expect(weekBorn(2004).quality, 2);
      // Born in 2008: 18 this year, but maybe not until December.
      expect(weekBorn(2008).quality, 1);
      expect(weekBorn(2009).quality, 1);
    });

    test('a second quality day needs 4 logged weeks', () {
      final inputs = inputsFor(
        settings: settingsFor(ridingDays: {1, 2, 3, 4, 5, 6}),
      );
      final few = planWeek(
        history: historyOf(rides: loggedWeeks(3)),
        inputs: inputs,
        weekStart: monday,
        holdGrowth: false,
      );
      expect(few.quality, 1);
      final enough = planWeek(
        history: historyOf(rides: loggedWeeks(5)),
        inputs: inputs,
        weekStart: monday,
        holdGrowth: false,
      );
      expect(enough.quality, 2);
    });
  });
}
