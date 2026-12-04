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

/// What the rider chose in "End this ride?". Null means keep riding.
enum RideEndChoice { save, discard }

/// Asks before a ride ends, from the ride screen or from Home: ending is for
/// good, and End sits next to buttons a rider reaches for.
Future<RideEndChoice?> confirmEndRide(BuildContext context) {
  final l10n = L10n.of(context);
  return showDialog<RideEndChoice>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.rideEndTitle),
      actionsOverflowButtonSpacing: Gap.s,
      actionsOverflowAlignment: OverflowBarAlignment.center,
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(RideEndChoice.save),
          child: Text(l10n.rideEndSave),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.rideKeepGoing),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(RideEndChoice.discard),
          child: Text(l10n.rideEndDiscard),
        ),
      ],
    ),
  );
}

/// The screen a rider glances at on the road.
///
/// Rules this layout follows, all from the blueprint:
///  * One cue at a time, in the biggest type on the screen (28 sp or more).
///  * Every control is at least 64 dp tall, for gloves and a moving bar.
///  * No typing while moving: while a cue is up, the bottom half of the
///    screen is its Done button, with Later and Skip smaller above it. The
///    logging buttons come back once it is answered, so a stab at the
///    bottom of the screen never logs a refill or a symptom by mistake.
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

  /// The list above the answers. It is the same list with or without a cue,
  /// so it keeps its offset across cues; [_onRideUi] puts each new cue back
  /// at the top, where the rider looks for it.
  final _scroll = ScrollController();
  String? _shownCueId;

  RideSession get _session => widget.session;

  /// A new cue (or none) is up: scroll back to the top so its text is in
  /// view. Without this, a rider who scrolled down to "Cramps or dizzy"
  /// would get the cool-down cue drawn above the visible part of the list.
  void _onRideUi() {
    final id = _session.state.value.view.activeCue?.id;
    if (id == _shownCueId) return;
    _shownCueId = id;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void initState() {
    super.initState();
    _shownCueId = _session.state.value.view.activeCue?.id;
    _session.state.addListener(_onRideUi);
    _keepAwake = ref.read(keepAwakeProvider);
    ref
        .read(repositoryProvider)
        .setting(Repository.settingKeepScreenOn)
        // Off unless the rider chose it: cues come by voice and vibration,
        // and the screen is the biggest drain on a long ride.
        .then((value) => _keepAwake(value == 'on'));
  }

  @override
  void didUpdateWidget(RideScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.state.removeListener(_onRideUi);
      widget.session.state.addListener(_onRideUi);
      _onRideUi();
    }
  }

  @override
  void dispose() {
    _session.state.removeListener(_onRideUi);
    _scroll.dispose();
    _keepAwake(false);
    super.dispose();
  }

  Future<void> _confirmEnd() async {
    final choice = await confirmEndRide(context);
    if (choice == null || !mounted) return;
    final discard = choice == RideEndChoice.discard;
    final navigator = Navigator.of(context);
    setState(() => _ending = true);
    final id = await ref
        .read(rideSessionProvider.notifier)
        .finish(discard: discard);
    if (!mounted) return;
    if (discard || id == null) {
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
          // The list runs behind the navigation bar; its end stops above it,
          // so the last food can be read and tapped.
          padding: EdgeInsets.fromLTRB(
            Gap.m,
            0,
            Gap.m,
            Gap.l + MediaQuery.paddingOf(context).bottom,
          ),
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
    // Scroll-controlled, so the sheet is as tall as its four glove-sized
    // buttons need instead of the default 9/16 of the screen, which cut
    // off 500 mL on a 360x640 phone. It scrolls if even that does not fit.
    final ml = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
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
              child: LayoutBuilder(
                builder: (context, box) {
                  final list = ListView(
                    controller: _scroll,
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
                            // A teaching picture, not a measurement
                            // (blueprint, "The fuel tank"): a bar and rough
                            // words, never a percentage or grams.
                            child: Gauge(
                              label: l10n.rideFuel,
                              icon: Icons.bolt,
                              fraction: view.tankFraction,
                              color: fuel.eat,
                              levelWords: l10n.rideFuelLevel(
                                _roughLevel(view.tankFraction),
                              ),
                              caption: l10n.rideFuelNote,
                              // [BLUEPRINT] "At a stop ... the tank refills
                              // with a wave"; never while moving.
                              wave: catchUp != null && !view.moving,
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
                      // While a cue holds the bottom of the screen, the
                      // symptom button stays reachable here, away from Done.
                      if (cue != null) ...[
                        const SizedBox(height: Gap.l),
                        _symptomButton(l10n, fuel),
                      ],
                    ],
                  );
                  if (cue == null) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: list),
                        _loggingButtons(l10n, fuel),
                      ],
                    );
                  }
                  // The bottom half is the answer. Only when half is too
                  // short for Done under Later and Skip (a phone on its
                  // side) does the answer take more, or fold into one row.
                  final full = _CueAnswers.fullHeight(cue);
                  final half = box.maxHeight / 2;
                  final height = half >= full
                      ? half
                      : box.maxHeight - full >= _CueAnswers.minCueRoom
                      ? full
                      : half;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: list),
                      SizedBox(
                        height: height,
                        child: _CueAnswers(
                          cue: cue,
                          session: _session,
                          compact: height < full,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The fuel tank's level in rough words, for a screen reader.
  static String _roughLevel(double fraction) {
    final quarters = (fraction.clamp(0.0, 1.0) * 4).round();
    return const [
      'empty',
      'quarter',
      'half',
      'threeQuarters',
      'full',
    ][quarters];
  }

  Widget _symptomButton(L10n l10n, FuelColors fuel) => SizedBox(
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
  );

  /// What a rider logs or reports when no cue is waiting for an answer.
  Widget _loggingButtons(L10n l10n, FuelColors fuel) => Padding(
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
        _symptomButton(l10n, fuel),
      ],
    ),
  );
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
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: color),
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
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.m,
          vertical: Gap.xl,
        ),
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

/// A cue's colour and icon. The colour is never alone: the icon and the
/// title say the same.
(Color, Color, IconData) _cueLook(BuildContext context, Cue cue) {
  final fuel = FuelColors.of(context);
  final scheme = Theme.of(context).colorScheme;
  return switch (cue.kind) {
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
}

/// The one thing to do right now. Its answers sit in [_CueAnswers], at the
/// bottom of the screen.
class _CueCard extends StatelessWidget {
  const _CueCard({required this.cue, required this.session});

  final Cue cue;
  final RideSession session;

  @override
  Widget build(BuildContext context) {
    final (back, front, icon) = _cueLook(context, cue);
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
            ],
          ),
        ),
      ),
    );
  }
}

/// The answers to the cue on screen: one big Done filling the bottom half
/// (blueprint: "The bottom half of the screen is one Done button"), with
/// Later and Skip smaller above it when the cue allows them.
///
/// Every answer names the cue it was drawn for. If a newer cue has taken
/// its place by the time the tap lands, the tap answers nothing, the same
/// guard a stale notification button gets.
class _CueAnswers extends StatelessWidget {
  const _CueAnswers({
    required this.cue,
    required this.session,
    required this.compact,
  });

  final Cue cue;
  final RideSession session;

  /// Too little height for Done under Later and Skip: one row instead.
  final bool compact;

  static const _doneMin = Touch.ride * 1.5;

  /// The cue text keeps at least this much room above a [compact] answer.
  static const minCueRoom = 120.0;

  /// The height Done needs under Later and Skip, padding included.
  static double fullHeight(Cue cue) =>
      (cue.kind.isIntake ? Touch.ride + Gap.s : 0) + _doneMin + Gap.m;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final (back, front, _) = _cueLook(context, cue);
    final done = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: back,
        foregroundColor: front,
        minimumSize: const Size.fromHeight(Touch.ride),
        textStyle: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      onPressed: () => session.respond(CueResponse.done, cueId: cue.id),
      icon: const Icon(Icons.check, size: 40),
      label: Text(l10n.actionDone),
    );
    final other = OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(Touch.ride),
      side: BorderSide(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        width: 2,
      ),
      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    );
    final smaller = [
      if (cue.kind.isIntake && !cue.returned)
        OutlinedButton(
          style: other,
          onPressed: () => session.respond(CueResponse.later, cueId: cue.id),
          child: Text(l10n.actionLater),
        ),
      if (cue.kind.isIntake)
        OutlinedButton(
          style: other,
          onPressed: () => session.respond(CueResponse.skip, cueId: cue.id),
          child: Text(l10n.actionSkip),
        ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.m),
      child: compact
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final button in smaller) ...[
                  Expanded(child: button),
                  const SizedBox(width: Gap.s),
                ],
                Expanded(flex: 2, child: done),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (smaller.isNotEmpty) ...[
                  Row(
                    children: [
                      for (final (i, button) in smaller.indexed) ...[
                        if (i > 0) const SizedBox(width: Gap.s),
                        Expanded(child: button),
                      ],
                    ],
                  ),
                  const SizedBox(height: Gap.s),
                ],
                Expanded(child: done),
              ],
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
