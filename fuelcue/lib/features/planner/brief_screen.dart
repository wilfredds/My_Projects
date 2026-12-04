import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../ride/battery_estimate.dart';
import '../../app/theme.dart';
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

class _BriefScreenState extends ConsumerState<BriefScreen> {
  late final Future<RideBrief> _brief = _plan();
  late final Future<int?> _batteryLevel = ref
      .read(phoneReadinessProvider)
      .batteryLevel();
  String? _savedId;
  bool _busy = false;

  Future<RideBrief> _plan() async {
    final input = await ref.read(repositoryProvider).planInput(widget.draft);
    return RidePlanner.plan(input);
  }

  Future<String> _save(RideBrief brief) async {
    final draft = widget.draft;
    final id = await ref.read(repositoryProvider).savePlan(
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

  Future<void> _start(RideBrief brief) async {
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    if (!await _ready()) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    final planId = await _save(brief);
    final session = await ref
        .read(rideSessionProvider.notifier)
        .start(setup: brief.setup, name: widget.draft.name, planId: planId);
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
    final readiness = await readinessOf(ref.read(phoneReadinessProvider));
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
    final draft = widget.draft;
    final text = CueText(
      l10n,
      foodNames: {
        for (final item in draft.packed)
          item.food.id: CueText.shortName(
            tagalog ? item.food.nameTl ?? item.food.name : item.food.name,
          ),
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
          Text(l10n.briefDrinkRhythm(brief.fluid.interval.inMinutes.toString())),
          if (brief.peakFluidMlPerHour > brief.fluid.mlPerHour)
            Text(l10n.briefDrinkRises(brief.peakFluidMlPerHour.toString())),
          Text(
            brief.fluid.sweat.measured
                ? l10n.briefSweatMeasured
                : l10n.briefSweatEstimate,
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
          if (brief.carb.eats) ...[
            _line(
              Icons.lunch_dining_outlined,
              l10n.briefPackCarbs(brief.totalCarbsG.round().toString()),
            ),
            if (draft.packed.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                child: brief.carbShortfallG > 0
                    ? Notice(
                        l10n.briefPackShort(
                          brief.packedCarbsG.round().toString(),
                          brief.carbShortfallG.round().toString(),
                        ),
                        tone: Tone.warn,
                      )
                    : Notice(
                        l10n.briefPackEnough(
                          brief.packedCarbsG.round().toString(),
                        ),
                        tone: Tone.good,
                      ),
              ),
          ],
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
            for (final item in brief.schedule)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 56,
                      child: Text(
                        Fmt.clock(item.at),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Expanded(child: Text(text.sentence(item.cue))),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];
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
          duration: widget.draft.duration,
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
