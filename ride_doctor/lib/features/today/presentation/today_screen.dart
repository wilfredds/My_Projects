import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/app/router/app_router.dart';
import 'package:ride_doctor/app/widgets/confidence_chip.dart';
import 'package:ride_doctor/app/widgets/form_fields.dart';
import 'package:ride_doctor/app/widgets/why_sheet.dart';
import 'package:ride_doctor/core/app/environment.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/calculators/presentation/my_numbers_provider.dart';
import 'package:ride_doctor/features/onboarding/data/onboarding_providers.dart';
import 'package:ride_doctor/features/onboarding/presentation/onboarding_screen.dart';
import 'package:ride_doctor/features/plan/data/plan_providers.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/plan/presentation/check_in_screen.dart';
import 'package:ride_doctor/features/plan/presentation/plan_widgets.dart';
import 'package:ride_doctor/features/profile/data/profile_providers.dart';
import 'package:ride_doctor/features/race_prep/data/race_providers.dart';
import 'package:ride_doctor/features/race_prep/domain/countdown.dart';
import 'package:ride_doctor/features/race_prep/domain/race_event.dart';
import 'package:ride_doctor/features/race_prep/presentation/race_text.dart';
import 'package:ride_doctor/features/weather/data/weather_providers.dart';
import 'package:ride_doctor/features/weather/presentation/weather_card.dart';
import 'package:ride_doctor/l10n/l10n.dart';

/// The home screen (PROMPT.md section 11): today's session with its heat
/// and best time, the check-in, the weather, the race countdown, and a way
/// to report a warning sign at any time.
class TodayScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final profile = ref.watch(riderProfileProvider).value;
    final numbers = ref.watch(myNumbersProvider);
    final readiness = ref.watch(latestReadinessProvider).value;
    final settingsStored = ref.watch(storedPlanSettingsProvider).value;
    final settingsLoaded = ref.watch(storedPlanSettingsProvider).hasValue;
    final hardCleared =
        ref
            .watch(clearancesProvider)
            .value
            ?.any((c) => c.kind == ClearanceKind.hardTraining) ??
        false;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.todayTitle),
        actions: [
          IconButton(
            // The tooltip doubles as the screen-reader label for this
            // icon-only button.
            tooltip: l10n.settingsTitle,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.read(planTickProvider.notifier).tick();
            await ref.read(weatherStatusProvider.notifier).refresh();
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (profile != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
                  child: Text(
                    l10n.todayGreeting(profile.displayName),
                    style: theme.textTheme.headlineLarge,
                  ),
                ),
              if ((readiness?.anyYes ?? false) && !hardCleared) ...[
                const ReadinessAdvice(),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    // Confirmed first: one stray tap would lift the effort
                    // cap for good, and there is no way to take it back.
                    onPressed: () async {
                      final confirmed = await confirmClearance(
                        context,
                        message: l10n.readinessClearedConfirm,
                        confirmLabel: l10n.readinessCleared,
                      );
                      if (!confirmed) return;
                      // The day it is tapped, not the day this screen was
                      // built: the app may have been open since yesterday.
                      await PlanActions(ref).clear(
                        ClearanceKind.hardTraining,
                        CalendarDay.of(ref.read(clockProvider)()),
                      );
                    },
                    child: Text(l10n.readinessCleared),
                  ),
                ),
              ],
              const TodayPlanCard(),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => context.push(AppRoutes.week),
                    child: Text(l10n.planSeeWeek),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.health_and_safety_outlined),
                    onPressed: () => showWarningSignSheet(context),
                    label: Text(l10n.warningNow),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const _RaceCard(),
              SectionCard(
                title: l10n.checkInTitle,
                children: [
                  PromptRow(
                    text: l10n.checkInPrompt,
                    actionLabel: l10n.checkInOpen,
                    onPressed: () => context.push(AppRoutes.checkIn),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const WeatherCard(),
              const SizedBox(height: 16),
              if (settingsLoaded && settingsStored == null) ...[
                SectionCard(
                  title: l10n.planSetupTitle,
                  children: [
                    PromptRow(
                      text: l10n.planSetupPrompt,
                      actionLabel: l10n.planSetupOpen,
                      onPressed: () => context.push(AppRoutes.planSetup),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (numbers != null) ...[
                SectionCard(
                  title: l10n.todayNumbersTitle,
                  children: [
                    Text(
                      l10n.todayNumbersBody(numbers.maxHr.value),
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConfidenceChip(numbers.maxHr.confidence),
                        WhyButton(numbers.maxHr),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () => context.go(AppRoutes.numbers),
                      child: Text(l10n.todayOpenNumbers),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (!numbers.canCalculateGearing) ...[
                  SectionCard(
                    title: l10n.todayBikePromptTitle,
                    children: [
                      PromptRow(
                        text: l10n.todayBikePromptBody,
                        actionLabel: l10n.todayAddBike,
                        onPressed: () => context.push(AppRoutes.editBike),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Report a warning sign at any time, not only in the evening check-in:
/// from the moment it is saved, the plan shows only "stop and seek medical
/// care" (docs/PLAN.md 7.1).
Future<void> showWarningSignSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => const _WarningSignSheet(),
    );

class _WarningSignSheet extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_WarningSignSheet> createState() => _WarningSignSheetState();
}

class _WarningSignSheetState extends ConsumerState<_WarningSignSheet> {
  final _signs = <WarningSign>{};

  Future<void> _save() async {
    if (_signs.isEmpty) return;
    final navigator = Navigator.of(context);
    final repository = await ref.read(planRepositoryProvider.future);
    // The day it is saved, read now: the app may have been open since
    // yesterday. The repository adds the signs to that day's record and
    // leaves its other answers alone.
    await repository.reportWarningSigns(
      CalendarDay.of(ref.read(clockProvider)()),
      _signs,
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.checkInWarningQuestion, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(l10n.medicalStopEmergency, style: theme.textTheme.bodyMedium),
          WarningSignPicker(
            selected: _signs,
            onChanged: (sign, on) =>
                setState(() => on ? _signs.add(sign) : _signs.remove(sign)),
          ),
          FilledButton(
            onPressed: _signs.isEmpty ? null : _save,
            child: Text(l10n.checkInSave),
          ),
        ],
      ),
    );
  }
}

/// The race countdown on the home screen: the next race coming up, or - when
/// the last one has just been ridden and not yet debriefed - a nudge to
/// record it while the memory is fresh. Shows nothing if there is neither.
class _RaceCard extends ConsumerWidget {
  const new();

  /// How long after a race the debrief nudge stays on the home screen.
  static const _debriefWindow = Duration(days: 14);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    // The clock provider hands out a function and so never notifies. The
    // plan tick does, each time the app comes back to the front: without
    // it this card would still say "tomorrow" on race morning.
    ref.watch(planTickProvider);
    final now = ref.watch(clockProvider)();
    final races = ref.watch(racesProvider).value ?? const <RaceEvent>[];
    final debriefs = ref.watch(raceDebriefsProvider).value ?? const {};

    final next = races
        .where((race) => !race.startsAt.isBefore(now))
        .firstOrNull;
    final awaitingDebrief = races.reversed
        .where(
          (race) =>
              race.startsAt.isBefore(now) &&
              now.difference(race.startsAt) < _debriefWindow &&
              !debriefs.containsKey(race.id),
        )
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (awaitingDebrief != null) ...[
          SectionCard(
            title: l10n.raceDebriefTitle,
            children: [
              PromptRow(
                text: l10n.todayDebriefPrompt(awaitingDebrief.name),
                actionLabel: l10n.debriefStart,
                onPressed: () =>
                    context.push(AppRoutes.raceDebrief(awaitingDebrief.id)),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (next != null) ...[
          SectionCard(
            title: next.name,
            children: [
              Text(
                l10n.raceWhen(daysUntil(now: now, raceStart: next.startsAt)),
                style: theme.textTheme.displaySmall,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.modeTitle(
                  countdownMode(now: now, raceStart: next.startsAt),
                ),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => context.push(AppRoutes.raceDetail(next.id)),
                child: Text(l10n.todayRaceOpen),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}
