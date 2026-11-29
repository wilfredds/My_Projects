import 'package:flutter/foundation.dart';
import 'package:ride_doctor/core/app/environment.dart';
import 'package:ride_doctor/core/database/database_providers.dart';
import 'package:ride_doctor/features/reminders/data/drift_reminder_repository.dart';
import 'package:ride_doctor/features/reminders/data/local_notifications_scheduler.dart';
import 'package:ride_doctor/features/reminders/data/reminder_scheduler.dart';
import 'package:ride_doctor/features/reminders/domain/reminder_repository.dart';
import 'package:ride_doctor/features/reminders/domain/reminders.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'reminder_providers.g.dart';

@Riverpod(keepAlive: true)
Future<ReminderRepository> reminderRepository(Ref ref) async =>
    DriftReminderRepository(
      await ref.watch(appDatabaseProvider.future),
      clock: ref.watch(clockProvider),
    );

@Riverpod(keepAlive: true)
Stream<ReminderSettings> reminderSettings(Ref ref) async* {
  yield* (await ref.watch(reminderRepositoryProvider.future)).watchSettings();
}

/// The phone's notifications. The web preview cannot schedule any, and tests
/// replace this with a fake (the real plugin throws in a test run).
@Riverpod(keepAlive: true)
ReminderScheduler reminderScheduler(Ref ref) => kIsWeb
    ? const UnsupportedReminderScheduler()
    : LocalNotificationsScheduler();
