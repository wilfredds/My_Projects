import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/db/database.dart';
import '../../data/repository.dart';
import '../../l10n/app_localizations.dart';
import '../../ride/ride_io.dart';
import '../../ride/ride_session.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../review/review_screen.dart';

/// The screen a rider glances at on the road.
///
/// Rules this layout follows, all from the blueprint:
///  * One cue at a time, in the biggest type on the screen (28 sp or more).
///  * Every control is at least 64 dp tall, for gloves and a moving bar.
///  * The answer buttons sit at the bottom of the card, under the thumb.
///  * Colour always comes with an icon or a word.
///  * It never has to be looked at: voice and vibration carry the same cue.
class RideScreen extends ConsumerStatefulWidget {
  const RideScreen({super.key, required this.session});

  final RideSession session;

  @override
  ConsumerState<RideScreen> createState() => _RideScreenState();
}

class _RideScreenState extends ConsumerState<RideScreen> {
  late final Future<void> Function(bool) _keepAwake;
  bool _ending = false;

  RideSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _keepAwake = ref.read(keepAwakeProvider);
    ref
        .read(repositoryProvider)
        .setting(Repository.settingKeepScreenOn)
        // Off unless the rider chose it: cues come by voice and vibration,
        // and the screen is the biggest drain on a long ride.
        .then((value) => _keepAwake(value == 'on'));
  }

  @override
  void dispose() {
    _keepAwake(false);
    super.dispose();
  }

  Future<void> _confirmEnd() async {
    final l10n = L10n.of(context);
    final choice = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.rideEndTitle),
        actionsOverflowButtonSpacing: Gap.s,
        actionsOverflowAlignment: OverflowBarAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.rideEndSave),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: Text(l10n.rideKeepGoing),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.rideEndDiscard),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    final navigator = Navigator.of(context);
    setState(() => _ending = true);
    final id = await ref
        .read(rideSessionProvider.notifier)
        .finish(discard: choice);
    if (!mounted) return;
    if (choice || id == null) {
      navigator.pop();
    } else {
      await navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ReviewScreen(rideId: id, fresh: true),
        ),
      );
    }
  }

  Future<void> _logFood() async {
    final l10n = L10n.of(context);
    final tagalog = Localizations.localeOf(context).languageCode == 'tl';
    final all = ref.read(foodsProvider).value ?? const <FoodRow>[];
    final packedIds = {for (final item in _session.setup.pantry) item.id};
    // What they packed comes first: it is what is in their pocket.
    final foods = [
      ...all.where((f) => packedIds.contains(f.id)),
      ...all.where((f) => !packedIds.contains(f.id) && !f.isDrink),
    ];
    final picked = await showModalBottomSheet<FoodRow>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (context, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.l),
          children: [
            Text(
              l10n.rideLogFoodTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: Gap.s),
            for (final food in foods)
              ListTile(
                minTileHeight: Touch.ride,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  tagalog ? food.nameTl ?? food.name : food.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text(
                  l10n.baonCarbsLine(
                    Fmt.number(food.carbsG),
                    tagalog
                        ? food.portionLabelTl ?? food.portionLabel
                        : food.portionLabel,
                  ),
                ),
                onTap: () => Navigator.of(context).pop(food),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    _session.logIntake(
      ManualIntake(
        carbsG: picked.carbsG,
        sodiumMg: picked.sodiumMg.toDouble(),
        fluidMl: picked.fluidMl.toDouble(),
        foodId: picked.id,
        fromBottle: picked.isDrink,
        // A packed food picked here came out of the pocket, so later cues
        // must stop offering it.
        fromPocket: packedIds.contains(picked.id),
      ),
    );
  }

  Future<void> _logDrink() async {
    final l10n = L10n.of(context);
    final fuel = FuelColors.of(context);
    final ml = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.rideLogDrinkTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: Gap.m),
              for (final amount in const [100, 200, 300, 500])
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.s),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: fuel.drink,
                      foregroundColor: fuel.onDrink,
                      minimumSize: const Size.fromHeight(Touch.ride),
                      textStyle: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(amount),
                    child: Text(l10n.unitMl(amount.toString())),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (ml == null) return;
    _session.logIntake(ManualIntake(fluidMl: ml.toDouble(), fromBottle: true));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_session.name.isEmpty ? l10n.appName : _session.name),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: Gap.s),
            child: TextButton.icon(
              onPressed: _ending ? null : _confirmEnd,
              icon: const Icon(Icons.stop_circle_outlined),
              label: Text(l10n.rideEnd),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ValueListenableBuilder<RideUi>(
          valueListenable: _session.state,
          builder: (context, ui, _) => _body(context, ui),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, RideUi ui) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final fuel = FuelColors.of(context);
    final view = ui.view;
    final cue = view.activeCue;
    final catchUp = view.catchUp;

    final String? status = !ui.gps
        ? switch (ui.location) {
            LocationAccess.off => l10n.rideGpsOff,
            LocationAccess.approximate => l10n.rideGpsApproximate,
            LocationAccess.notAsked ||
            LocationAccess.blocked => l10n.rideGpsRefused,
            LocationAccess.ready ||
            LocationAccess.unavailable => l10n.rideNoGps,
          }
        : view.descentHold
        ? l10n.rideHold
        : !view.moving
        ? l10n.ridePaused
        : null;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (view.persistentHeatWarning)
              Container(
                color: fuel.heat,
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.m,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(Icons.dangerous, color: fuel.onHeat, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.rideExtremeBanner,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: fuel.onHeat,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.bottomStart,
                      child: _Readout(
                        label: l10n.rideTime,
                        value: Fmt.clock(view.rideClock),
                        big: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: Gap.m),
                  _Readout(
                    label: l10n.rideDistance,
                    value: l10n.unitKm(view.distanceKm.toStringAsFixed(1)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, 0),
              child: Row(
                children: [
                  // Flexible: with large text, the chip and the GPS status
                  // share the line instead of pushing each other off it.
                  Flexible(
                    child: _HeatChip(
                      view: view,
                      label: _session.text.band(view.band),
                    ),
                  ),
                  if (status != null) ...[
                    const SizedBox(width: Gap.s),
                    Icon(
                      !ui.gps
                          ? Icons.gps_off
                          : view.descentHold
                          ? Icons.trending_down
                          : Icons.pause_circle_outline,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(status, style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Gap.m),
                children: [
                  if (cue != null)
                    _CueCard(cue: cue, session: _session)
                  else if (catchUp == null)
                    _Idle(text: l10n.rideWaiting),
                  if (catchUp != null) ...[
                    if (cue != null) const SizedBox(height: Gap.m),
                    _CatchUpCard(card: catchUp, session: _session),
                  ],
                  const SizedBox(height: Gap.m),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Gauge(
                          label: l10n.rideFuel,
                          icon: Icons.bolt,
                          fraction: view.tankFraction,
                          color: fuel.eat,
                          caption: view.carb.eats
                              ? l10n.rideEaten(
                                  view.carbsLoggedG.round().toString(),
                                  view.carbsPlannedG.round().toString(),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: Gap.m),
                      Expanded(
                        child: Gauge(
                          label: l10n.rideWater,
                          icon: Icons.water_drop,
                          fraction: view.bottleFraction,
                          color: fuel.drink,
                          caption: l10n.rideDrunk(
                            view.fluidLoggedMl.round().toString(),
                            view.fluidPlannedMl.round().toString(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.m),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _RideButton(
                          icon: Icons.lunch_dining,
                          label: l10n.rideIAte,
                          onPressed: _logFood,
                        ),
                      ),
                      const SizedBox(width: Gap.s),
                      Expanded(
                        child: _RideButton(
                          icon: Icons.water_drop,
                          label: l10n.rideIDrank,
                          onPressed: _logDrink,
                        ),
                      ),
                      const SizedBox(width: Gap.s),
                      Expanded(
                        child: _RideButton(
                          icon: Icons.local_drink,
                          label: l10n.rideRefilled,
                          onPressed: _session.setup.bottleCapacityMl > 0
                              ? _session.refill
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gap.s),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(Touch.ride),
                        foregroundColor: fuel.heat,
                        side: BorderSide(color: fuel.heat, width: 2),
                      ),
                      onPressed: _session.reportSymptom,
                      icon: const Icon(Icons.sick_outlined),
                      label: Text(l10n.rideSymptom),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout({required this.label, required this.value, this.big = false});

  final String label;
  final String value;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: theme.textTheme.labelMedium),
        Text(
          value,
          style:
              (big
                      ? theme.textTheme.displaySmall
                      : theme.textTheme.headlineSmall)
                  ?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
        ),
      ],
    );
  }
}

class _HeatChip extends StatelessWidget {
  const _HeatChip({required this.view, required this.label});

  final RideView view;
  final String label;

  @override
  Widget build(BuildContext context) {
    final fuel = FuelColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final hot = view.band >= HeatBand.danger;
    final warm = view.band >= HeatBand.extremeCaution;
    final color = hot
        ? fuel.heat
        : warm
        ? fuel.eat
        : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.thermostat, size: 18, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              view.heatKnown ? '${view.heatIndexC.round()}°C · $label' : label,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _Idle extends StatelessWidget {
  const _Idle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fuel = FuelColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: Gap.xl),
        child: Column(
          children: [
            Icon(Icons.check_circle_outline, size: 56, color: fuel.ok),
            const SizedBox(height: Gap.s),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// The one thing to do right now.
class _CueCard extends StatelessWidget {
  const _CueCard({required this.cue, required this.session});

  final Cue cue;
  final RideSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final fuel = FuelColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (Color back, Color front, IconData icon) = switch (cue.kind) {
      CueKind.drink => (fuel.drink, fuel.onDrink, Icons.water_drop),
      CueKind.eat ||
      CueKind.drinkAndEat ||
      CueKind.missedMeals => (fuel.eat, fuel.onEat, Icons.lunch_dining),
      CueKind.heatWarning ||
      CueKind.coolDown ||
      CueKind.shadeStop => (fuel.heat, fuel.onHeat, Icons.thermostat),
      CueKind.refill => (fuel.drink, fuel.onDrink, Icons.local_drink),
      CueKind.plainWater ||
      CueKind.watchdog => (scheme.primary, scheme.onPrimary, Icons.info),
    };
    final answer = FilledButton.styleFrom(
      backgroundColor: front,
      foregroundColor: back,
      minimumSize: const Size.fromHeight(72),
      textStyle: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
    );
    final other = OutlinedButton.styleFrom(
      foregroundColor: front,
      side: BorderSide(color: front, width: 2),
      minimumSize: const Size.fromHeight(Touch.ride),
      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    );

    return Semantics(
      liveRegion: true,
      container: true,
      child: Card(
        color: back,
        child: Padding(
          padding: const EdgeInsets.all(Gap.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, color: front, size: 32),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: Text(
                      session.text.title(cue).toUpperCase(),
                      style: TextStyle(
                        color: front,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.s),
              Text(
                session.text.sentence(cue),
                style: TextStyle(
                  color: front,
                  fontSize: Touch.cueText,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: Gap.m),
              FilledButton.icon(
                style: answer,
                onPressed: () => session.respond(CueResponse.done),
                icon: const Icon(Icons.check, size: 30),
                label: Text(l10n.actionDone),
              ),
              if (cue.kind.isIntake) ...[
                const SizedBox(height: Gap.s),
                Row(
                  children: [
                    if (!cue.returned) ...[
                      Expanded(
                        child: OutlinedButton(
                          style: other,
                          onPressed: () => session.respond(CueResponse.later),
                          child: Text(l10n.actionLater),
                        ),
                      ),
                      const SizedBox(width: Gap.s),
                    ],
                    Expanded(
                      child: OutlinedButton(
                        style: other,
                        onPressed: () => session.respond(CueResponse.skip),
                        child: Text(l10n.actionSkip),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// What to do while stopped: the one moment a rider has both hands free.
class _CatchUpCard extends StatelessWidget {
  const _CatchUpCard({required this.card, required this.session});

  final CatchUpCard card;
  final RideSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return SectionCard(
      title: l10n.catchUpTitle,
      icon: Icons.pause_circle_outline,
      children: [
        for (final item in card.items)
          Padding(
            padding: const EdgeInsets.only(top: Gap.s),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    session.text.catchUp(item),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: Gap.s),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(96, Touch.ride),
                  ),
                  onPressed: () => session.completeCatchUp(item.kind),
                  child: Text(l10n.actionDone),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RideButton extends StatelessWidget {
  const _RideButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(Touch.ride),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      ),
      onPressed: onPressed,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
