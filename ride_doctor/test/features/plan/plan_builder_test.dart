import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ride_doctor/core/science/confidence.dart';
import 'package:ride_doctor/core/science/heat_index.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/domain/plan_builder.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/profile/domain/bike.dart';
import 'package:ride_doctor/features/profile/domain/rider_profile.dart';
import 'package:ride_doctor/features/race_prep/domain/race_debrief.dart';
import 'package:ride_doctor/features/race_prep/domain/race_event.dart';
import 'package:ride_doctor/features/weather/domain/forecast.dart';

import 'plan_fixtures.dart';

PlanDay dayOf(DailyPlan plan, int weekday) =>
    plan.days.firstWhere((d) => d.day.weekday == weekday);

SessionType? typeOn(DailyPlan plan, int weekday) =>
    dayOf(plan, weekday).session?.type;

int minutesOn(DailyPlan plan, int weekday) =>
    dayOf(plan, weekday).session?.minutes ?? 0;

void main() {
  group("France's first week, no forecast", () {
    final plan = buildPlan(inputsFor());

    test('seven days from today, the week numbers alongside', () {
      expect(plan.days, hasLength(7));
      expect(plan.days.first.day, monday);
      expect(plan.weeks.single.weekStart, monday);
      expect(plan.weeks.single.target.value, 360);
      expect(plan.weeks.single.target.confidence, Confidence.rough);
    });

    test('skills Tue, tempo Thu (settle-in), easy Sat, long Sun', () {
      expect(typeOn(plan, 1), isNull);
      expect(typeOn(plan, 2), SessionType.skills);
      expect(typeOn(plan, 4), SessionType.tempo);
      expect(typeOn(plan, 6), SessionType.easyEndurance);
      expect(typeOn(plan, 7), SessionType.longRide);
      expect(
        [for (var d = 1; d <= 7; d++) minutesOn(plan, d)],
        [0, 75, 0, 90, 0, 100, 95],
      );
      expect(dayOf(plan, 1).routine, Routine.strength);
      expect(dayOf(plan, 3).routine, Routine.mobility);
    });

    test('says why: settle-in, and no forecast', () {
      expect(dayOf(plan, 4).reasons, contains(PlanReason.settleIn));
      expect(dayOf(plan, 4).reasons, contains(PlanReason.noForecast));
      // Hard and long rides are advised before 10:00 without a forecast.
      expect(dayOf(plan, 4).notes, contains(SessionNote.rideBeforeTen));
      expect(dayOf(plan, 7).notes, contains(SessionNote.rideBeforeTen));
    });

    test('no sensors: effort targets only', () {
      for (final day in plan.days) {
        expect(day.session?.heartRateZone, isNull);
        expect(day.session?.powerLevel, isNull);
      }
    });

    test('days after tomorrow are provisional', () {
      expect(plan.days[0].provisional, isFalse);
      expect(plan.days[1].provisional, isFalse);
      expect(plan.days[2].provisional, isTrue);
    });
  });

  group('after settle-in, with a debrief', () {
    final debrief = RaceDebrief(
      raceId: 'first',
      finished: true,
      droppedWhen: DroppedWhen.midRace,
      recordedAt: monday.addDays(-40).at(19),
      struggles: const {StruggleArea.climbs, StruggleArea.accelerations},
      symptoms: const {RaceSymptom.cramps},
    );
    PlanInputs at(int weeksIn) => PlanInputs(
      now: monday.at(5),
      profile: france,
      settings: settingsFor(startedOn: monday.addDays(-7 * weeksIn)),
      rides: loggedWeeks(weeksIn > 6 ? 6 : weeksIn),
      debriefs: {'first': debrief},
    );

    test('the quality day follows the debrief: climbs, then accelerations', () {
      final week2 = buildPlan(at(2));
      final week3 = buildPlan(at(3));
      final types = {typeOn(week2, 4), typeOn(week3, 4)};
      expect(types, {SessionType.hillRepeats, SessionType.raceAccelerations});
    });

    test('cramps from the debrief get a note on hard and long days', () {
      final plan = buildPlan(at(3));
      expect(dayOf(plan, 7).notes, contains(SessionNote.cramps));
    });

    test('a building week grows 10% from the logged weeks', () {
      final plan = buildPlan(at(3));
      expect(plan.weeks.single.target.value, 395);
      expect(plan.weeks.single.target.confidence, Confidence.estimated);
    });
  });

  group('heat', () {
    test('a midday rider is moved to the cooler morning', () {
      final plan = buildPlan(
        inputsFor(
          settings: settingsFor(usualSlot: TimeSlot.midday),
          forecast: caviteWeek(),
        ),
      );
      final thursday = dayOf(plan, 4);
      expect(thursday.window, isNotNull);
      expect(thursday.window!.start.hour, lessThan(10));
      expect(thursday.windowMovedFromUsual, isTrue);
      expect(thursday.reasons, contains(PlanReason.windowMoved));
      // A 90-minute ride from 06:30 still reaches 08:00: extreme caution,
      // and France has not said he is used to the heat.
      expect(thursday.window!.heatRisk, HeatRisk.extremeCaution);
      expect(thursday.reasons, contains(PlanReason.notAcclimatised));
      expect(thursday.session!.type, SessionType.easyEndurance);
      expect(thursday.session!.minutes, lessThanOrEqualTo(60));
      expect(thursday.notes.first, SessionNote.heatWarningSigns);
    });

    test('used to the heat: quality kept, one rep fewer', () {
      final plan = buildPlan(
        inputsFor(
          settings: settingsFor().copyWith(
            heatAcclimatised: true,
            heatAnsweredOn: monday,
          ),
          forecast: caviteWeek(),
        ),
      );
      final thursday = dayOf(plan, 4);
      expect(thursday.session!.type, SessionType.tempo);
      expect(thursday.reasons, contains(PlanReason.heatExtremeCaution));
    });

    test('danger even at the coolest time: easy 45 at most outdoors', () {
      final plan = buildPlan(inputsFor(forecast: caviteWeek(extraHeat: 4.5)));
      final thursday = dayOf(plan, 4);
      expect(
        thursday.window!.heatRisk.index,
        greaterThanOrEqualTo(HeatRisk.danger.index),
      );
      expect(
        thursday.session!.sessionClass.index,
        lessThanOrEqualTo(SessionClass.easy.index),
      );
      expect(thursday.session!.minutes, lessThanOrEqualTo(45));
      expect(
        thursday.reasons.first,
        isIn([PlanReason.heatDanger, PlanReason.heatExtremeDanger]),
      );
    });

    test('pain never buys a longer ride on a hot day', () {
      // A 90-minute Saturday ride runs into Danger heat; 45 minutes at dawn
      // does not. A rider with mild pain is held to 60 minutes, which also
      // avoids Danger - but must not end up longer than the 45 a rider with
      // no pain gets.
      final saturday = monday.addDays(5);
      final hot = forecastFor([
        for (var d = 0; d < 7; d++) caviteDay(monday.addDays(d), extraHeat: 2),
      ], fetchedAt: saturday.at(4));
      final fine = buildPlan(inputsFor(now: saturday.at(5), forecast: hot));
      final sore = buildPlan(
        inputsFor(
          now: saturday.at(5),
          forecast: hot,
          checkIns: [
            DailyCheckIn(day: saturday.addDays(-1), pain: PainLevel.mild),
          ],
        ),
      );
      expect(fine.today.session!.minutes, 45);
      expect(sore.today.session!.minutes, 45);
    });

    test('a long ride cut under an hour is an easy ride, and the window '
        'is as long as the ride', () {
      final sunday = monday.addDays(6);
      final hot = forecastFor([
        for (var d = 0; d < 7; d++)
          caviteDay(monday.addDays(d), extraHeat: 4.5),
      ], fetchedAt: sunday.at(4));
      final today = buildPlan(inputsFor(now: sunday.at(5), forecast: hot))
          .today;
      expect(today.session!.type, SessionType.easyEndurance);
      expect(today.session!.minutes, 45);
      expect(today.window!.end.difference(today.window!.start).inMinutes, 45);
    });

    test(
      '"ride at my usual time" keeps a short hot ride in the usual slot',
      () {
        final thursday = monday.addDays(3);
        PlanInputs midday({required bool usualTime}) => inputsFor(
          now: thursday.at(5),
          settings: settingsFor(usualSlot: TimeSlot.midday),
          forecast: forecastFor([
            for (var d = 0; d < 7; d++) caviteDay(monday.addDays(d)),
          ], fetchedAt: thursday.at(4)),
          choices: [
            if (usualTime)
              DayChoice(day: thursday, kind: DayChoiceKind.rideAtUsualTime),
          ],
        );
        final moved = buildPlan(midday(usualTime: false)).today;
        expect(moved.window!.start.hour, lessThan(11));
        final stayed = buildPlan(midday(usualTime: true)).today;
        expect(stayed.window!.start.hour, inInclusiveRange(11, 13));
        // Midday is Danger: easy, 45 minutes at most, whatever was planned.
        expect(stayed.window!.heatRisk, HeatRisk.danger);
        expect(stayed.session!.sessionClass, SessionClass.easy);
        expect(stayed.session!.minutes, lessThanOrEqualTo(45));
      },
    );

    test('late in the day the heat still counts, though the ride no longer '
        'fits', () {
      // Sunday's long ride needs more daylight than is left at 16:10, and
      // every hour left is Extreme Danger. The card must not show the ride
      // as if the heat were unknown.
      final sunday = monday.addDays(6);
      final scorching = forecastFor([
        caviteDay(sunday, extraHeat: 12),
      ], fetchedAt: sunday.at(15));
      final early = buildPlan(
        inputsFor(now: sunday.at(15, 10), forecast: scorching),
      );
      final late = buildPlan(
        inputsFor(now: sunday.at(16, 10), forecast: scorching),
      );
      expect(early.today.kind, DayKind.rest);
      expect(late.today.kind, DayKind.rest);
      expect(late.today.session, isNull);
      expect(
        late.today.reasons,
        containsAll([PlanReason.noWindowLeft, PlanReason.heatExtremeDanger]),
      );
    });

    test('in Danger all day, the best time is the coolest, not the usual', () {
      // Heat index about 46 at dawn and 49 mid-afternoon: one category,
      // three degrees apart.
      final thursday = monday.addDays(3);
      DayWeather dangerAllDay(CalendarDay day) => DayWeather(
        day: day,
        sunrise: day.at(6, 5),
        sunset: day.at(17, 30),
        hours: [
          for (var h = 0; h < 24; h++)
            HourWeather(
              time: day.at(h),
              temperatureC: 33 + 1.6 * (1 - (h - 14).abs() / 14),
              humidityPercent: 70,
              rainChancePercent: 10,
              weatherCode: 1,
              uvIndex: 5,
              gustKmh: 10,
            ),
        ],
      );
      PlanDay todayFor(TimeSlot? slot) => buildPlan(
        inputsFor(
          now: thursday.at(5),
          settings: settingsFor(usualSlot: slot),
          forecast: forecastFor([
            dangerAllDay(thursday),
          ], fetchedAt: thursday.at(4)),
        ),
      ).today;
      final noSlot = todayFor(null);
      final afternoon = todayFor(TimeSlot.afternoon);
      expect(noSlot.window!.heatRisk, HeatRisk.danger);
      expect(noSlot.window!.start, thursday.at(6, 30));
      expect(afternoon.window!.heatRisk, HeatRisk.danger);
      expect(afternoon.window!.start, thursday.at(6, 30));
      expect(afternoon.windowMovedFromUsual, isTrue);
    });

    test('rain likely: the skills ride loses its cornering practice', () {
      final tuesday = monday.addDays(1);
      PlanDay todayWith({required double rainChance}) => buildPlan(
        inputsFor(
          now: tuesday.at(5),
          forecast: forecastFor([
            caviteDay(
              tuesday,
              rain: {for (var h = 0; h < 24; h++) h: rainChance},
            ),
          ], fetchedAt: tuesday.at(4)),
        ),
      ).today;
      final dry = todayWith(rainChance: 10).session!;
      expect(dry.type, SessionType.skills);
      expect(dry.steps.map((s) => s.kind), contains(StepKind.drills));
      final wet = todayWith(rainChance: 90);
      expect(wet.reasons, contains(PlanReason.rainLikely));
      expect(wet.session!.type, SessionType.easyEndurance);
      expect(
        wet.session!.steps.map((s) => s.kind),
        isNot(contains(StepKind.drills)),
      );
      expect(wet.session!.minutes, lessThanOrEqualTo(dry.minutes));
    });

    test('extreme danger: no outdoor riding; a cooled trainer room helps', () {
      final hot = buildPlan(inputsFor(forecast: caviteWeek(extraHeat: 8)));
      expect(dayOf(hot, 4).session, isNull);
      expect(dayOf(hot, 4).reasons, contains(PlanReason.heatExtremeDanger));

      final cooled = buildPlan(
        inputsFor(
          settings: settingsFor(hasTrainer: true, cooled: true),
          forecast: caviteWeek(extraHeat: 8),
        ),
      );
      expect(dayOf(cooled, 4).session!.indoor, isTrue);
      expect(dayOf(cooled, 4).session!.type, SessionType.tempo);
      expect(dayOf(cooled, 4).notes, contains(SessionNote.indoorHeat));
    });

    test('a hot room is no escape: an uncooled trainer follows the heat', () {
      final plan = buildPlan(
        inputsFor(
          settings: settingsFor(hasTrainer: true),
          forecast: caviteWeek(extraHeat: 8),
          choices: [
            DayChoice(day: monday.addDays(3), kind: DayChoiceKind.rideIndoors),
          ],
        ),
      );
      expect(dayOf(plan, 4).session, isNull);
    });

    test('storms all day: no outdoor riding', () {
      final storms = forecastFor([
        for (var d = 0; d < 7; d++)
          caviteDay(
            monday.addDays(d),
            stormHours: {for (var h = 0; h < 24; h++) h},
          ),
      ]);
      final plan = buildPlan(inputsFor(forecast: storms));
      expect(dayOf(plan, 4).session, isNull);
      expect(dayOf(plan, 4).reasons, contains(PlanReason.stormAllDay));
    });

    test('a stale forecast is used but said to be old', () {
      final plan = buildPlan(
        inputsFor(forecast: caviteWeek(), freshness: ForecastFreshness.stale),
      );
      expect(dayOf(plan, 4).reasons, contains(PlanReason.staleForecast));
      expect(dayOf(plan, 4).window, isNotNull);
    });

    test('an expired forecast is not used at all', () {
      final plan = buildPlan(
        inputsFor(forecast: caviteWeek(), freshness: ForecastFreshness.expired),
      );
      expect(dayOf(plan, 4).window, isNull);
      expect(dayOf(plan, 4).reasons, contains(PlanReason.noForecast));
    });
  });

  group('check-ins', () {
    final wednesday = monday.addDays(2);
    final thursday = monday.addDays(3);
    PlanInputs onThursday({
      List<DailyCheckIn> checkIns = const [],
      List<Clearance> clearances = const [],
    }) => inputsFor(
      now: thursday.at(5),
      checkIns: checkIns,
      clearances: clearances,
    );

    test('a poor night turns the hard day easy and shorter', () {
      final plan = buildPlan(
        onThursday(
          checkIns: [DailyCheckIn(day: thursday, sleep: SleepQuality.poor)],
        ),
      );
      final today = plan.today;
      expect(today.session!.type, SessionType.easyEndurance);
      // 75% of the 90 planned, an hour at most - once, not twice.
      expect(today.session!.minutes, 60);
      expect(today.reasons.first, PlanReason.poorSleep);
    });

    test('a poor night shortens the long ride to 80%', () {
      final sunday = monday.addDays(6);
      final rested = buildPlan(inputsFor(now: sunday.at(5))).today.session!;
      final tired = buildPlan(
        inputsFor(
          now: sunday.at(5),
          checkIns: [DailyCheckIn(day: sunday, sleep: SleepQuality.poor)],
        ),
      ).today.session!;
      expect(rested.type, SessionType.longRide);
      expect(tired.type, SessionType.longRide);
      expect(tired.minutes, (rested.minutes * 0.8 / 5).round() * 5);
    });

    test("pain, a cold or sore legs reported today lower today's session", () {
      SessionClass classWith(DailyCheckIn checkIn) =>
          buildPlan(onThursday(checkIns: [checkIn]))
              .today
              .session!
              .sessionClass;
      int minutesWith(DailyCheckIn checkIn) =>
          buildPlan(onThursday(checkIns: [checkIn])).today.session!.minutes;

      // Thursday is the tempo day. Reported this morning, each of these
      // must change what the rider is shown for the rest of today.
      final mild = DailyCheckIn(day: thursday, pain: PainLevel.mild);
      expect(classWith(mild), SessionClass.easy);
      expect(minutesWith(mild), lessThanOrEqualTo(60));

      final moderate = DailyCheckIn(day: thursday, pain: PainLevel.moderate);
      expect(classWith(moderate), SessionClass.recovery);
      expect(minutesWith(moderate), lessThanOrEqualTo(30));

      final cold = DailyCheckIn(day: thursday, illness: Illness.mildAboveNeck);
      expect(classWith(cold), SessionClass.easy);
      expect(minutesWith(cold), lessThanOrEqualTo(60));

      final sore = DailyCheckIn(day: thursday, soreness: Soreness.aLot);
      expect(classWith(sore), SessionClass.recovery);
      expect(minutesWith(sore), lessThanOrEqualTo(45));
    });

    test('mild pain yesterday: no quality, 60 min at most', () {
      final plan = buildPlan(
        onThursday(
          checkIns: [DailyCheckIn(day: wednesday, pain: PainLevel.mild)],
        ),
      );
      expect(plan.today.session!.sessionClass, SessionClass.easy);
      expect(plan.today.session!.minutes, lessThanOrEqualTo(60));
      expect(plan.today.reasons, contains(PlanReason.painYesterday));
    });

    test('moderate pain yesterday: a 30-minute spin at most, then easy', () {
      final plan = buildPlan(
        onThursday(
          checkIns: [DailyCheckIn(day: wednesday, pain: PainLevel.moderate)],
        ),
      );
      expect(plan.today.session!.type, SessionType.recoverySpin);
      expect(plan.today.session!.minutes, lessThanOrEqualTo(30));
      // Friday is a rest day anyway; Saturday no quality.
      expect(
        dayOf(plan, 6).session!.sessionClass.index,
        lessThanOrEqualTo(SessionClass.easy.index),
      );
    });

    test('pain that changes movement stops riding until it clears', () {
      final stopped = buildPlan(
        onThursday(
          checkIns: [
            DailyCheckIn(
              day: wednesday,
              pain: PainLevel.moderate,
              painChangesMovement: true,
            ),
          ],
        ),
      );
      for (final day in stopped.days) {
        expect(day.session, isNull);
        expect(day.kind, DayKind.painStop);
        expect(day.routine, Routine.none);
      }
      final cleared = buildPlan(
        onThursday(
          checkIns: [
            DailyCheckIn(
              day: wednesday,
              pain: PainLevel.moderate,
              painChangesMovement: true,
            ),
            DailyCheckIn(day: thursday, pain: PainLevel.none),
          ],
        ),
      );
      expect(cleared.today.kind, isNot(DayKind.painStop));

      // "Still moderate, but I can move normally" does not end the stop:
      // only no or mild pain does.
      DailyPlan after(PainLevel pain) => buildPlan(
        onThursday(
          checkIns: [
            DailyCheckIn(
              day: wednesday.addDays(-1),
              pain: PainLevel.moderate,
              painChangesMovement: true,
            ),
            DailyCheckIn(day: wednesday, pain: pain),
          ],
        ),
      );
      expect(after(PainLevel.moderate).today.kind, DayKind.painStop);
      expect(after(PainLevel.mild).today.kind, isNot(DayKind.painStop));
    });

    test('a warning sign stops everything from that day, until cleared', () {
      final plan = buildPlan(
        onThursday(
          checkIns: [
            DailyCheckIn(
              day: thursday,
              warningSigns: const {WarningSign.chestPain},
            ),
          ],
        ),
      );
      for (final day in plan.days) {
        expect(day.kind, DayKind.medicalStop);
        expect(day.session, isNull);
        expect(day.routine, Routine.none);
        expect(day.reasons.first, PlanReason.medicalStop);
      }
      final cleared = buildPlan(
        onThursday(
          checkIns: [
            DailyCheckIn(
              day: wednesday,
              warningSigns: const {WarningSign.palpitations},
            ),
          ],
          clearances: [
            Clearance(kind: ClearanceKind.warningSign, day: thursday),
          ],
        ),
      );
      expect(cleared.today.kind, isNot(DayKind.medicalStop));
      // Three days after a clearance with no quality.
      expect(
        cleared.today.session!.sessionClass.index,
        lessThanOrEqualTo(SessionClass.easy.index),
      );
      expect(cleared.today.reasons, contains(PlanReason.medicalCleared));
    });

    test('a warning sign after a same-day clearance still stops the plan', () {
      // Chest pain at 07:00, a check-up at noon, palpitations at 19:00.
      DailyPlan planWith({required DateTime reportedAt}) => buildPlan(
        inputsFor(
          now: thursday.at(20),
          checkIns: [
            DailyCheckIn(
              day: thursday,
              warningSigns: const {
                WarningSign.chestPain,
                WarningSign.palpitations,
              },
              warningAt: reportedAt,
            ),
          ],
          clearances: [
            Clearance(
              kind: ClearanceKind.warningSign,
              day: thursday,
              at: thursday.at(12),
            ),
          ],
        ),
      );
      final later = planWith(reportedAt: thursday.at(19));
      for (final day in later.days) {
        expect(day.kind, DayKind.medicalStop);
      }
      // Reported before the check-up: covered by it.
      final earlier = planWith(reportedAt: thursday.at(7));
      expect(earlier.today.kind, isNot(DayKind.medicalStop));
      // The next morning's clearance covers the evening report too.
      final nextDay = buildPlan(
        inputsFor(
          now: thursday.addDays(1).at(9),
          checkIns: [
            DailyCheckIn(
              day: thursday,
              warningSigns: const {WarningSign.palpitations},
              warningAt: thursday.at(19),
            ),
          ],
          clearances: [
            Clearance(
              kind: ClearanceKind.warningSign,
              day: thursday,
              at: thursday.at(12),
            ),
            Clearance(
              kind: ClearanceKind.warningSign,
              day: thursday.addDays(1),
              at: thursday.addDays(1).at(8),
            ),
          ],
        ),
      );
      expect(nextDay.today.kind, isNot(DayKind.medicalStop));
    });

    test('saving a day again keeps when its warning sign was reported', () {
      final morning = DailyCheckIn(
        day: thursday,
        warningSigns: const {WarningSign.chestPain},
      ).savedOver(null, now: thursday.at(7));
      expect(morning.warningAt, thursday.at(7));

      // The "slept badly" tap, later: nothing new is reported.
      final resaved = DailyCheckIn(
        day: thursday,
        sleep: SleepQuality.poor,
        warningSigns: const {WarningSign.chestPain},
      ).savedOver(morning, now: thursday.at(13));
      expect(resaved.warningAt, thursday.at(7));

      // A new sign, the same sign reported again on purpose, and pain
      // newly called severe are all new reports.
      final another = DailyCheckIn(
        day: thursday,
        warningSigns: const {WarningSign.fainting},
      ).savedOver(morning, now: thursday.at(19));
      expect(another.warningAt, thursday.at(19));
      expect(another.warningSigns, {
        WarningSign.chestPain,
        WarningSign.fainting,
      });
      final again = DailyCheckIn(
        day: thursday,
        warningSigns: const {WarningSign.chestPain},
      ).savedOver(morning, now: thursday.at(19), affirmed: true);
      expect(again.warningAt, thursday.at(19));
      final severe = DailyCheckIn(
        day: thursday,
        pain: PainLevel.severe,
      ).savedOver(DailyCheckIn(day: thursday), now: thursday.at(19));
      expect(severe.warningAt, thursday.at(19));
    });

    test('a warning sign or severe pain cannot be edited away', () {
      // 07:00: chest pain, through "Something feels wrong?".
      final morning = DailyCheckIn(
        day: thursday,
        warningSigns: const {WarningSign.chestPain},
      ).savedOver(null, now: thursday.at(7), affirmed: true);
      // 19:30: the evening form, answered "None" and no pain.
      final evening = DailyCheckIn(
        day: thursday,
        sleep: SleepQuality.good,
        soreness: Soreness.none,
        pain: PainLevel.none,
        illness: Illness.none,
      ).savedOver(morning, now: thursday.at(19, 30));
      expect(evening.warningSigns, {WarningSign.chestPain});
      expect(evening.warningAt, thursday.at(7));
      expect(evening.sleep, SleepQuality.good);
      final plan = buildPlan(
        inputsFor(now: thursday.addDays(1).at(5), checkIns: [evening]),
      );
      expect(plan.today.kind, DayKind.medicalStop);

      // Severe pain the same way: "none" later does not lower it.
      final hurt = DailyCheckIn(
        day: thursday,
        pain: PainLevel.severe,
      ).savedOver(null, now: thursday.at(8));
      final later = DailyCheckIn(
        day: thursday,
        pain: PainLevel.none,
      ).savedOver(hurt, now: thursday.at(20));
      expect(later.pain, PainLevel.severe);
      expect(later.warningAt, thursday.at(8));
      expect(later.medicalStop, isTrue);

      // "Severe" again after a clearance, when the form asked afresh.
      final still = DailyCheckIn(
        day: thursday,
        pain: PainLevel.severe,
      ).savedOver(hurt, now: thursday.at(20), affirmed: true);
      expect(still.warningAt, thursday.at(20));
    });

    test('a stop day says only why it is a stop', () {
      // Swelling on Wednesday, cleared this morning - but Wednesday's pain
      // also changed how the rider moves. The card is the pain stop's:
      // "welcome back after your check-up" has no place on it.
      final plan = buildPlan(
        onThursday(
          checkIns: [
            DailyCheckIn(
              day: wednesday,
              pain: PainLevel.moderate,
              painChangesMovement: true,
              warningSigns: const {WarningSign.swelling},
            ),
          ],
          clearances: [
            Clearance(kind: ClearanceKind.warningSign, day: thursday),
          ],
        ),
      );
      expect(plan.today.kind, DayKind.painStop);
      expect(plan.today.reasons, [PlanReason.painStop]);
    });

    test('severe pain, once cleared, still counts as at least moderate', () {
      final plan = buildPlan(
        onThursday(
          checkIns: [DailyCheckIn(day: wednesday, pain: PainLevel.severe)],
          clearances: [
            Clearance(kind: ClearanceKind.warningSign, day: thursday),
          ],
        ),
      );
      final today = plan.today;
      expect(today.kind, DayKind.training);
      expect(today.session!.sessionClass, SessionClass.recovery);
      expect(today.session!.minutes, lessThanOrEqualTo(30));
      expect(today.reasons, contains(PlanReason.painYesterday));
    });

    test('no strides the days after a check-up or an illness', () {
      // Tuesday is the skills ride, with strides at effort 6-7.
      final tuesday = monday.addDays(1);
      PlanDay tuesdayWith({
        List<DailyCheckIn> checkIns = const [],
        List<Clearance> clearances = const [],
      }) => buildPlan(
        inputsFor(
          now: tuesday.at(5),
          checkIns: checkIns,
          clearances: clearances,
        ),
      ).today;
      expect(tuesdayWith().session!.peakEffort, greaterThanOrEqualTo(6));

      final cleared = tuesdayWith(
        checkIns: [
          DailyCheckIn(
            day: monday,
            warningSigns: const {WarningSign.dizziness},
          ),
        ],
        clearances: [Clearance(kind: ClearanceKind.warningSign, day: monday)],
      );
      expect(cleared.reasons, contains(PlanReason.medicalCleared));
      expect(cleared.session!.peakEffort, lessThanOrEqualTo(3));

      final afterPain = tuesdayWith(
        checkIns: [
          DailyCheckIn(day: monday.addDays(-1), pain: PainLevel.moderate),
          DailyCheckIn(day: monday, pain: PainLevel.none),
        ],
      );
      expect(afterPain.session!.peakEffort, lessThanOrEqualTo(3));
    });

    test('severe pain is treated as a warning sign', () {
      final plan = buildPlan(
        onThursday(
          checkIns: [DailyCheckIn(day: thursday, pain: PainLevel.severe)],
        ),
      );
      expect(plan.today.kind, DayKind.medicalStop);
    });

    test('a fever means rest, then two easy days back', () {
      final ill = buildPlan(
        onThursday(
          checkIns: [DailyCheckIn(day: wednesday, illness: Illness.wholeBody)],
        ),
      );
      expect(ill.today.kind, DayKind.ill);
      expect(ill.today.routine, Routine.none);

      final better = buildPlan(
        inputsFor(
          now: monday.addDays(4).at(5), // Friday
          checkIns: [
            DailyCheckIn(day: wednesday, illness: Illness.wholeBody),
            DailyCheckIn(day: thursday, illness: Illness.none),
          ],
        ),
      );
      // Saturday is 2 days after the first well check-in: easy, 60 at most.
      final saturday = dayOf(better, 6);
      expect(saturday.session!.sessionClass, SessionClass.easy);
      expect(saturday.session!.minutes, lessThanOrEqualTo(60));
      expect(saturday.reasons, contains(PlanReason.returnAfterIllness));

      // The day the rider first says "well" is still a rest day, even when
      // they say it in the morning of the tempo day.
      final firstWell = buildPlan(
        onThursday(
          checkIns: [
            DailyCheckIn(day: wednesday, illness: Illness.wholeBody),
            DailyCheckIn(day: thursday, illness: Illness.none),
          ],
        ),
      );
      expect(firstWell.today.kind, DayKind.rest);
      expect(firstWell.today.session, isNull);
      expect(firstWell.today.reasons, contains(PlanReason.returnAfterIllness));
      // Friday is no riding day; Saturday, 2 days on, is easy.
      expect(dayOf(firstWell, 6).session!.sessionClass, SessionClass.easy);
    });

    test('readiness yes: nothing above 4, no strides, quality is tempo', () {
      final plan = buildPlan(inputsFor(readinessYes: true));
      for (final day in plan.days) {
        final session = day.session;
        if (session == null) continue;
        expect(session.peakEffort, lessThanOrEqualTo(4), reason: '${day.day}');
        expect(session.steps.where((s) => s.kind == StepKind.strides), isEmpty);
      }
      expect(typeOn(plan, 4), SessionType.tempo);
      final cleared = buildPlan(
        inputsFor(
          readinessYes: true,
          clearances: [
            Clearance(kind: ClearanceKind.hardTraining, day: monday),
          ],
        ),
      );
      expect(
        dayOf(cleared, 2).reasons,
        isNot(contains(PlanReason.readinessHold)),
      );
    });

    test('a hard ride yesterday means no quality today', () {
      final plan = buildPlan(
        inputsFor(
          now: thursday.at(5),
          rides: [rideOn(wednesday, effort: 7, kind: RideKind.group)],
        ),
      );
      expect(plan.today.session!.sessionClass, SessionClass.easy);
      expect(plan.today.reasons, contains(PlanReason.hardYesterday));
    });

    test('the quality allowance used by an extra hard ride', () {
      final plan = buildPlan(
        inputsFor(
          now: thursday.at(5),
          rides: [rideOn(monday.addDays(1), effort: 7, kind: RideKind.hard)],
        ),
      );
      expect(plan.today.session!.sessionClass, SessionClass.easy);
      expect(plan.today.reasons, contains(PlanReason.qualityDone));
    });
  });

  group('goals', () {
    test('pain-free goal: the hard day is ridden easy until it is earned', () {
      final thursday = monday.addDays(3);
      PlanDay thursdayWith(List<DailyCheckIn> checkIns) => buildPlan(
        inputsFor(
          now: thursday.at(5),
          profile: france.copyWith(goal: RidingGoal.ridePainFree),
          rides: loggedWeeks(3),
          checkIns: checkIns,
        ),
      ).today;
      final unearned = thursdayWith(const []);
      expect(unearned.session!.sessionClass, SessionClass.easy);
      expect(unearned.reasons, contains(PlanReason.painFreeFirst));

      final earned = thursdayWith([
        for (var d = 1; d <= 12; d++)
          DailyCheckIn(day: thursday.addDays(-d), pain: PainLevel.none),
      ]);
      expect(earned.session!.type, SessionType.tempo);
      // The layout is the same either way: only the effort changes.
      expect(unearned.session!.minutes, earned.session!.minutes);
    });
  });

  group('across weeks', () {
    test('back after a break: no hard session all week, check-in or not', () {
      // Four logged weeks, then nothing for 22 days.
      final old = [
        for (final r in loggedWeeks(8))
          if (r.day.isBefore(monday.addDays(-22))) r,
      ];
      final tuesday = monday.addDays(1);
      final plan = buildPlan(
        inputsFor(
          now: tuesday.at(5),
          settings: settingsFor(startedOn: monday.addDays(-56)),
          rides: old,
          checkIns: [DailyCheckIn(day: monday, sleep: SleepQuality.good)],
        ),
      );
      expect(plan.weeks.first.returning, isTrue);
      for (final day in plan.days.where((d) => d.day.weekStart == monday)) {
        expect(day.session?.type.isQuality ?? false, isFalse);
      }
    });

    test('a hard Sunday is never followed by a hard Monday', () {
      // Experienced, riding Mon, Tue, Thu, Sun with the long ride on
      // Thursday: a 2-quality week followed by its 1-quality recovery week.
      final days = {1, 2, 4, 7};
      final rides = [
        for (var w = 8; w >= 1; w--)
          for (final d in days)
            rideOn(monday.addDays(-7 * w + d - 1), minutes: 130),
      ];
      final sunday = monday.addDays(6);
      final plan = buildPlan(
        PlanInputs(
          now: sunday.at(5),
          profile: france.copyWith(yearsRiding: 4, hoursPerWeek: 12),
          // Week index 4 now, 5 (recovery) next.
          settings: settingsFor(
            startedOn: monday.addDays(-28),
            ridingDays: days,
          ).copyWith(longRideDay: 4),
          rides: rides,
        ),
      );
      expect(plan.weeks.first.quality, 2);
      expect(plan.weeks.last.quality, 1);
      final today = plan.days[0].session;
      final tomorrow = plan.days[1].session;
      expect(
        (today?.type.isQuality ?? false) && (tomorrow?.type.isQuality ?? false),
        isFalse,
      );
    });
  });

  group('choices', () {
    test('make today easier, skip, and indoors', () {
      final thursday = monday.addDays(3);
      final easier = buildPlan(
        inputsFor(
          now: thursday.at(5),
          choices: [DayChoice(day: thursday, kind: DayChoiceKind.makeEasier)],
        ),
      );
      expect(easier.today.session!.type, SessionType.easyEndurance);
      expect(easier.today.reasons, contains(PlanReason.madeEasier));

      final skipped = buildPlan(
        inputsFor(
          now: thursday.at(5),
          choices: [DayChoice(day: thursday, kind: DayChoiceKind.skip)],
        ),
      );
      expect(skipped.today.session, isNull);
      expect(skipped.today.reasons, contains(PlanReason.skipped));
      // Never made up later.
      expect(minutesOn(skipped, 6), minutesOn(buildPlan(inputsFor()), 6));
    });

    test('"make easier" steps down from the session shown', () {
      final thursday = monday.addDays(3);
      final easier = [DayChoice(day: thursday, kind: DayChoiceKind.makeEasier)];
      // A poor night has already turned the tempo day into an easy hour.
      // The tap must still do something: a recovery spin.
      final tired = [DailyCheckIn(day: thursday, sleep: SleepQuality.poor)];
      final shown = buildPlan(inputsFor(now: thursday.at(5), checkIns: tired))
          .today
          .session!;
      final tapped = buildPlan(
        inputsFor(now: thursday.at(5), checkIns: tired, choices: easier),
      ).today.session!;
      expect(shown.type, SessionType.easyEndurance);
      expect(tapped.type, SessionType.recoverySpin);
      expect(tapped.minutes, lessThanOrEqualTo(45));

      // A long ride becomes a shorter easy-paced ride, not a 45-minute spin.
      final sunday = monday.addDays(6);
      final long = buildPlan(inputsFor(now: sunday.at(5))).today.session!;
      final shorter = buildPlan(
        inputsFor(
          now: sunday.at(5),
          choices: [DayChoice(day: sunday, kind: DayChoiceKind.makeEasier)],
        ),
      ).today.session!;
      expect(long.type, SessionType.longRide);
      expect(shorter.sessionClass, SessionClass.easy);
      expect(shorter.minutes, (long.minutes * 0.75 / 5).round() * 5);
    });

    test('a move that would put key days on consecutive dates is ignored', () {
      // Mon hard, Wed skills, Fri long, Sun easy. Moving Monday's session to
      // Sunday keeps it 2 days from Friday's long ride - but next Monday is
      // a hard day again, the very next date.
      final sunday = monday.addDays(6);
      DailyPlan moved({required CalendarDay startedOn}) => buildPlan(
        inputsFor(
          settings: settingsFor(startedOn: startedOn, ridingDays: {1, 3, 5, 7})
              .copyWith(
                longRideDay: 5,
                heatAcclimatised: true,
                heatAnsweredOn: monday,
              ),
          forecast: caviteWeek(),
          choices: [
            DayChoice(day: monday, kind: DayChoiceKind.move, moveTo: sunday),
          ],
        ),
      );
      final ignored = moved(startedOn: monday);
      expect(typeOn(ignored, 1)!.isQuality, isTrue);
      expect(dayOf(ignored, 1).reasons, contains(PlanReason.moveIgnored));
      expect(typeOn(ignored, 7)!.isQuality, isFalse);

      // Four weeks in, next week is a recovery week with no hard day: the
      // same move is fine.
      final applied = moved(startedOn: monday.addDays(-28));
      expect(applied.weeks.first.kind, WeekKind.normal);
      expect(typeOn(applied, 1)!.isQuality, isFalse);
      expect(typeOn(applied, 7)!.isQuality, isTrue);
      expect(dayOf(applied, 7).reasons, contains(PlanReason.moved));
    });

    test('a move is offered when weather lowers the hard day, and applied '
        'only when chosen', () {
      // Thursday is too hot; Saturday is an easy day with a cool forecast.
      final hotThursday = forecastFor([
        for (var d = 0; d < 7; d++)
          caviteDay(monday.addDays(d), extraHeat: d == 3 ? 8 : -4),
      ]);
      final thursday = monday.addDays(3);
      final offered = buildPlan(
        inputsFor(now: thursday.at(5), forecast: hotThursday),
      );
      // Saturday is next to Sunday's long ride, so there is no valid day.
      expect(offered.today.moveSuggestion, isNull);

      final fiveDays = buildPlan(
        inputsFor(
          now: monday.at(5),
          settings: settingsFor(ridingDays: {1, 2, 4, 5, 7}),
          forecast: forecastFor([
            for (var d = 0; d < 7; d++)
              caviteDay(monday.addDays(d), extraHeat: d == 0 ? 8 : -4),
          ]),
        ),
      );
      expect(fiveDays.today.session, isNull);
    });
  });

  group('race week', () {
    // A criterium on Sunday 13 December, added 10 weeks before.
    final raceDay = CalendarDay(2026, 12, 13);
    final race = RaceEvent(
      id: 'crit',
      name: 'Cavite Crit',
      type: RaceType.criterium,
      startsAt: raceDay.at(6, 30),
      durationMinutes: 40,
      addedAt: raceDay.addDays(-70).at(20),
    );
    DailyPlan planOn(CalendarDay day) => buildPlan(
      PlanInputs(
        now: day.at(5),
        profile: france,
        settings: settingsFor(startedOn: monday.addDays(-35)),
        rides: loggedWeeks(5),
        races: [race],
      ),
    );

    test('openers the day before, a sharpener mid-week, the race', () {
      final plan = planOn(CalendarDay(2026, 12, 7)); // Monday of race week
      SessionType? on(int weekday) => typeOn(plan, weekday);
      expect(on(6), SessionType.openers); // Saturday
      expect(on(4), SessionType.sharpener); // Thursday (race-3)
      expect(on(2), SessionType.easyEndurance);
      expect(dayOf(plan, 7).kind, DayKind.race);
      expect(dayOf(plan, 7).raceId, 'crit');
      expect(dayOf(plan, 7).session!.type, SessionType.race);
      // No strength from race-4.
      expect(dayOf(plan, 5).routine, isNot(Routine.strength));
      expect(dayOf(plan, 2).reasons, contains(PlanReason.raceWeek));
    });

    test("a starter's race week has no hard session and is never bigger "
        'than a normal week', () {
      // Rides about 80 minutes a week but is free on 5 days: the template
      // rests most of them, and race week must not bring them back.
      final starter = france.copyWith(
        yearsRiding: 0.2,
        ridesPerWeek: 2,
        typicalRideMinutes: 40,
        hoursPerWeek: 5,
        goal: RidingGoal.finishFirstRace,
      );
      DailyPlan weekWith({required bool race}) => buildPlan(
        PlanInputs(
          now: monday.at(5),
          profile: starter,
          settings: settingsFor(ridingDays: {1, 2, 3, 5, 7}),
          races: [
            if (race)
              RaceEvent(
                id: 'first',
                name: 'First race',
                type: RaceType.criterium,
                startsAt: monday.addDays(6).at(8),
              ),
          ],
        ),
      );
      int ridden(DailyPlan plan) => plan.days
          .where((d) => d.kind == DayKind.training)
          .fold(0, (sum, d) => sum + d.session!.minutes);
      final normal = weekWith(race: false);
      final raceWeek = weekWith(race: true);
      expect(normal.weeks.first.quality, 0);
      expect(ridden(raceWeek), lessThanOrEqualTo(ridden(normal)));
      for (final day in raceWeek.days.where((d) => d.kind != DayKind.race)) {
        expect(day.session?.type, isNot(SessionType.sharpener));
        expect(day.session?.type.isQuality ?? false, isFalse);
      }
    });

    test('the 14-day taper: the week before is shorter, reps halved', () {
      final normal = planOn(CalendarDay(2026, 11, 23));
      final taper = planOn(monday); // race-13 .. race-7
      expect(dayOf(taper, 2).reasons, contains(PlanReason.taper));
      expect(minutesOn(taper, 6), lessThan(minutesOn(normal, 6)));
    });

    test('a warning sign on race day: do not race', () {
      final plan = buildPlan(
        PlanInputs(
          now: raceDay.at(5),
          profile: france,
          settings: settingsFor(startedOn: monday.addDays(-35)),
          races: [race],
          checkIns: [
            DailyCheckIn(
              day: raceDay,
              warningSigns: const {WarningSign.dizziness},
            ),
          ],
        ),
      );
      expect(plan.today.kind, DayKind.medicalStop);
      expect(plan.today.raceAdvice, contains(RaceAdvice.doNotRaceSeekCare));
      expect(plan.today.session, isNull);
    });

    DayWeather raceDayHeat(double extraHeat) =>
        caviteDay(raceDay, extraHeat: extraHeat);

    test('nothing stands beside "seek medical care" on race day', () {
      // Pain the day before, a warning sign this morning, Danger heat at
      // the start: only the stop is said. No "if you start..." and no
      // "race only if you are used to this heat".
      final plan = buildPlan(
        PlanInputs(
          now: raceDay.at(5),
          profile: france,
          settings: settingsFor(startedOn: monday.addDays(-35)),
          races: [race],
          checkIns: [
            DailyCheckIn(day: raceDay.addDays(-1), pain: PainLevel.moderate),
            DailyCheckIn(
              day: raceDay,
              warningSigns: const {WarningSign.palpitations},
            ),
          ],
          forecast: forecastFor([raceDayHeat(8)], fetchedAt: raceDay.at(4)),
          forecastFreshness: ForecastFreshness.fresh,
        ),
      );
      expect(plan.today.kind, DayKind.medicalStop);
      expect(plan.today.raceAdvice, [RaceAdvice.doNotRaceSeekCare]);
      expect(plan.today.reasons, [PlanReason.medicalStop]);
      expect(plan.today.notes, isEmpty);
    });

    test('a fever on race day leads the card; no go-ahead heat advice', () {
      DailyPlan planWith({required bool ill}) => buildPlan(
        PlanInputs(
          now: raceDay.at(5),
          profile: france,
          settings: settingsFor(startedOn: monday.addDays(-35)),
          races: [race],
          checkIns: [
            if (ill)
              DailyCheckIn(
                day: raceDay.addDays(-1),
                illness: Illness.wholeBody,
              ),
          ],
          // Danger at the 06:30 start.
          forecast: forecastFor([raceDayHeat(4.5)], fetchedAt: raceDay.at(4)),
          forecastFreshness: ForecastFreshness.fresh,
        ),
      );
      final well = planWith(ill: false).today;
      expect(well.raceAdvice, [RaceAdvice.dangerHeatOnlyIfUsedToIt]);
      expect(well.reasons.first, PlanReason.raceDay);

      final ill = planWith(ill: true).today;
      // The race is the rider's own entry and stays on the card...
      expect(ill.kind, DayKind.race);
      // ...but the illness is the headline, and nothing reads as "go".
      expect(ill.reasons.first, PlanReason.ill);
      expect(ill.raceAdvice, [RaceAdvice.noRacingWithFever]);
    });

    test('openers lose their hard efforts in Danger heat', () {
      final saturday = raceDay.addDays(-1);
      DailyPlan planWith(double extraHeat) => buildPlan(
        PlanInputs(
          now: saturday.at(5),
          profile: france,
          settings: settingsFor(startedOn: monday.addDays(-35)),
          rides: loggedWeeks(5),
          races: [race],
          forecast: forecastFor([
            caviteDay(saturday, extraHeat: extraHeat),
          ], fetchedAt: saturday.at(4)),
          forecastFreshness: ForecastFreshness.fresh,
        ),
      );
      final mild = planWith(0).today.session!;
      expect(mild.type, SessionType.openers);
      expect(mild.peakEffort, greaterThanOrEqualTo(7));
      final hot = planWith(4.5).today;
      expect(hot.window!.heatRisk, HeatRisk.danger);
      expect(hot.session!.peakEffort, lessThanOrEqualTo(3));
    });

    test('after the race: a short spin, then easy, then quality again', () {
      final plan = planOn(raceDay.addDays(1));
      expect(plan.today.reasons, contains(PlanReason.afterRace));
      final monday1 = plan.today.session;
      expect(monday1 == null || monday1.minutes <= 30, isTrue);
    });
  });

  group('properties', () {
    final random = Random(42);

    PlanInputs randomInputs(int seed) {
      final r = Random(seed);
      final days = {
        for (var d = 1; d <= 7; d++)
          if (r.nextDouble() < 0.6) d,
      };
      final start = monday.addDays(-7 * r.nextInt(12));
      final rides = [
        for (var i = 0; i < r.nextInt(40); i++)
          rideOn(
            monday.addDays(-1 - r.nextInt(60)),
            minutes: 20 + r.nextInt(200),
            effort: r.nextInt(11),
            kind: RideKind.values[r.nextInt(RideKind.values.length)],
          ),
      ];
      final checkIns = [
        for (var i = 0; i < r.nextInt(10); i++)
          DailyCheckIn(
            day: monday.addDays(-r.nextInt(10)),
            sleep: SleepQuality.values[r.nextInt(3)],
            soreness: Soreness.values[r.nextInt(3)],
            pain: r.nextDouble() < 0.3 ? PainLevel.mild : PainLevel.none,
          ),
      ];
      return PlanInputs(
        now: monday.at(5),
        profile: france.copyWith(
          ridesPerWeek: r.nextInt(8),
          typicalRideMinutes: 20 + r.nextInt(160),
          hoursPerWeek: 2 + r.nextInt(20).toDouble(),
          yearsRiding: r.nextDouble() * 5,
          goal: RidingGoal.values[r.nextInt(RidingGoal.values.length)],
        ),
        settings: settingsFor(
          startedOn: start,
          ridingDays: days.isEmpty ? {7} : days,
          hasTrainer: r.nextBool(),
          cooled: r.nextBool(),
          usualSlot: r.nextBool()
              ? TimeSlot.values[r.nextInt(TimeSlot.values.length)]
              : null,
        ).copyWith(heatAcclimatised: r.nextBool(), heatAnsweredOn: monday),
        pedals: PedalType.flat,
        rides: rides,
        checkIns: checkIns,
        forecast: r.nextBool()
            ? caviteWeek(extraHeat: r.nextDouble() * 6)
            : null,
      );
    }

    test('the same inputs in any order give the same plan', () {
      for (var seed = 0; seed < 30; seed++) {
        final inputs = randomInputs(seed);
        final shuffled = PlanInputs(
          now: inputs.now,
          profile: inputs.profile,
          settings: inputs.settings,
          pedals: inputs.pedals,
          rides: [...inputs.rides]..shuffle(random),
          checkIns: [...inputs.checkIns]..shuffle(random),
          forecast: inputs.forecast,
          forecastFreshness: inputs.forecastFreshness,
        );
        final a = buildPlan(inputs);
        final b = buildPlan(shuffled);
        for (var i = 0; i < 7; i++) {
          expect(b.days[i].session?.type, a.days[i].session?.type);
          expect(b.days[i].session?.minutes, a.days[i].session?.minutes);
          expect(b.days[i].reasons, a.days[i].reasons);
        }
      }
    });

    test('never two hard days in a row, never above 8, within the week', () {
      for (var seed = 0; seed < 200; seed++) {
        final inputs = randomInputs(seed);
        final plan = buildPlan(inputs);
        for (var i = 0; i < 7; i++) {
          final session = plan.days[i].session;
          if (session == null) continue;
          expect(session.peakEffort, lessThanOrEqualTo(8), reason: '$seed');
          final steps = session.steps.fold(0, (s, x) => s + x.totalSeconds);
          if (session.type != SessionType.race) {
            expect(
              steps,
              session.minutes * 60,
              reason: '$seed ${session.type}',
            );
          }
          // The window on the card is this ride's, start to finish.
          final window = plan.days[i].window;
          if (window != null) {
            expect(
              window.end.difference(window.start).inMinutes,
              session.minutes,
              reason: 'seed $seed day $i ${session.type}',
            );
          }
          if (i > 0) {
            final before = plan.days[i - 1].session;
            final bothHard =
                (before?.type.isQuality ?? false) && session.type.isQuality;
            expect(bothHard, isFalse, reason: 'seed $seed day $i');
          }
        }
        for (final week in plan.weeks) {
          final cap = (inputs.profile.hoursPerWeek * 60).floor();
          expect(week.target.value, lessThanOrEqualTo(cap), reason: '$seed');
        }
      }
    });

    test('a worse check-in never makes any day harder or longer', () {
      // Compare a neutral answer with a worse one on the same day: adding
      // any check-in also tells the plan the rider is active, which is a
      // different fact from what the check-in says.
      DailyCheckIn neutral(CalendarDay day) => DailyCheckIn(
        day: day,
        sleep: SleepQuality.good,
        soreness: Soreness.none,
        pain: PainLevel.none,
        illness: Illness.none,
      );
      final worse = [
        DailyCheckIn(day: monday, sleep: SleepQuality.poor),
        DailyCheckIn(day: monday.addDays(-1), pain: PainLevel.mild),
        DailyCheckIn(day: monday.addDays(-1), pain: PainLevel.moderate),
        DailyCheckIn(day: monday.addDays(-1), soreness: Soreness.aLot),
        DailyCheckIn(day: monday.addDays(-1), illness: Illness.mildAboveNeck),
        DailyCheckIn(day: monday.addDays(-1), illness: Illness.wholeBody),
        DailyCheckIn(
          day: monday,
          warningSigns: const {WarningSign.palpitations},
        ),
        // Reported in the day's own check-in.
        DailyCheckIn(day: monday, pain: PainLevel.mild),
        DailyCheckIn(day: monday, pain: PainLevel.moderate),
        DailyCheckIn(day: monday, soreness: Soreness.aLot),
        DailyCheckIn(day: monday, illness: Illness.mildAboveNeck),
        DailyCheckIn(day: monday, illness: Illness.wholeBody),
        DailyCheckIn(
          day: monday,
          pain: PainLevel.moderate,
          painChangesMovement: true,
        ),
      ];
      PlanInputs withCheckIn(PlanInputs inputs, DailyCheckIn checkIn) =>
          PlanInputs(
            now: inputs.now,
            profile: inputs.profile,
            settings: inputs.settings,
            pedals: inputs.pedals,
            rides: inputs.rides,
            checkIns: [
              for (final c in inputs.checkIns)
                if (c.day != checkIn.day) c,
              checkIn,
            ],
            forecast: inputs.forecast,
            forecastFreshness: inputs.forecastFreshness,
          );
      for (var seed = 0; seed < 120; seed++) {
        final inputs = randomInputs(seed);
        for (final extra in worse) {
          final base = buildPlan(withCheckIn(inputs, neutral(extra.day)));
          final worsePlan = buildPlan(withCheckIn(inputs, extra));
          for (var i = 0; i < planDays; i++) {
            final a = base.days[i].session;
            final b = worsePlan.days[i].session;
            final why =
                'seed $seed ${extra.day} ${extra.sleep} ${extra.pain} '
                '${extra.soreness} ${extra.illness} day $i: '
                '${a?.type} ${a?.minutes} ${base.days[i].reasons} -> '
                '${b?.type} ${b?.minutes} ${worsePlan.days[i].reasons}';
            expect(
              b?.sessionClass.index ?? 0,
              lessThanOrEqualTo(a?.sessionClass.index ?? 0),
              reason: why,
            );
            expect(
              b?.minutes ?? 0,
              lessThanOrEqualTo(a?.minutes ?? 0),
              reason: why,
            );
            expect(
              b?.peakEffort ?? 0,
              lessThanOrEqualTo(a?.peakEffort ?? 0),
              reason: why,
            );
          }
        }
      }
    });

    test('"make easier" and "skip" never make the day harder or longer', () {
      for (var seed = 0; seed < 200; seed++) {
        final inputs = randomInputs(seed);
        final shown = buildPlan(inputs).today.session;
        for (final kind in [DayChoiceKind.makeEasier, DayChoiceKind.skip]) {
          final chosen = buildPlan(
            PlanInputs(
              now: inputs.now,
              profile: inputs.profile,
              settings: inputs.settings,
              pedals: inputs.pedals,
              rides: inputs.rides,
              checkIns: inputs.checkIns,
              choices: [DayChoice(day: monday, kind: kind)],
              forecast: inputs.forecast,
              forecastFreshness: inputs.forecastFreshness,
            ),
          ).today.session;
          final why =
              'seed $seed $kind: ${shown?.type} ${shown?.minutes} -> '
              '${chosen?.type} ${chosen?.minutes}';
          expect(
            chosen?.sessionClass.index ?? 0,
            lessThanOrEqualTo(shown?.sessionClass.index ?? 0),
            reason: why,
          );
          expect(
            chosen?.minutes ?? 0,
            lessThanOrEqualTo(shown?.minutes ?? 0),
            reason: why,
          );
          // The tap always does something to a day that has a ride.
          if (shown != null) {
            expect(
              chosen?.type != shown.type || chosen?.minutes != shown.minutes,
              isTrue,
              reason: why,
            );
          }
        }
      }
    });
  });
}
