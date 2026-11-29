import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';

/// The rider's own records and choices the plan is built from
/// (ADR-0029: the plan itself is never stored).
abstract interface class PlanRepository {
  Stream<List<CompletedRide>> watchRides();
  Future<void> saveRide(CompletedRide ride);
  Future<void> deleteRide(String id);

  Stream<List<DailyCheckIn>> watchCheckIns();

  /// Replaces the check-in for its day.
  Future<void> saveCheckIn(DailyCheckIn checkIn);

  Stream<PlanSettings?> watchSettings();
  Future<void> saveSettings(PlanSettings settings);

  Stream<List<DayChoice>> watchChoices();

  /// Records a choice, replacing one of the same kind on the same day.
  Future<void> setChoice(DayChoice choice);
  Future<void> removeChoice(CalendarDay day, DayChoiceKind kind);

  Stream<List<Clearance>> watchClearances();
  Future<void> addClearance(Clearance clearance);

  /// The day the rider finished setting up the app: where the plan counts
  /// its weeks from until the rider saves plan settings.
  Stream<CalendarDay?> watchRiderSince();
}
