import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../ride/battery_estimate.dart';
import '../../app/theme.dart';
import '../../data/db/database.dart';
import '../../data/repository.dart';
import '../../l10n/app_localizations.dart';
import '../../ride/cue_text.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../ride/ride_screen.dart';
import 'ride_check_screen.dart';

/// The pre-ride brief: targets, a packing list, and what the ride will say.
///
/// Nothing on this screen is computed here. The planner dry-runs the real
/// engine, so what the brief promises is exactly what the ride will do.
class BriefScreen extends ConsumerStatefulWidget {
  const BriefScreen({super.key, required this.draft});

  final PlanDraft draft;

  @override
  ConsumerState<BriefScreen> createState() => _BriefScreenState();
}

/// [draft] as it stands when the ride starts at [now].
///
/// A fetched forecast's points are offsets from the planned start, and the
/// ride reads them from the moment it really starts. So they are moved to
/// count from [now]; when, moved, they no longer cover the ride, the
/// forecast is dropped. A heat index typed by hand is one point that holds
/// all ride, and stays. Returns [draft] itself when nothing changes.
///
/// The engine reads the forecast as steps (the latest point at or before
/// the moment), and the points are an hour apart, on the clock hour. So
/// the moved forecast covers the ride when one point is at or before the
/// start and one lies within the ride's last hour: from start to finish,
/// the reading in force is then under an hour old, as for a ride started
/// on time. A point at or after the finish is not needed: the last hourly
/// point passes the planned finish by anything from a minute to an hour,
/// so asking for one would drop a forecast a few minutes late.
PlanDraft startingAt(PlanDraft draft, DateTime now) {
  if (draft.weatherLat == null || draft.heat.isEmpty) return draft;
  final shift = now.difference(draft.startTime);
  // The forecast is hourly: a minute either way changes nothing.
  if (shift.abs() < const Duration(minutes: 1)) return draft;
  final heat = [
    for (final point in draft.heat)
      HeatPoint(point.offset - shift, point.heatIndexC),
  ];
  final covers =
      heat.any((p) => p.offset <= Duration.zero) &&
      heat.any((p) => p.offset > draft.duration - _forecastStep);
  return PlanDraft(
    id: draft.id,
    name: draft.name,
    distanceKm: draft.distanceKm,
    climbM: draft.climbM,
    duration: draft.duration,
    startTime: now,
    intensity: draft.intensity,
    bottles: draft.bottles,
    bottleMl: draft.bottleMl,
    packed: draft.packed,
    heat: covers ? heat : const [],
    route: draft.route,
    weatherLat: covers ? draft.weatherLat : null,
    weatherLon: covers ? draft.weatherLon : null,
  );
}

/// How far apart a fetched forecast's points are (Open-Meteo's hourly
/// data, `WeatherClient`).
const Duration _forecastStep = Duration(hours: 1);

class _BriefScreenState extends ConsumerState<BriefScreen> {
  /// The plan as it now stands: the rider's, until a start at another time
  /// moves or drops its forecast ([startingAt]).
  late PlanDraft _draft = widget.draft;
  late Future<RideBrief> _brief = _plan();
  late final Future<int?> _batteryLevel = ref
      .read(phoneReadinessProvider)
      .batteryLevel();
  String? _savedId;
  bool _busy = false;

  /// Set when Start dropped a forecast that no longer covers the ride.
  String? _heatNote;

  /// Every food in the Baon library, for naming the foods the brief
  /// suggests. Loaded with the plan.
  Map<String, FoodRow> _library = const {};

  Future<RideBrief> _plan() async {
    final repo = ref.read(repositoryProvider);
    final input = await repo.planInput(_draft);
    _library = {for (final food in await repo.foods()) food.id: food};
    return RidePlanner.plan(input);
  }

  Future<String> _save(RideBrief brief) async {
    final draft = _draft;
    final id = await ref
        .read(repositoryProvider)
        .savePlan(
          PlanDraft(
            id: _savedId ?? draft.id,
            name: draft.name,
            distanceKm: draft.distanceKm,
            climbM: draft.climbM,
            duration: draft.duration,
            startTime: draft.startTime,
            intensity: draft.intensity,
            bottles: draft.bottles,
            bottleMl: draft.bottleMl,
            packed: draft.packed,
            heat: draft.heat,
            route: draft.route,
            weatherLat: draft.weatherLat,
            weatherLon: draft.weatherLon,
          ),
          brief,
        );
    _savedId = id;
    return id;
  }

  Future<void> _saveForLater(RideBrief brief) async {
    final l10n = L10n.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    await _save(brief);
    if (!mounted) return;
    showMessage(context, l10n.briefSaved);
    navigator.popUntil((route) => route.isFirst);
  }

  Future<void> _start(RideBrief shown) async {
    final navigator = Navigator.of(context);
    final l10n = L10n.of(context);
    setState(() => _busy = true);
    if (!await _ready()) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    var brief = shown;
    // The brief may have been open a while, or the ride may start early:
    // the forecast must be read from now, not from the planned start.
    final moved = startingAt(_draft, DateTime.now());
    if (!identical(moved, _draft)) {
      final dropped = _draft.weatherLat != null && moved.weatherLat == null;
      _draft = moved;
      final replanned = _plan();
      if (dropped) {
        // The targets change with the heat: show them before anything
        // starts.
        if (mounted) {
          setState(() {
            _brief = replanned;
            _heatNote = l10n.briefHeatMoved;
            _busy = false;
          });
        }
        return;
      }
      brief = await replanned;
    }
    final planId = await _save(brief);
    final session = await ref
        .read(rideSessionProvider.notifier)
        .start(setup: brief.setup, name: _draft.name, planId: planId);
    if (!mounted) return;
    navigator.popUntil((route) => route.isFirst);
    await navigator.push(
      MaterialPageRoute<void>(builder: (_) => RideScreen(session: session)),
    );
  }

  /// The pre-ride check: location, notifications and, once, battery
  /// optimisation. Shown only when something is missing. Returns false
  /// when the rider went back instead of starting.
  Future<bool> _ready() async {
    final navigator = Navigator.of(context);
    final repo = ref.read(repositoryProvider);
    final readiness = await readinessOf(ref.read(phoneReadinessProvider), repo);
    final batterySeen =
        await repo.setting(Repository.settingBatteryPromptSeen) == 'on';
    if (!needsCheck(readiness, batterySeen: batterySeen)) return true;
    final start = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => RideCheckScreen(
          initial: readiness,
          showBattery: !readiness.battery && !batterySeen,
        ),
      ),
    );
    return start ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.briefTitle)),
      body: FutureBuilder<RideBrief>(
        future: _brief,
        builder: (context, snapshot) {
          final brief = snapshot.data;
          if (brief == null) return const Loading();
          final blocked = _busy || ref.watch(activeRideProvider).value != null;
          return PageBody(
            bottom: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : () => _saveForLater(brief),
                    child: Text(l10n.briefSave),
                  ),
                ),
                const SizedBox(width: Gap.s),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: blocked ? null : () => _start(brief),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(l10n.briefStart),
                  ),
                ),
              ],
            ),
            children: _content(context, brief),
          );
        },
      ),
    );
  }

  List<Widget> _content(BuildContext context, RideBrief brief) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final fuel = FuelColors.of(context);
    final locale = Localizations.localeOf(context);
    final tagalog = locale.languageCode == 'tl';
    final draft = _draft;
    final text = CueText(
      l10n,
      foods: {
        for (final food in [
          ..._library.values,
          for (final item in draft.packed) item.food,
        ])
          food.id: FoodWords.of(food, tagalog: tagalog),
      },
    );
    final w = brief.warnings;
    final earlier = brief.earlierStartBy;
    final earlierPeak = brief.earlierStartPeakC;
    final hot = brief.peakBand >= HeatBand.danger;

    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(draft.name, style: theme.textTheme.headlineSmall),
          const SizedBox(height: Gap.xs),
          Text(
            '${l10n.unitKm(Fmt.number(draft.distanceKm))} · '
            '${Fmt.duration(l10n, draft.duration)} · '
            '${Fmt.timeOfDay(draft.startTime, locale.toLanguageTag())}',
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
      if (_heatNote case final note?) Notice(note, tone: Tone.warn),
      Notice(
        brief.heatKnown
            ? '${text.band(brief.peakBand)}. '
                  '${l10n.briefHeatUpTo(brief.peakHeatIndexC.round().toString())}'
            : l10n.briefHeatAssumed,
        tone: hot
            ? Tone.danger
            : brief.peakBand >= HeatBand.extremeCaution
            ? Tone.warn
            : Tone.info,
      ),
      if (w.contains(BriefWarning.heatExtremeDanger))
        Notice(l10n.briefWarnExtremeDanger, tone: Tone.danger)
      else if (w.contains(BriefWarning.heatDanger))
        Notice(l10n.briefWarnDanger, tone: Tone.danger),
      if (earlier != null && earlierPeak != null)
        Notice(
          l10n.briefWarnEarlierStart(
            earlier.inHours,
            earlierPeak.round().toString(),
          ),
          tone: Tone.warn,
        ),
      if (w.contains(BriefWarning.bodyMassLoss))
        Notice(l10n.briefWarnBodyMass, tone: Tone.warn),
      SectionCard(
        title: l10n.briefEatTitle,
        icon: Icons.lunch_dining,
        accent: fuel.eat,
        children: [
          if (brief.carb.eats) ...[
            Text(
              l10n.briefEatPerHour(brief.carb.gramsPerHour.toString()),
              style: theme.textTheme.headlineSmall,
            ),
            Text(
              l10n.briefEatRhythm(
                Fmt.number(brief.carb.gramsPerCue),
                brief.carb.interval.inMinutes.toString(),
              ),
            ),
            if (brief.raisedForClimbing) Text(l10n.briefRaisedForClimbing),
            if (w.contains(BriefWarning.highCarbNeedsMix)) ...[
              const SizedBox(height: Gap.s),
              Notice(l10n.briefWarnHighCarb, tone: Tone.warn),
            ],
          ] else
            Text(l10n.briefNoEat),
        ],
      ),
      SectionCard(
        title: l10n.briefDrinkTitle,
        icon: Icons.water_drop,
        accent: fuel.drink,
        children: [
          Text(
            l10n.briefDrinkPerHour(brief.fluid.mlPerHour.toString()),
            style: theme.textTheme.headlineSmall,
          ),
          Text(
            l10n.briefDrinkRhythm(brief.fluid.interval.inMinutes.toString()),
          ),
          if (brief.peakFluidMlPerHour > brief.fluid.mlPerHour)
            Text(l10n.briefDrinkRises(brief.peakFluidMlPerHour.toString())),
          Text(
            _sweatLine(l10n, brief, locale.toLanguageTag()),
            style: theme.textTheme.bodySmall,
          ),
          if (w.contains(BriefWarning.plainWaterLongRide)) ...[
            const SizedBox(height: Gap.s),
            Notice(l10n.briefWarnPlainWater, tone: Tone.warn),
          ],
        ],
      ),
      SectionCard(
        title: l10n.briefPackTitle,
        icon: Icons.backpack_outlined,
        children: [
          _line(
            Icons.water_drop_outlined,
            l10n.briefPackBottles(
              draft.bottles,
              brief.carriedFluidMl.round().toString(),
            ),
          ),
          _line(
            Icons.local_drink_outlined,
            l10n.briefPackFluidTotal(brief.totalFluidMl.round().toString()),
          ),
          for (final stop in brief.refills)
            _line(
              Icons.storefront_outlined,
              l10n.briefRefill(Fmt.clock(stop.at), stop.km.round().toString()),
            ),
          if (w.contains(BriefWarning.noBottles))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.xs),
              child: Notice(l10n.briefWarnNoBottles, tone: Tone.warn),
            ),
          if (brief.carb.eats) ..._food(l10n, brief, text),
          if (brief.electrolyteServings > 0)
            _line(
              Icons.science_outlined,
              l10n.briefPackElectrolytes(brief.electrolyteServings),
            ),
        ],
      ),
      _battery(context),
      SectionCard(
        title: l10n.reviewEnergy,
        icon: Icons.bolt_outlined,
        children: [
          Text(
            l10n.briefEnergy(
              brief.energy.lowKcal.toString(),
              brief.energy.highKcal.toString(),
            ),
            style: theme.textTheme.titleLarge,
          ),
          Text(l10n.briefEnergyNote, style: theme.textTheme.bodySmall),
        ],
      ),
      Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          leading: const Icon(Icons.format_list_bulleted),
          title: Text(l10n.briefScheduleTitle),
          shape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.m),
          children: [
            // One table, so the time column is as wide as its widest time:
            // "1:00:00" does not fit a fixed column, and a word that cannot
            // wrap paints over its neighbour without any overflow error.
            Table(
              columnWidths: const {
                0: IntrinsicColumnWidth(),
                1: FlexColumnWidth(),
              },
              children: [
                for (final item in brief.schedule)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          top: 6,
                          bottom: 6,
                          right: Gap.m,
                        ),
                        child: Text(
                          Fmt.clock(item.at),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(text.sentence(item.cue)),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  /// [BLUEPRINT] "what to pack (\"2 bottles, 3 bananas, 1 electrolyte
  /// sachet\")": food in portions, never grams unless there is no food to
  /// name. The rider's own packing list, or FuelCue's suggestion when they
  /// chose nothing.
  List<Widget> _food(L10n l10n, RideBrief brief, CueText text) {
    final packed = [
      for (final item in _draft.packed)
        if (item.quantity > 0) (item.food, item.quantity),
    ];
    final suggested = [
      for (final food in brief.suggestedFood)
        if (_library[food.id] case final row?) (row, food.quantity),
    ];
    String say(FoodRow food, double portions) =>
        text.amount(portions, text.foods[food.id]!);
    String list(List<PackedFood> foods) => [
      for (final food in foods)
        if (text.foods[food.id] case final words?)
          text.amount(food.quantity, words),
    ].join(', ');
    Widget notice(String message, Tone tone) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Notice(message, tone: tone),
    );

    if (packed.isEmpty && suggested.isEmpty) {
      // Nothing to name: the total is all there is to say.
      return [
        _line(
          Icons.lunch_dining_outlined,
          l10n.briefPackCarbs(brief.totalCarbsG.round().toString()),
        ),
      ];
    }
    final more = list(brief.moreFood);
    return [
      for (final (food, portions) in packed.isEmpty ? suggested : packed)
        _line(
          food.isDrink
              ? Icons.local_drink_outlined
              : Icons.lunch_dining_outlined,
          say(food, portions),
        ),
      if (packed.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.xs),
          child: Text(
            l10n.briefPackSuggested,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        )
      // More food first: the eat cues are paid for in food, so a sports
      // drink that covers the grams on paper still leaves them asking.
      else if (more.isNotEmpty)
        notice(l10n.briefPackMore(more), Tone.warn)
      else if (brief.carbShortfallG <= 0)
        notice(l10n.briefPackEnough, Tone.good)
      else
        notice(
          l10n.briefPackShort(
            brief.packedCarbsG.round().toString(),
            brief.carbShortfallG.round().toString(),
          ),
          Tone.warn,
        ),
    ];
  }

  /// [BLUEPRINT] Accuracy: a measured sweat rate is "a number with the test
  /// conditions beside it"; an unmeasured one is labelled an estimate.
  ///
  /// The tests cited are the ones the number came from
  /// ([SweatEstimate.used]: the newest in the heat band nearest the ride's),
  /// not merely the newest.
  String _sweatLine(L10n l10n, RideBrief brief, String locale) {
    final sweat = brief.fluid.sweat;
    if (!sweat.measured) return l10n.briefSweatEstimate;
    final rate = sweat.litresPerHour.toStringAsFixed(1);
    // Newest first, as the estimate names them.
    final rows = ref.watch(sweatTestsProvider).value ?? const <SweatTestRow>[];
    final cited = <String>[];
    final taken = <String>{};
    for (final test in sweat.used) {
      final row = rows
          .where(
            (r) => !taken.contains(r.id) && Repository.sweatTestOf(r) == test,
          )
          .firstOrNull;
      // Deleted while the brief was open, or not loaded yet.
      if (row == null) return l10n.briefSweatMeasuredUnnamed(rate);
      taken.add(row.id);
      final date = Fmt.day(row.testedAt, locale);
      final heat = row.heatIndexC;
      cited.add(
        heat == null
            ? date
            : l10n.briefSweatTestHeat(date, heat.round().toString()),
      );
    }
    return switch (cited) {
      [final one] => l10n.briefSweatMeasured(rate, one),
      [final first, final second] => l10n.briefSweatMeasuredTwo(
        rate,
        first,
        second,
      ),
      _ => l10n.briefSweatMeasuredUnnamed(rate),
    };
  }

  /// [BLUEPRINT] "battery estimate in the pre-ride brief": a rough range
  /// for the planned time, with GPS on (the costliest case) and the screen
  /// as Settings has it.
  Widget _battery(BuildContext context) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final screenOn =
        ref.watch(settingsProvider).value?[Repository.settingKeepScreenOn] ==
        'on';
    return FutureBuilder<int?>(
      future: _batteryLevel,
      builder: (context, snapshot) {
        final level = snapshot.data;
        final guess = estimateBattery(
          duration: _draft.duration,
          gps: true,
          screenOn: screenOn,
          levelPercent: level,
        );
        return SectionCard(
          title: l10n.briefBatteryTitle,
          icon: Icons.battery_std_outlined,
          children: [
            Text(
              guess.highPercent > 100
                  ? l10n.briefBatteryUseFull
                  : l10n.briefBatteryUse(
                      guess.lowPercent.toString(),
                      guess.highPercent.toString(),
                    ),
              style: theme.textTheme.titleMedium,
            ),
            if (screenOn) ...[
              const SizedBox(height: Gap.xs),
              Text(l10n.briefBatteryScreenOn),
            ],
            if (level != null && guess.mayRunOut) ...[
              const SizedBox(height: Gap.s),
              Notice(l10n.briefBatteryLow(level.toString()), tone: Tone.warn),
            ],
            const SizedBox(height: Gap.xs),
            Text(l10n.briefBatteryNote, style: theme.textTheme.bodySmall),
          ],
        );
      },
    );
  }

  Widget _line(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Gap.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: Gap.s),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
