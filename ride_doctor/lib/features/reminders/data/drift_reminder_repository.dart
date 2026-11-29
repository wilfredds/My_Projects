import 'package:drift/drift.dart';
import 'package:ride_doctor/core/database/app_database.dart';
import 'package:ride_doctor/core/time/clock_time.dart';
import 'package:ride_doctor/features/reminders/domain/reminder_repository.dart';
import 'package:ride_doctor/features/reminders/domain/reminders.dart';

final class DriftReminderRepository implements ReminderRepository {
  const new(this._db, {required this.clock});

  static const _rowId = 'reminders';

  final AppDatabase _db;
  final DateTime Function() clock;

  @override
  Stream<ReminderSettings> watchSettings() =>
      _db.select(_db.reminderSettingsRows).watchSingleOrNull().map((row) {
        if (row == null) return ReminderSettings.defaults;
        ClockTime parse(String text, ClockTime fallback) {
          try {
            return ClockTime.parse(text);
          } on FormatException {
            return fallback;
          }
        }

        final defaults = ReminderSettings.defaults;
        return ReminderSettings(
          morningOn: row.morningOn,
          morningAt: parse(row.morningAt, defaults.morningAt),
          eveningOn: row.eveningOn,
          eveningAt: parse(row.eveningAt, defaults.eveningAt),
        );
      });

  @override
  Future<void> saveSettings(ReminderSettings settings) {
    final now = clock();
    final companion = ReminderSettingsRowsCompanion(
      updatedAt: Value(now),
      morningOn: Value(settings.morningOn),
      morningAt: Value(settings.morningAt.toString()),
      eveningOn: Value(settings.eveningOn),
      eveningAt: Value(settings.eveningAt.toString()),
    );
    return _db
        .into(_db.reminderSettingsRows)
        .insert(
          companion.copyWith(id: const Value(_rowId), createdAt: Value(now)),
          onConflict: DoUpdate((old) => companion),
        );
  }
}
