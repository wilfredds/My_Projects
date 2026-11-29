import 'package:flutter_test/flutter_test.dart';
import 'package:ride_doctor/core/database/app_database.dart';
import 'package:ride_doctor/core/time/clock_time.dart';
import 'package:ride_doctor/features/reminders/data/drift_reminder_repository.dart';
import 'package:ride_doctor/features/reminders/domain/reminders.dart';

import '../../helpers/test_database.dart';

void main() {
  late AppDatabase database;
  late DriftReminderRepository repository;

  setUp(() {
    database = newTestDatabase();
    repository = DriftReminderRepository(database, clock: FakeClock().call);
  });

  tearDown(() => database.close());

  test('defaults until saved, then round-trip', () async {
    expect(await repository.watchSettings().first, ReminderSettings.defaults);
    final settings = ReminderSettings(
      morningOn: true,
      morningAt: ClockTime(5, 15),
      eveningAt: ClockTime(20),
    );
    await repository.saveSettings(settings);
    await repository.saveSettings(settings.copyWith(eveningOn: true));
    expect(
      await repository.watchSettings().first,
      settings.copyWith(eveningOn: true),
    );
  });

  test('an unreadable time falls back to the default', () async {
    await database.customStatement(
      'INSERT INTO reminder_settings (id, created_at, updated_at, morning_on, '
      "morning_at, evening_on, evening_at) VALUES ('reminders', "
      "'2026-11-30T00:00:00.000Z', '2026-11-30T00:00:00.000Z', 1, "
      "'25:99', 0, '19:30')",
    );
    final settings = await repository.watchSettings().first;
    expect(settings.morningOn, isTrue);
    expect(settings.morningAt, ClockTime(5, 30));
  });
}
