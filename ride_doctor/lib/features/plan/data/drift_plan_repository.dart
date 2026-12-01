import 'package:drift/drift.dart';
import 'package:ride_doctor/core/database/app_database.dart';
import 'package:ride_doctor/core/database/enum_text.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/plan/domain/plan_repository.dart';

final class DriftPlanRepository implements PlanRepository {
  const new(this._db, {required this.clock, required this.newId});

  /// The single plan-settings row.
  static const _settingsId = 'plan';

  final AppDatabase _db;
  final DateTime Function() clock;
  final String Function() newId;

  // --- Rides ---------------------------------------------------------------

  @override
  Stream<List<CompletedRide>> watchRides() =>
      (_db.select(_db.completedRides)..orderBy([
            (row) => OrderingTerm.asc(row.day),
            (row) => OrderingTerm.asc(row.id),
          ]))
          .watch()
          .map((rows) => [for (final row in rows) ?_ride(row)]);

  CompletedRide? _ride(CompletedRideRow row) {
    final day = _day(row.day);
    if (day == null) return null;
    return CompletedRide(
      id: row.id,
      day: day,
      minutes: row.minutes,
      effort: row.effort,
      kind: enumFromName(RideKind.values, row.kind) ?? RideKind.other,
      indoor: row.indoor,
    );
  }

  @override
  Future<void> saveRide(CompletedRide ride) {
    _checkRide(ride);
    final now = clock();
    return _db
        .into(_db.completedRides)
        .insert(
          CompletedRidesCompanion.insert(
            id: ride.id,
            createdAt: now,
            updatedAt: now,
            day: ride.day.toIso(),
            minutes: ride.minutes,
            effort: ride.effort,
            kind: ride.kind.name,
            indoor: Value(ride.indoor),
          ),
          onConflict: DoUpdate(
            (old) => CompletedRidesCompanion(
              updatedAt: Value(now),
              day: Value(ride.day.toIso()),
              minutes: Value(ride.minutes),
              effort: Value(ride.effort),
              kind: Value(ride.kind.name),
              indoor: Value(ride.indoor),
            ),
          ),
        );
  }

  /// The form validates; this is the last line of defence.
  static void _checkRide(CompletedRide ride) {
    if (ride.minutes < 1 || ride.minutes > 24 * 60) {
      throw ArgumentError.value(ride.minutes, 'minutes', 'must be 1-1440');
    }
    if (ride.effort < 0 || ride.effort > 10) {
      throw ArgumentError.value(ride.effort, 'effort', 'must be 0-10');
    }
  }

  @override
  Future<void> deleteRide(String id) =>
      (_db.delete(_db.completedRides)..where((row) => row.id.equals(id))).go();

  // --- Check-ins -------------------------------------------------------------

  @override
  Stream<List<DailyCheckIn>> watchCheckIns() =>
      (_db.select(_db.dailyCheckIns)
            ..orderBy([(row) => OrderingTerm.asc(row.day)]))
          .watch()
          .map((rows) => [for (final row in rows) ?_checkIn(row)]);

  DailyCheckIn? _checkIn(DailyCheckInRow row) {
    final day = _day(row.day);
    if (day == null) return null;
    return DailyCheckIn(
      day: day,
      sleep: enumFromName(SleepQuality.values, row.sleep),
      soreness: enumFromName(Soreness.values, row.soreness),
      pain: enumFromName(PainLevel.values, row.pain),
      painChangesMovement: row.painChangesMovement,
      illness: enumFromName(Illness.values, row.illness),
      warningSigns: {
        for (final name in row.warningSigns.split(','))
          ?enumFromName(WarningSign.values, name),
      },
      warningAt: row.warningAt,
    );
  }

  @override
  Future<void> saveCheckIn(
    DailyCheckIn checkIn, {
    bool warningAffirmed = false,
    CompletedRide? ride,
    String? removeRideId,
  }) async {
    if (ride != null) _checkRide(ride);
    // One transaction: read what is stored, merge, write, and the ride
    // with it. A check-in saved without its ride, or a warning sign lost
    // between a read and a write, cannot happen.
    await _db.transaction(() async {
      final stored = await _storedCheckIn(checkIn.day);
      await _writeCheckIn(
        checkIn.savedOver(stored, now: clock(), affirmed: warningAffirmed),
      );
      if (ride != null) {
        await saveRide(ride);
      } else if (removeRideId != null) {
        await deleteRide(removeRideId);
      }
    });
  }

  @override
  Future<void> reportWarningSigns(CalendarDay day, Set<WarningSign> signs) =>
      _db.transaction(() async {
        final stored = await _storedCheckIn(day);
        final report = (stored ?? DailyCheckIn(day: day)).copyWith(
          warningSigns: signs,
        );
        await _writeCheckIn(
          report.savedOver(stored, now: clock(), affirmed: true),
        );
      });

  @override
  Future<void> markPoorSleep(CalendarDay day) => _db.transaction(() async {
    final stored = await _storedCheckIn(day);
    final tired = (stored ?? DailyCheckIn(day: day)).copyWith(
      sleep: SleepQuality.poor,
    );
    await _writeCheckIn(tired.savedOver(stored, now: clock()));
  });

  Future<DailyCheckIn?> _storedCheckIn(CalendarDay day) async {
    final row = await (_db.select(
      _db.dailyCheckIns,
    )..where((row) => row.day.equals(day.toIso()))).getSingleOrNull();
    return row == null ? null : _checkIn(row);
  }

  Future<void> _writeCheckIn(DailyCheckIn checkIn) {
    final now = clock();
    final signs = (checkIn.warningSigns.map((s) => s.name).toList()..sort())
        .join(',');
    return _db
        .into(_db.dailyCheckIns)
        .insert(
          DailyCheckInsCompanion.insert(
            id: newId(),
            createdAt: now,
            updatedAt: now,
            day: checkIn.day.toIso(),
            sleep: Value(checkIn.sleep?.name),
            soreness: Value(checkIn.soreness?.name),
            pain: Value(checkIn.pain?.name),
            painChangesMovement: Value(checkIn.painChangesMovement),
            illness: Value(checkIn.illness?.name),
            warningSigns: Value(signs),
            warningAt: Value(checkIn.warningAt),
          ),
          onConflict: DoUpdate(
            (old) => DailyCheckInsCompanion(
              updatedAt: Value(now),
              sleep: Value(checkIn.sleep?.name),
              soreness: Value(checkIn.soreness?.name),
              pain: Value(checkIn.pain?.name),
              painChangesMovement: Value(checkIn.painChangesMovement),
              illness: Value(checkIn.illness?.name),
              warningSigns: Value(signs),
              warningAt: Value(checkIn.warningAt),
            ),
            target: [_db.dailyCheckIns.day],
          ),
        );
  }

  // --- Settings --------------------------------------------------------------

  @override
  Stream<PlanSettings?> watchSettings() => _db
      .select(_db.planSettingsRows)
      .watchSingleOrNull()
      .map((row) => row == null ? null : _settings(row));

  PlanSettings? _settings(PlanSettingsRow row) {
    final started = _day(row.startedOn);
    if (started == null) return null;
    final days = {
      for (final part in row.ridingDays.split(','))
        if (int.tryParse(part) case final d? when d >= 1 && d <= 7) d,
    };
    return PlanSettings(
      ridingDays: days,
      startedOn: started,
      longRideDay: row.longRideDay,
      usualSlot: enumFromName(TimeSlot.values, row.usualSlot),
      hasTrainer: row.hasTrainer,
      trainerRoomCooled: row.trainerRoomCooled,
      heatAcclimatised: row.heatAcclimatised,
      heatAnsweredOn: row.heatAnsweredOn == null
          ? null
          : _day(row.heatAnsweredOn!),
    );
  }

  @override
  Future<void> saveSettings(PlanSettings settings) {
    if (settings.ridingDays.any((d) => d < 1 || d > 7)) {
      throw ArgumentError.value(settings.ridingDays, 'ridingDays');
    }
    final now = clock();
    final days = (settings.ridingDays.toList()..sort()).join(',');
    final companion = PlanSettingsRowsCompanion(
      updatedAt: Value(now),
      ridingDays: Value(days),
      longRideDay: Value(settings.longRideDay),
      usualSlot: Value(settings.usualSlot?.name),
      hasTrainer: Value(settings.hasTrainer),
      trainerRoomCooled: Value(settings.trainerRoomCooled),
      heatAcclimatised: Value(settings.heatAcclimatised),
      heatAnsweredOn: Value(settings.heatAnsweredOn?.toIso()),
      startedOn: Value(settings.startedOn.toIso()),
    );
    return _db
        .into(_db.planSettingsRows)
        .insert(
          companion.copyWith(
            id: const Value(_settingsId),
            createdAt: Value(now),
          ),
          onConflict: DoUpdate((old) => companion),
        );
  }

  // --- Choices and clearances ------------------------------------------------

  @override
  Stream<List<DayChoice>> watchChoices() =>
      (_db.select(_db.dayChoices)..orderBy([
            (row) => OrderingTerm.asc(row.day),
            (row) => OrderingTerm.asc(row.kind),
          ]))
          .watch()
          .map((rows) => [for (final row in rows) ?_choice(row)]);

  DayChoice? _choice(DayChoiceRow row) {
    final day = _day(row.day);
    final kind = enumFromName(DayChoiceKind.values, row.kind);
    if (day == null || kind == null) return null;
    final moveTo = row.moveTo == null ? null : _day(row.moveTo!);
    if ((kind == DayChoiceKind.move) != (moveTo != null)) return null;
    return DayChoice(day: day, kind: kind, moveTo: moveTo);
  }

  @override
  Future<void> setChoice(DayChoice choice) {
    final now = clock();
    return _db
        .into(_db.dayChoices)
        .insert(
          DayChoicesCompanion.insert(
            id: newId(),
            createdAt: now,
            updatedAt: now,
            day: choice.day.toIso(),
            kind: choice.kind.name,
            moveTo: Value(choice.moveTo?.toIso()),
          ),
          onConflict: DoUpdate(
            (old) => DayChoicesCompanion(
              updatedAt: Value(now),
              moveTo: Value(choice.moveTo?.toIso()),
            ),
            target: [_db.dayChoices.day, _db.dayChoices.kind],
          ),
        );
  }

  @override
  Future<void> removeChoice(CalendarDay day, DayChoiceKind kind) =>
      (_db.delete(_db.dayChoices)..where(
            (row) => row.day.equals(day.toIso()) & row.kind.equals(kind.name),
          ))
          .go();

  @override
  Stream<List<Clearance>> watchClearances() =>
      (_db.select(
        _db.clearances,
      )..orderBy([(row) => OrderingTerm.asc(row.day)])).watch().map(
        (rows) => [
          for (final row in rows)
            if ((enumFromName(ClearanceKind.values, row.kind), _day(row.day))
                case (final kind?, final day?))
              Clearance(kind: kind, day: day, at: row.createdAt),
        ],
      );

  @override
  Future<void> addClearance(Clearance clearance) {
    final now = clock();
    return _db
        .into(_db.clearances)
        .insert(
          ClearancesCompanion.insert(
            id: newId(),
            createdAt: now,
            updatedAt: now,
            kind: clearance.kind.name,
            day: clearance.day.toIso(),
          ),
        );
  }

  @override
  Stream<CalendarDay?> watchRiderSince() => _db
      .select(_db.riderProfiles)
      .watchSingleOrNull()
      .map(
        (row) => row == null ? null : CalendarDay.of(row.createdAt.toLocal()),
      );

  /// A stored day, or null if the row is damaged: skip it, do not crash.
  static CalendarDay? _day(String text) {
    try {
      return CalendarDay.parse(text);
    } on FormatException {
      return null;
    }
  }
}
