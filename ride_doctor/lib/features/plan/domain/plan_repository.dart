import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';

/// The rider's own records and choices the plan is built from
/// (ADR-0029: the plan itself is never stored).
abstract interface class PlanRepository {
  Stream<List<CompletedRide>> watchRides();
  Future<void> saveRide(CompletedRide ride);
  Future<void> deleteRide(String id);

  Stream<List<DailyCheckIn>> watchCheckIns();

  /// Saves the check-in for its day over what is stored, through
  /// [DailyCheckIn.savedOver]: warning signs and severe pain already on
  /// record stay. [warningAffirmed] marks a warning answered afresh.
  ///
  /// The day's ride goes in the same step, so a check-in is never saved
  /// without it: [ride] is stored, or with [removeRideId] the ride the
  /// rider now says they did not do is removed.
  Future<void> saveCheckIn(
    DailyCheckIn checkIn, {
    bool warningAffirmed = false,
    CompletedRide? ride,
    String? removeRideId,
  });

  /// Adds [signs] to the day's record, leaving its other answers alone:
  /// "Something feels wrong?". Always a fresh report.
  Future<void> reportWarningSigns(CalendarDay day, Set<WarningSign> signs);

  /// Records a poor night for [day], leaving its other answers alone.
  Future<void> markPoorSleep(CalendarDay day);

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
