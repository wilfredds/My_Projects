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

  setUp(() {
    database = newTestDatabase();
    repository = DriftPlanRepository(
      database,
      clock: FakeClock().call,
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
