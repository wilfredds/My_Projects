import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/app/widgets/form_fields.dart';
import 'package:ride_doctor/core/time/clock_time.dart';
import 'package:ride_doctor/features/onboarding/data/onboarding_providers.dart';
import 'package:ride_doctor/features/onboarding/domain/consent.dart';
import 'package:ride_doctor/features/reminders/data/reminder_providers.dart';
import 'package:ride_doctor/features/reminders/data/reminder_scheduler.dart';
import 'package:ride_doctor/features/reminders/domain/reminders.dart';
import 'package:ride_doctor/l10n/l10n.dart';

/// The morning and evening reminders. Switching one on is what asks Android
/// for permission, so the rider knows why they are asked (ADR-0027).
class ReminderSettingsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<ReminderSettingsScreen> createState() =>
      _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState
    extends ConsumerState<ReminderSettingsScreen> {
  NotificationAccess? _access;

  @override
  void initState() {
    super.initState();
    unawaited(
      ref.read(reminderSchedulerProvider).access().then((access) {
        if (mounted) setState(() => _access = access);
      }),
    );
  }

  Future<void> _set(ReminderKind kind, {required bool on}) async {
    final scheduler = ref.read(reminderSchedulerProvider);
    if (on) {
      final access = await scheduler.requestAccess();
      if (!mounted) return;
      setState(() => _access = access);
      if (access != NotificationAccess.granted) return;
      // The reminders consent (version 2) says what they are and that
      // nothing is sent anywhere.
      final consents = await ref.read(consentRepositoryProvider.future);
      final current = ref.read(currentConsentsProvider).value;
      if (!(current?[ConsentKind.notifications] ?? false)) {
        await consents.record(ConsentKind.notifications, granted: true);
      }
    }
    final settings =
        ref.read(reminderSettingsProvider).value ?? ReminderSettings.defaults;
    final repository = await ref.read(reminderRepositoryProvider.future);
    await repository.saveSettings(
      kind == ReminderKind.morning
          ? settings.copyWith(morningOn: on)
          : settings.copyWith(eveningOn: on),
    );
  }

  Future<void> _pickTime(ReminderKind kind, ClockTime current) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked == null) return;
    final time = ClockTime(picked.hour, picked.minute);
    final settings =
        ref.read(reminderSettingsProvider).value ?? ReminderSettings.defaults;
    final repository = await ref.read(reminderRepositoryProvider.future);
    await repository.saveSettings(
      kind == ReminderKind.morning
          ? settings.copyWith(morningAt: time)
          : settings.copyWith(eveningAt: time),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final material = MaterialLocalizations.of(context);
    final settings =
        ref.watch(reminderSettingsProvider).value ?? ReminderSettings.defaults;
    final unsupported = _access == NotificationAccess.unsupported;
    // Withdrawn in Privacy: nothing is scheduled, so the switch is off.
    // Switching it on asks again.
    final allowed =
        ref.watch(currentConsentsProvider).value?[ConsentKind.notifications] ??
        false;
    String time(ClockTime t) => material.formatTimeOfDay(
      TimeOfDay(hour: t.hour, minute: t.minute),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

    Widget row(ReminderKind kind, String title) {
      final on = settings.isOn(kind);
      final at = settings.timeOf(kind);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title),
            subtitle: Text(l10n.remindersAround(time(at))),
            value: on && allowed && !unsupported,
            onChanged: unsupported ? null : (v) => _set(kind, on: v),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: unsupported ? null : () => _pickTime(kind, at),
              child: Text(l10n.remindersChangeTime),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.remindersTitle)),
      body: SafeArea(
        child: ScrollingColumn(
          children: [
            if (unsupported)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  l10n.remindersUnsupported,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            row(ReminderKind.morning, l10n.remindersMorning),
            row(ReminderKind.evening, l10n.remindersEvening),
            if (_access == NotificationAccess.denied) ...[
              const SizedBox(height: 8),
              Text(l10n.remindersDenied, style: theme.textTheme.bodyLarge),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton(
                  onPressed: () =>
                      ref.read(reminderSchedulerProvider).openSystemSettings(),
                  child: Text(l10n.remindersOpenSettings),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(l10n.remindersTimingNote),
            const SizedBox(height: 8),
            Text(l10n.remindersPrivacy),
            const SizedBox(height: 8),
            Text(
              l10n.consentNotificationsBody,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
