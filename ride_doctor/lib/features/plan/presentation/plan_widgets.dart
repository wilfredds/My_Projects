import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/app/router/app_router.dart';
import 'package:ride_doctor/app/widgets/confidence_chip.dart';
import 'package:ride_doctor/app/widgets/form_fields.dart';
import 'package:ride_doctor/app/widgets/heat_badge.dart';
import 'package:ride_doctor/app/widgets/why_sheet.dart';
import 'package:ride_doctor/core/app/environment.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/data/plan_providers.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/presentation/plan_text.dart';
import 'package:ride_doctor/l10n/l10n.dart';

/// What the rider can do to their plan. One place, so every button writes
/// the same way.
final class PlanActions {
  const new(this._ref);

  final WidgetRef _ref;

  Future<void> choose(DayChoice choice) async {
    final repository = await _ref.read(planRepositoryProvider.future);
    await repository.setChoice(choice);
  }

  Future<void> undo(CalendarDay day, DayChoiceKind kind) async {
    final repository = await _ref.read(planRepositoryProvider.future);
    await repository.removeChoice(day, kind);
  }

  /// Records a poor night for [day] without touching the other answers.
  Future<void> sleptBadly(CalendarDay day) async {
    final repository = await _ref.read(planRepositoryProvider.future);
    await repository.markPoorSleep(day);
  }

  Future<void> clear(ClearanceKind kind, CalendarDay day) async {
    final repository = await _ref.read(planRepositoryProvider.future);
    await repository.addClearance(Clearance(kind: kind, day: day));
  }
}

/// Asks before a clearance is recorded: it lifts a safety limit, cannot be
/// taken back, and must never happen by a stray tap. True when confirmed.
Future<bool> confirmClearance(
  BuildContext context, {
  required String message,
  required String confirmLabel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// The session card at the top of Today.
class TodayPlanCard extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final plan = ref.watch(planProvider);
    if (plan == null) {
      return SectionCard(
        title: l10n.planTodayTitle,
        children: [Text(l10n.planLoading, style: theme.textTheme.bodyLarge)],
      );
    }
    final today = plan.today;
    final choices = ref.watch(dayChoicesProvider).value ?? const [];
    final todaysChoices = {
      for (final c in choices)
        if (c.day == today.day) c.kind,
    };
    final actions = PlanActions(ref);

    switch (today.kind) {
      case DayKind.medicalStop:
        return MedicalStopCard(day: today);
      case DayKind.painStop || DayKind.ill:
        return _StopCard(day: today);
      case DayKind.race || DayKind.training || DayKind.rest:
        break;
    }

    final session = today.session;
    return SectionCard(
      title: session == null
          ? l10n.sessionRest
          : l10n.sessionName(session.type),
      children: [
        if (session != null) ...[
          Text(
            l10n.sessionMinutes(session.minutes),
            style: theme.textTheme.displaySmall,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.effortTarget(session.effort),
            style: theme.textTheme.titleMedium,
          ),
          if (session.indoor) Text(l10n.sessionIndoor),
        ],
        const SizedBox(height: 8),
        Text(
          l10n.sessionPurpose(session?.type ?? SessionType.rest),
          style: theme.textTheme.bodyLarge,
        ),
        if (today.window case final window?) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              HeatBadge(window.heatRisk),
              Text(
                l10n.planWindow(
                  _time(context, window.start),
                  _time(context, window.end),
                ),
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
          if (today.windowMovedFromUsual) Text(l10n.planWindowMoved),
        ],
        if (today.reasons.isNotEmpty) ...[
          const SizedBox(height: 12),
          ReasonLine(today.reasons.first),
        ],
        for (final note in today.notes.take(2)) ...[
          const SizedBox(height: 8),
          Text(
            l10n.noteText(note, sessionMinutes: session?.minutes ?? 0),
            style: theme.textTheme.bodyMedium,
          ),
        ],
        for (final advice in today.raceAdvice) ...[
          const SizedBox(height: 8),
          Text(l10n.raceAdviceText(advice), style: theme.textTheme.titleMedium),
        ],
        if (session == null && today.routine != Routine.none) ...[
          const SizedBox(height: 8),
          Text(l10n.routineName(today.routine)),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton(
              onPressed: () => showPlanDaySheet(context, today),
              child: Text(session == null ? l10n.routineShow : l10n.planWhy),
            ),
            if (today.kind == DayKind.race && today.raceId != null)
              OutlinedButton(
                onPressed: () =>
                    context.push(AppRoutes.raceDetail(today.raceId!)),
                child: Text(l10n.todayRaceOpen),
              ),
            // Outside the block below: "make it easier" can turn a
            // recovery spin into rest, and the way back must still be there.
            if (todaysChoices.contains(DayChoiceKind.makeEasier))
              OutlinedButton(
                onPressed: () =>
                    actions.undo(today.day, DayChoiceKind.makeEasier),
                child: Text(l10n.planUndo),
              ),
            if (session != null && today.kind == DayKind.training) ...[
              if (!todaysChoices.contains(DayChoiceKind.makeEasier))
                OutlinedButton(
                  onPressed: () => actions.choose(
                    DayChoice(day: today.day, kind: DayChoiceKind.makeEasier),
                  ),
                  child: Text(l10n.planMakeEasier),
                ),
              OutlinedButton(
                onPressed: () => actions.sleptBadly(today.day),
                child: Text(l10n.planSleptBadly),
              ),
              TextButton(
                onPressed: () => actions.choose(
                  DayChoice(day: today.day, kind: DayChoiceKind.skip),
                ),
                child: Text(l10n.planSkip),
              ),
            ],
            if (todaysChoices.contains(DayChoiceKind.skip))
              OutlinedButton(
                onPressed: () => actions.undo(today.day, DayChoiceKind.skip),
                child: Text(l10n.planUndo),
              ),
            if (today.moveSuggestion case final target?)
              OutlinedButton(
                onPressed: () => actions.choose(
                  DayChoice(
                    day: today.day,
                    kind: DayChoiceKind.move,
                    moveTo: target,
                  ),
                ),
                child: Text(
                  l10n.planMoveTo(
                    MaterialLocalizations.of(context)
                        .formatFullDate(target.at(12))
                        .split(',')
                        .first,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

String _time(BuildContext context, DateTime moment) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(moment),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// One reason with its label: research, coaching rule or safety rule.
class ReasonLine extends StatelessWidget {
  const new(this.reason, {super.key});

  final PlanReason reason;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.reasonText(reason), style: theme.textTheme.bodyLarge),
        Text(
          l10n.ruleLabel(labelFor(reason)),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

/// A warning sign was reported: nothing but "stop and seek medical care",
/// the emergency signs, and the way back once checked.
class MedicalStopCard extends ConsumerWidget {
  const new({required this.day, super.key});

  final PlanDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.medical_services, color: scheme.onErrorContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.medicalStopTitle,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: scheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final advice in day.raceAdvice)
              Text(
                l10n.raceAdviceText(advice),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onErrorContainer,
                ),
              ),
            Text(
              l10n.reasonMedicalStop,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.medicalStopEmergency,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              // The default label colour is the theme's dark green, which
              // is hard to read on this red card (seen in the browser
              // preview). The card's own text colour is checked for
              // contrast against it.
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.onErrorContainer,
                side: BorderSide(color: scheme.onErrorContainer),
              ),
              onPressed: () async {
                final confirmed = await confirmClearance(
                  context,
                  message: l10n.medicalStopClearedConfirm,
                  confirmLabel: l10n.medicalStopCleared,
                );
                if (confirmed) {
                  // Dated the day it is tapped: this card also opens for a
                  // later day of the week, and a clearance dated ahead
                  // would do nothing.
                  await PlanActions(ref).clear(
                    ClearanceKind.warningSign,
                    CalendarDay.of(ref.read(clockProvider)()),
                  );
                }
              },
              child: Text(l10n.medicalStopCleared),
            ),
          ],
        ),
      ),
    );
  }
}

class _StopCard extends StatelessWidget {
  const new({required this.day});

  final PlanDay day;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SectionCard(
      title: day.kind == DayKind.ill ? l10n.illTitle : l10n.painStopTitle,
      children: [
        ReasonLine(day.reasons.first),
        const SizedBox(height: 12),
        Text(l10n.routineNone),
        const SizedBox(height: 12),
        FilledButton.tonal(
          onPressed: () => context.push(AppRoutes.checkIn),
          child: Text(l10n.checkInWhenBetter),
        ),
      ],
    );
  }
}

extension RoutineText on AppLocalizations {
  String routineName(Routine routine) => switch (routine) {
    Routine.strength => routineStrength,
    Routine.shortStrength => routineShortStrength,
    Routine.mobility => routineMobility,
    Routine.none => routineNone,
  };

  List<String> routineExercises(Routine routine) => switch (routine) {
    Routine.strength || Routine.shortStrength => [
      exChairSquat,
      exGluteBridge,
      exSplitSquat,
      exCalfRaise,
      exPlank,
      exSidePlank,
      exBirdDog,
      exDeadBug,
      exInclinePushUp,
    ],
    Routine.mobility => [
      exHipFlexor,
      exHamstring,
      exQuad,
      exCalfStretch,
      exCatCow,
      exOpenBook,
      exChestStretch,
      exChinTuck,
    ],
    Routine.none => const [],
  };
}

/// Everything about one day: the session step by step, every reason with
/// its label, the routine, and the notes (docs/PLAN.md 9).
///
/// A stop day opens its own card instead: "Rest completely. Let the
/// training sink in. This week: 240 min of riding" has no place on a day
/// that says "seek medical care" (docs/PLAN.md 9.1).
Future<void> showPlanDaySheet(BuildContext context, PlanDay day) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => switch (day.kind) {
        DayKind.medicalStop => _StopSheet(MedicalStopCard(day: day)),
        DayKind.painStop || DayKind.ill => _StopSheet(_StopCard(day: day)),
        DayKind.training || DayKind.rest || DayKind.race => _PlanDaySheet(day),
      },
    );

class _StopSheet extends StatelessWidget {
  const new(this.card);

  final Widget card;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
    child: card,
  );
}

class _PlanDaySheet extends ConsumerWidget {
  const new(this.day);

  final PlanDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final session = day.session;
    final week = ref.watch(planProvider)?.weekOf(day.day);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 6),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            session == null
                ? l10n.routineName(day.routine)
                : l10n.sessionName(session.type),
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(l10n.sessionPurpose(session?.type ?? SessionType.rest)),
          // "Don't race with a fever" belongs wherever the race is shown.
          for (final advice in day.raceAdvice)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.raceAdviceText(advice),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          if (session != null && session.steps.isNotEmpty) ...[
            heading(l10n.planStepsTitle),
            for (final step in session.steps)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• ${l10n.stepText(step)}'),
              ),
            Text(l10n.stepSeatedNote),
            const SizedBox(height: 6),
            Text(
              '${l10n.effortTarget(session.effort)}. '
              '${l10n.talkTest(session.effort.high)}',
            ),
            if (session.heartRateZone case final zone?)
              Text(l10n.sessionHeartRateTarget(zone)),
            if (session.powerLevel case final level?)
              Text(l10n.sessionPowerTarget(level)),
            Text(l10n.sessionEffortWins),
          ],
          if (session == null && day.routine != Routine.none) ...[
            heading(l10n.routineName(day.routine)),
            for (final exercise in l10n.routineExercises(day.routine))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $exercise'),
              ),
            Text(
              day.routine == Routine.mobility
                  ? l10n.routineMobilityHonesty
                  : '${l10n.routineSkipHurts} ${l10n.routineStrengthHonesty}',
            ),
          ],
          if (day.reasons.isNotEmpty) ...[
            heading(l10n.planReasonsTitle),
            for (final reason in day.reasons)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ReasonLine(reason),
              ),
          ],
          for (final note in day.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                l10n.noteText(note, sessionMinutes: session?.minutes ?? 0),
              ),
            ),
          if (week != null) ...[
            heading(l10n.planNumbersTitle),
            Text(l10n.planWeekTarget(week.target.value)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConfidenceChip(week.target.confidence),
                WhyButton(week.target),
              ],
            ),
          ],
          if (day.provisional) ...[
            const SizedBox(height: 12),
            Text(l10n.planProvisional),
          ],
        ],
      ),
    );
  }
}
