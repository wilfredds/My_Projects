import 'package:flutter_test/flutter_test.dart';
import 'package:ride_doctor/core/database/app_database.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/data/drift_plan_repository.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';

import '../../helpers/test_database.dart';

final day = CalendarDay(2026, 11, 30);

void main() {
  late AppDatabase database;
  late DriftPlanRepository repository;
  late FakeClock clock;

  setUp(() {
    database = newTestDatabase();
    clock = FakeClock();
    repository = DriftPlanRepository(
      database,
      clock: clock.call,
      newId: sequentialIds(),
    );
  });

  tearDown(() => database.close());

  group('rides', () {
    test('round-trip, in day order, and can be edited and deleted', () async {
      final later = CompletedRide(
        id: 'b',
        day: day.addDays(1),
        minutes: 60,
        effort: 4,
        kind: RideKind.tempo,
      );
      final earlier = CompletedRide(
        id: 'a',
        day: day,
        minutes: 95,
        effort: 3,
        kind: RideKind.long,
        indoor: true,
      );
      await repository.saveRide(later);
      await repository.saveRide(earlier);

      final rides = await repository.watchRides().first;
      expect(rides.map((r) => r.id), ['a', 'b']);
      expect(rides.first.minutes, 95);
      expect(rides.first.indoor, isTrue);
      expect(rides.first.kind, RideKind.long);

      await repository.saveRide(
        CompletedRide(
          id: 'a',
          day: day,
          minutes: 100,
          effort: 4,
          kind: RideKind.long,
        ),
      );
      expect((await repository.watchRides().first).first.minutes, 100);

      await repository.deleteRide('a');
      expect((await repository.watchRides().first).map((r) => r.id), ['b']);
    });

    test('refuses impossible rides', () {
      expect(
        () => repository.saveRide(
          CompletedRide(
            id: 'x',
            day: day,
            minutes: 0,
            effort: 3,
            kind: RideKind.easy,
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => repository.saveRide(
          CompletedRide(
            id: 'x',
            day: day,
            minutes: 30,
            effort: 11,
            kind: RideKind.easy,
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  group('check-ins', () {
    test('one per day: saving again replaces it', () async {
      await repository.saveCheckIn(
        DailyCheckIn(day: day, sleep: SleepQuality.poor),
      );
      await repository.saveCheckIn(
        DailyCheckIn(
          day: day,
          sleep: SleepQuality.poor,
          soreness: Soreness.aLittle,
          pain: PainLevel.moderate,
          painChangesMovement: true,
          illness: Illness.mildAboveNeck,
          warningSigns: const {WarningSign.palpitations, WarningSign.chestPain},
        ),
      );
      final checkIns = await repository.watchCheckIns().first;
      expect(checkIns, hasLength(1));
      final c = checkIns.single;
      expect(c.day, day);
      expect(c.sleep, SleepQuality.poor);
      expect(c.soreness, Soreness.aLittle);
      expect(c.pain, PainLevel.moderate);
      expect(c.painChangesMovement, isTrue);
      expect(c.illness, Illness.mildAboveNeck);
      expect(c.warningSigns, {WarningSign.chestPain, WarningSign.palpitations});
      expect(c.medicalStop, isTrue);
    });

    test('a warning sign cannot be saved away, whatever comes later', () async {
      // Morning: "Something feels wrong?".
      final reportedAt = clock.now;
      await repository.reportWarningSigns(day, {WarningSign.chestPain});
      // Evening: the form, answered "None" to warning signs.
      clock.advance(const Duration(hours: 12));
      await repository.saveCheckIn(
        DailyCheckIn(
          day: day,
          sleep: SleepQuality.good,
          soreness: Soreness.none,
          pain: PainLevel.none,
          illness: Illness.none,
        ),
      );
      final stored = (await repository.watchCheckIns().first).single;
      expect(stored.warningSigns, {WarningSign.chestPain});
      expect(stored.medicalStop, isTrue);
      expect(stored.sleep, SleepQuality.good);
      // Still the morning's report: the evening save added nothing.
      expect(stored.warningAt!.isAtSameMomentAs(reportedAt), isTrue);
    });

    test('severe pain is not lowered by a later answer', () async {
      await repository.saveCheckIn(
        DailyCheckIn(day: day, pain: PainLevel.severe),
      );
      await repository.saveCheckIn(
        DailyCheckIn(day: day, pain: PainLevel.none),
      );
      final stored = (await repository.watchCheckIns().first).single;
      expect(stored.pain, PainLevel.severe);
      expect(stored.medicalStop, isTrue);
    });

    test('reporting a sign or a poor night leaves the other answers', () async {
      await repository.saveCheckIn(
        DailyCheckIn(
          day: day,
          sleep: SleepQuality.good,
          soreness: Soreness.aLittle,
          pain: PainLevel.mild,
          illness: Illness.none,
        ),
      );
      await repository.reportWarningSigns(day, {WarningSign.dizziness});
      await repository.markPoorSleep(day);
      final stored = (await repository.watchCheckIns().first).single;
      expect(stored.sleep, SleepQuality.poor);
      expect(stored.soreness, Soreness.aLittle);
      expect(stored.pain, PainLevel.mild);
      expect(stored.illness, Illness.none);
      expect(stored.warningSigns, {WarningSign.dizziness});

      // With nothing stored yet, each makes the day's record.
      final next = day.addDays(1);
      await repository.markPoorSleep(next);
      final made = (await repository.watchCheckIns().first).last;
      expect(made.day, next);
      expect(made.sleep, SleepQuality.poor);
      expect(made.warningAt, isNull);
    });

    test('a sign reported again after a clearance is a new report', () async {
      await repository.reportWarningSigns(day, {WarningSign.palpitations});
      clock.advance(const Duration(hours: 4));
      await repository.addClearance(
        Clearance(kind: ClearanceKind.warningSign, day: day),
      );
      // The "slept badly" tap does not re-open the stop...
      clock.advance(const Duration(hours: 1));
      await repository.markPoorSleep(day);
      var stored = (await repository.watchCheckIns().first).single;
      final clearedAt = (await repository.watchClearances().first).single.at!;
      expect(stored.warningAt!.isBefore(clearedAt), isTrue);
      // ...the same sign reported again does.
      clock.advance(const Duration(hours: 1));
      await repository.reportWarningSigns(day, {WarningSign.palpitations});
      stored = (await repository.watchCheckIns().first).single;
      expect(stored.warningAt!.isAfter(clearedAt), isTrue);
    });

    test('the ride is saved in the same step as the check-in', () async {
      CompletedRide ride(int minutes) => CompletedRide(
        id: 'today',
        day: day,
        minutes: minutes,
        effort: 4,
        kind: RideKind.easy,
      );
      await repository.saveCheckIn(DailyCheckIn(day: day), ride: ride(75));
      expect((await repository.watchRides().first).single.minutes, 75);

      // An impossible ride: nothing of that save is kept, check-in included.
      await expectLater(
        repository.saveCheckIn(
          DailyCheckIn(day: day, sleep: SleepQuality.poor),
          ride: ride(0),
        ),
        throwsArgumentError,
      );
      expect((await repository.watchCheckIns().first).single.sleep, isNull);
      expect((await repository.watchRides().first).single.minutes, 75);

      // "No, I did not ride after all."
      await repository.saveCheckIn(
        DailyCheckIn(day: day),
        removeRideId: 'today',
      );
      expect(await repository.watchRides().first, isEmpty);
    });

    test('unanswered stays unanswered', () async {
      await repository.saveCheckIn(DailyCheckIn(day: day));
      final c = (await repository.watchCheckIns().first).single;
      expect(c.sleep, isNull);
      expect(c.pain, isNull);
      expect(c.warningSigns, isEmpty);
    });

    test('a damaged row is skipped, not a crash', () async {
      await database.customStatement(
        'INSERT INTO daily_check_ins (id, created_at, updated_at, day) '
        "VALUES ('bad', '2026-11-30T00:00:00.000Z', "
        "'2026-11-30T00:00:00.000Z', 'not a day')",
      );
      await repository.saveCheckIn(DailyCheckIn(day: day));
      expect(await repository.watchCheckIns().first, hasLength(1));
    });
  });

  group('settings', () {
    test('none until saved, then round-trip', () async {
      expect(await repository.watchSettings().first, isNull);
      final settings = PlanSettings(
        ridingDays: const {2, 4, 6, 7},
        startedOn: day,
        longRideDay: 6,
        usualSlot: TimeSlot.earlyMorning,
        hasTrainer: true,
        trainerRoomCooled: true,
        heatAcclimatised: false,
        heatAnsweredOn: day,
      );
      await repository.saveSettings(settings);
      await repository.saveSettings(settings.copyWith(longRideDay: 7));
      final stored = (await repository.watchSettings().first)!;
      expect(stored.ridingDays, {2, 4, 6, 7});
      expect(stored.longRideDay, 7);
      expect(stored.usualSlot, TimeSlot.earlyMorning);
      expect(stored.hasTrainer, isTrue);
      expect(stored.trainerRoomCooled, isTrue);
      expect(stored.heatAcclimatised, isFalse);
      expect(stored.heatAnsweredOn, day);
      expect(stored.startedOn, day);
    });

    test('refuses weekdays outside 1-7', () {
      expect(
        () => repository.saveSettings(
          PlanSettings(ridingDays: const {0, 8}, startedOn: day),
        ),
        throwsArgumentError,
      );
    });
  });

  group('choices and clearances', () {
    test('one of each kind per day; a move keeps its target', () async {
      await repository.setChoice(
        DayChoice(day: day, kind: DayChoiceKind.makeEasier),
      );
      await repository.setChoice(
        DayChoice(day: day, kind: DayChoiceKind.makeEasier),
      );
      await repository.setChoice(
        DayChoice(day: day, kind: DayChoiceKind.move, moveTo: day.addDays(2)),
      );
      var choices = await repository.watchChoices().first;
      expect(choices, hasLength(2));
      expect(
        choices.firstWhere((c) => c.kind == DayChoiceKind.move).moveTo,
        day.addDays(2),
      );

      await repository.removeChoice(day, DayChoiceKind.makeEasier);
      choices = await repository.watchChoices().first;
      expect(choices.single.kind, DayChoiceKind.move);
    });

    test('clearances are kept in date order', () async {
      await repository.addClearance(
        Clearance(kind: ClearanceKind.warningSign, day: day.addDays(3)),
      );
      await repository.addClearance(
        Clearance(kind: ClearanceKind.hardTraining, day: day),
      );
      final clearances = await repository.watchClearances().first;
      expect(clearances.map((c) => c.kind), [
        ClearanceKind.hardTraining,
        ClearanceKind.warningSign,
      ]);
    });
  });
}
