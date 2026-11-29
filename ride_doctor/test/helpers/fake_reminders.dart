import 'dart:async';

import 'package:ride_doctor/features/reminders/data/reminder_scheduler.dart';

/// Records what the app would put on the phone. The real plugin throws in a
/// test run (docs/DECISIONS.md, ADR-0027).
final class FakeReminderScheduler implements ReminderScheduler {
  NotificationAccess accessNow = NotificationAccess.denied;
  NotificationAccess afterRequest = NotificationAccess.granted;
  List<PhoneNotification> scheduled = const [];
  int requests = 0;
  int settingsOpened = 0;
  String? launch;
  final _taps = StreamController<String>.broadcast();

  void tap(String route) => _taps.add(route);

  @override
  Future<NotificationAccess> access() async => accessNow;

  @override
  Future<NotificationAccess> requestAccess() async {
    requests++;
    return accessNow = afterRequest;
  }

  @override
  Future<void> openSystemSettings() async => settingsOpened++;

  @override
  Future<void> replaceAll(List<PhoneNotification> notifications) async =>
      scheduled = notifications;

  @override
  Future<String?> launchRoute() async => launch;

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<bool> syncTimeZone() async => false;
}
