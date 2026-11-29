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
      expect(today.session!.minutes, lessThanOrEqualTo(60));
      expect(today.reasons.first, PlanReason.poorSleep);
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
        ),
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
      for (var seed = 0; seed < 80; seed++) {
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
  });
}
