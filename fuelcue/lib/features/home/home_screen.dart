import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/db/database.dart';
import '../../data/repository.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../planner/planner_screen.dart';
import '../profile/sweat_test_screen.dart';
import '../review/review_screen.dart';
import '../ride/ride_screen.dart';

/// Where every session starts: one obvious thing to do (plan a ride), and
/// whatever the rider's own history says they should hear.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.onOpenProfile});

  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);
    final active = ref.watch(activeRideProvider).value;
    final rides = ref.watch(ridesProvider).value ?? const <RideRow>[];
    final plans = ref.watch(plansProvider).value ?? const <RidePlanRow>[];
    final sweatTests = ref.watch(sweatTestsProvider).value;
    final profile = ref.watch(profileProvider).value;
    final past = Repository.pastRides(rides);
    final streak = Review.streak(past);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appName)),
      body: PageBody(
        children: [
          if (active != null) _ActiveRideCard(ride: active),
          Card(
            color: theme.colorScheme.primary,
            child: Padding(
              padding: const EdgeInsets.all(Gap.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    // One ride at a time: say why the button waits.
                    active != null
                        ? l10n.homePlanRideBusy
                        : l10n.homePlanRideHint,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(height: Gap.m),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.onPrimary,
                        foregroundColor: theme.colorScheme.primary,
                        // Material's own disabled colours are the card's
                        // colour here, so the button would vanish. A faint
                        // fill and a readable label keep it on the card.
                        disabledBackgroundColor: theme.colorScheme.onPrimary
                            .withValues(alpha: 0.12),
                        disabledForegroundColor: theme.colorScheme.onPrimary
                            .withValues(alpha: 0.75),
                        minimumSize: const Size(Touch.min, 56),
                      ),
                      onPressed: active != null
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const PlannerScreen(),
                              ),
                            ),
                      icon: const Icon(Icons.route),
                      label: Text(l10n.homePlanRide),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (streak > 0) Notice(l10n.homeStreak(streak), tone: Tone.good),
          if (Review.underFueling(past))
            Notice(l10n.homeUnderFueling, tone: Tone.warn),
          if (profile != null &&
              !profile.highCarbEnabled &&
              Review.highCarbEligible(past))
            Notice(
              l10n.homeHighCarbOffer,
              action: TextButton(
                onPressed: onOpenProfile,
                child: Text(l10n.navProfile),
              ),
            ),
          if (sweatTests != null && sweatTests.isEmpty)
            Notice(
              l10n.homeSweatPrompt,
              action: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SweatTestScreen(),
                  ),
                ),
                child: Text(l10n.homeSweatPromptAction),
              ),
            ),
          const _WeightCard(),
          if (plans.isNotEmpty)
            SectionCard(
              title: l10n.homeSavedPlans,
              icon: Icons.bookmark_outline,
              children: [
                for (final plan in plans.take(5))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(plan.name),
                    subtitle: Text(
                      '${l10n.unitKm(Fmt.number(plan.distanceKm))} · '
                      '${Fmt.duration(l10n, Duration(minutes: plan.plannedDurationMin))}',
                    ),
                    trailing: IconButton(
                      tooltip: l10n.actionDelete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () =>
                          ref.read(repositoryProvider).deletePlan(plan.id),
                    ),
                    onTap: active != null
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PlannerScreen(planId: plan.id),
                            ),
                          ),
                  ),
              ],
            ),
          SectionCard(
            title: l10n.homeLastRides,
            icon: Icons.history,
            children: [
              if (rides.isEmpty)
                Text(l10n.homeNoRides)
              else
                for (final ride in rides.take(3))
                  RideTile(ride: ride, locale: locale),
            ],
          ),
        ],
      ),
    );
  }
}

/// One finished ride in a list.
class RideTile extends StatelessWidget {
  const RideTile({super.key, required this.ride, required this.locale});

  final RideRow ride;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final fuel = FuelColors.of(context);
    final score = ride.fuelingScore;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        ride.fullyFueled ? Icons.verified : Icons.directions_bike,
        color: ride.fullyFueled ? fuel.ok : null,
      ),
      title: Text(ride.name.isEmpty ? l10n.planNameDefault : ride.name),
      subtitle: Text(
        '${Fmt.day(ride.startedAt, locale)} · '
        '${l10n.unitKm(Fmt.number(ride.distanceKm))} · '
        '${Fmt.duration(l10n, Duration(seconds: ride.movingSeconds))}',
      ),
      trailing: score == null
          ? const Icon(Icons.chevron_right)
          : Text(
              l10n.historyScore(score.toString()),
              style: Theme.of(context).textTheme.titleSmall,
            ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ReviewScreen(rideId: ride.id)),
      ),
    );
  }
}

class _ActiveRideCard extends ConsumerStatefulWidget {
  const _ActiveRideCard({required this.ride});

  final RideRow ride;

  @override
  ConsumerState<_ActiveRideCard> createState() => _ActiveRideCardState();
}

class _ActiveRideCardState extends ConsumerState<_ActiveRideCard> {
  /// Resume and End both take a moment; a second tap waits for the first.
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resume() => _run(() async {
    final navigator = Navigator.of(context);
    final session = await ref.read(rideSessionProvider.notifier).resume();
    if (session == null || !mounted) return;
    // The card stays busy while the ride screen is open.
    await navigator.push(
      MaterialPageRoute<void>(builder: (_) => RideScreen(session: session)),
    );
  });

  /// Asks first, as the ride screen does: End sits next to Resume, and a
  /// ride that has ended cannot be picked up again.
  Future<void> _end() async {
    if (_busy) return;
    final choice = await confirmEndRide(context);
    if (choice == null || !mounted) return;
    await _endAs(choice);
  }

  Future<void> _endAs(RideEndChoice choice) => _run(() async {
    final navigator = Navigator.of(context);
    final discard = choice == RideEndChoice.discard;
    final id = await ref
        .read(rideSessionProvider.notifier)
        .endAbandoned(discard: discard);
    // Not this card's own `mounted`: ending the ride is what takes the card
    // off Home, often before the end has finished. The navigator outlives
    // it.
    if (id == null || discard || !navigator.mounted) return;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewScreen(rideId: id, fresh: true),
      ),
    );
  });

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final fuel = FuelColors.of(context);

    return SectionCard(
      title: l10n.homeResumeTitle,
      icon: Icons.play_circle_outline,
      accent: fuel.ok,
      children: [
        Text(
          l10n.homeResumeBody(Fmt.dayAndTime(widget.ride.startedAt, locale)),
        ),
        const SizedBox(height: Gap.m),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : _resume,
                child: Text(l10n.homeResume),
              ),
            ),
            const SizedBox(width: Gap.s),
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : _end,
                child: Text(l10n.homeEndRide),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WeightCard extends ConsumerWidget {
  const _WeightCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final entries = ref.watch(weightsProvider).value ?? const <WeightEntry>[];
    // The seven days end on the rider's own calendar day, the same day a
    // weigh-in is stored under, not on the UTC date.
    final average = ref.watch(repositoryProvider).weightAverage(entries);
    return SectionCard(
      title: l10n.weightTrendTitle,
      icon: Icons.monitor_weight_outlined,
      children: [
        if (average == null)
          Text(l10n.weightTrendEmpty)
        else
          Text(
            l10n.weightValue(average.toStringAsFixed(1)),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
        const SizedBox(height: Gap.s),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: () => showWeightDialog(context, ref),
            icon: const Icon(Icons.add),
            label: Text(l10n.weightLogToday),
          ),
        ),
      ],
    );
  }
}

/// Asks for today's weight and stores it.
Future<void> showWeightDialog(BuildContext context, WidgetRef ref) async {
  final l10n = L10n.of(context);
  final controller = TextEditingController();
  final form = GlobalKey<FormState>();
  final kg = await showDialog<double>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.weightLogToday),
      content: Form(
        key: form,
        child: NumberField(
          controller: controller,
          label: l10n.weightLabel,
          min: Limits.weightKgMin,
          max: Limits.weightKgMax,
          decimal: true,
          decimals: Limits.weightDecimals,
          textInputAction: TextInputAction.done,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.of(context).pop(Fmt.parse(controller.text));
            }
          },
          child: Text(l10n.actionSave),
        ),
      ],
    ),
  );
  if (kg != null) {
    await ref.read(repositoryProvider).logWeightToday(kg);
  }
}
