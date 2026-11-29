import 'package:ride_doctor/features/reminders/domain/reminders.dart';

abstract interface class ReminderRepository {
  /// The defaults (both off) until the rider saves something.
  Stream<ReminderSettings> watchSettings();
  Future<void> saveSettings(ReminderSettings settings);
}
