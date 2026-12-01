import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/app/router/app_router.dart';
import 'package:ride_doctor/app/widgets/science_text.dart';
import 'package:ride_doctor/core/app/environment.dart';
import 'package:ride_doctor/features/onboarding/data/onboarding_providers.dart';
import 'package:ride_doctor/features/onboarding/domain/consent.dart';
import 'package:ride_doctor/features/plan/data/plan_providers.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/presentation/plan_text.dart';
import 'package:ride_doctor/features/profile/data/profile_providers.dart';
import 'package:ride_doctor/features/reminders/data/reminder_providers.dart';
import 'package:ride_doctor/features/reminders/data/reminder_scheduler.dart';
import 'package:ride_doctor/features/reminders/domain/reminders.dart';
import 'package:ride_doctor/features/weather/data/weather_providers.dart';
import 'package:ride_doctor/l10n/l10n.dart';

/// Keeps the phone's reminders in step with the plan (ADR-0027): plans
/// them again whenever the plan, the settings or the consent change, and
/// whenever the app comes back to the foreground (a new day, a new time
/// zone). Also follows reminder taps to their screen.
///
/// A widget rather than a provider because the reminders are worded in the
/// rider's language, which only the widget tree knows.
class ReminderSync extends ConsumerStatefulWidget {
  const new({required this.router, required this.child, super.key});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<ReminderSync> createState() => _ReminderSyncState();
}

class _ReminderSyncState extends ConsumerState<ReminderSync> {
  StreamSubscription<String>? _taps;
  late final AppLifecycleListener _lifecycle;
  List<PhoneNotification>? _lastScheduled;

  /// A reminder's screen waiting for the app to finish starting.
  String? _pendingRoute;

  @override
  void initState() {
    super.initState();
    final scheduler = ref.read(reminderSchedulerProvider);
    _taps = scheduler.taps.listen(_open);
    unawaited(
      scheduler.launchRoute().then((route) {
        if (route != null && mounted) _open(route);
      }),
    );
    _lifecycle = AppLifecycleListener(
      onResume: () async {
        ref.read(planTickProvider.notifier).tick();
        // Not forced: a forecast under an hour old costs no request.
        unawaited(
          ref.read(weatherStatusProvider.notifier).refresh(force: false),
        );
        if (await ref.read(reminderSchedulerProvider).syncTimeZone()) {
          _lastScheduled = null;
          if (mounted) _schedule();
        }
      },
    );
  }

  @override
  void dispose() {
    unawaited(_taps?.cancel());
    _lifecycle.dispose();
    super.dispose();
  }

  /// Opens the screen a reminder points to, with Home underneath it.
  ///
  /// `go` alone would replace the whole stack: the check-in would have no
  /// back arrow and nowhere to return to after Save. And while the app is
  /// still starting (the rider's profile not yet read) the router sends
  /// every route to the starting screen and then Home, so the route waits
  /// for the profile.
  void _open(String route) {
    if (ref.read(riderProfileProvider).value == null) {
      _pendingRoute = route;
      return;
    }
    _pendingRoute = null;
    widget.router.go(AppRoutes.today);
    if (route != AppRoutes.today) unawaited(widget.router.push(route));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The app's language changed: reminders already on the phone are still
    // in the old one. (Wording them reads the localisations, which is what
    // makes this fire.)
    if (_lastScheduled != null) _schedule();
  }

  void _schedule() {
    final settings = ref.read(reminderSettingsProvider).value;
    final allowed =
        ref.read(currentConsentsProvider).value?[ConsentKind.notifications] ??
        false;
    final plan = ref.read(planProvider);
    if (settings == null) return;
    final notifications = !allowed || !settings.anyOn
        ? const <PhoneNotification>[]
        : wordReminders(
            context,
            planReminders(
              settings: settings,
              now: ref.read(clockProvider)(),
              // On a medical-stop day, no "today's session" reminder.
              skip: (kind, day) =>
                  kind == ReminderKind.morning &&
                  plan?.days.where((d) => d.day == day).firstOrNull?.kind ==
                      DayKind.medicalStop,
            ),
            plan,
          );
    if (_sameAs(notifications)) return;
    _lastScheduled = notifications;
    unawaited(ref.read(reminderSchedulerProvider).replaceAll(notifications));
  }

  bool _sameAs(List<PhoneNotification> next) {
    final last = _lastScheduled;
    if (last == null || last.length != next.length) return false;
    for (var i = 0; i < last.length; i++) {
      if (last[i] != next[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(reminderSettingsProvider, (_, _) => _schedule())
      ..listen(planProvider, (_, _) => _schedule())
      ..listen(currentConsentsProvider, (_, _) => _schedule())
      ..listen(riderProfileProvider, (_, next) {
        final pending = _pendingRoute;
        if (pending != null && next.value != null) _open(pending);
      });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _lastScheduled == null) _schedule();
    });
    return widget.child;
  }
}

/// The words of each reminder. No symptom, pain or illness words ever: the
/// lock screen is public (ADR-0027).
List<PhoneNotification> wordReminders(
  BuildContext context,
  List<PlannedReminder> reminders,
  DailyPlan? plan,
) {
  final l10n = context.l10n;
  final material = MaterialLocalizations.of(context);
  String time(DateTime t) => material.formatTimeOfDay(
    TimeOfDay.fromDateTime(t),
    alwaysUse24HourFormat: true,
  );
  return [
    for (final reminder in reminders)
      switch (reminder.kind) {
        ReminderKind.evening => PhoneNotification(
          id: reminder.id,
          at: reminder.at,
          title: l10n.reminderEveningTitle,
          body: l10n.reminderEveningBody,
          route: '/check-in',
          repeatsDaily: reminder.repeatsDaily,
        ),
        ReminderKind.morning => () {
          final day = reminder.day == null
              ? null
              : plan?.days.where((d) => d.day == reminder.day).firstOrNull;
          // A day the plan has stopped, or a race day that comes with
          // advice against racing, is not announced as a session: the
          // reminder cannot say why (no health words on the lock screen),
          // so it only says there is something to read.
          final quiet =
              day == null ||
              day.kind == DayKind.painStop ||
              day.kind == DayKind.ill ||
              day.kind == DayKind.medicalStop ||
              day.raceAdvice.isNotEmpty;
          final session = quiet ? null : day.session;
          final window = quiet ? null : day.window;
          final title = quiet
              ? l10n.reminderMorningGeneric
              : session == null
              ? l10n.reminderMorningRest
              : l10n.reminderMorningTitle(
                  '${l10n.sessionName(session.type)}, '
                  '${l10n.sessionMinutes(session.minutes)}',
                );
          // "The best time to ride" only when there is a ride.
          final body = session == null
              ? l10n.reminderMorningBodyNeutral
              : window == null
              ? l10n.reminderMorningBody
              : l10n.reminderMorningWindow(
                  time(window.start),
                  time(window.end),
                  l10n.heatRiskLabel(window.heatRisk),
                );
          return PhoneNotification(
            id: reminder.id,
            at: reminder.at,
            title: title,
            body: body,
            route: '/',
            repeatsDaily: reminder.repeatsDaily,
          );
        }(),
      },
  ];
}
