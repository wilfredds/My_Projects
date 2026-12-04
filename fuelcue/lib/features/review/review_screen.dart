import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/db/database.dart';
import '../../data/repository.dart';
import '../../l10n/app_localizations.dart';
import '../../ride/cue_text.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

/// Step 5 of the loop: plan against actual, one score, one lesson.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, required this.rideId, this.fresh = false});

  final String rideId;

  /// True right after the ride ended: the two questions are asked and a
  /// backup is attempted.
  final bool fresh;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  bool? _ranOut;
  bool? _stomach;
  bool _answersLoaded = false;

  @override
  void initState() {
    super.initState();
    if (widget.fresh) {
      // Best effort. If there is no signal the ride is already safe on the
      // phone, and goes up the next time FuelCue is opened or comes back to
      // the foreground with a connection (lib/app/auto_sync.dart).
      Future.microtask(() async {
        try {
          await ref.read(syncServiceProvider)?.sync();
        } on Object {
          // Reported in Settings when the rider backs up by hand.
        }
      });
    }
  }

  Future<void> _answer({bool? ranOut, bool? stomach}) async {
    setState(() {
      _ranOut = ranOut ?? _ranOut;
      _stomach = stomach ?? _stomach;
    });
    await ref
        .read(repositoryProvider)
        .answerReview(
          widget.rideId,
          ranOutOfEnergy: ranOut,
          stomachTrouble: stomach,
        );
    // The stored ride has changed: anything that shows it reads it again.
    if (mounted) ref.invalidate(rideDetailProvider(widget.rideId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final detail = ref.watch(rideDetailProvider(widget.rideId));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reviewTitle)),
      body: detail.when(
        loading: () => const Loading(),
        error: (_, _) => Center(child: Text(l10n.historyEmpty)),
        data: (data) {
          if (data == null) return Center(child: Text(l10n.historyEmpty));
          if (!_answersLoaded) {
            _answersLoaded = true;
            _ranOut = data.ride.ranOutOfEnergy;
            _stomach = data.ride.stomachTrouble;
          }
          return PageBody(
            bottom: FilledButton(
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              child: Text(l10n.reviewFinish),
            ),
            children: _content(context, data),
          );
        },
      ),
    );
  }

  List<Widget> _content(BuildContext context, RideDetail data) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final fuel = FuelColors.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final ride = data.ride;
    final text = CueText(l10n);
    final lesson = Lesson.fromWire(ride.lesson);
    final score = ride.fuelingScore ?? 0;

    // A cue answered "Later" comes back as a new row, so the deferred row
    // is not a cue of its own.
    final asked = data.cues
        .where((c) => _isIntake(c.kind) && c.status != 'later')
        .toList();
    final done = asked.where((c) => c.status == 'done').length;
    final low = ride.energyKcalLow;
    final high = ride.energyKcalHigh;

    // History as it stood when this ride ended: this ride and the ones
    // before it, newest first. Reviewed later, a ride is still judged on
    // its own past, not on rides that came after it.
    final rides = ref.watch(ridesProvider).value ?? const <RideRow>[];
    final past = Repository.pastRides([
      ride,
      for (final other in rides)
        if (other.id != ride.id && other.startedAt.isBefore(ride.startedAt))
          other,
    ]);
    final streak = ride.fullyFueled ? Review.streak(past) : 0;

    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ride.name.isEmpty ? l10n.planNameDefault : ride.name,
            style: theme.textTheme.headlineSmall,
          ),
          Text(
            '${Fmt.day(ride.startedAt, locale)} · '
            '${l10n.unitKm(Fmt.number(ride.distanceKm))} · '
            '${Fmt.duration(l10n, Duration(seconds: ride.movingSeconds))}',
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
      Card(
        color: ride.fullyFueled ? fuel.ok : null,
        child: Padding(
          padding: const EdgeInsets.all(Gap.m),
          child: Row(
            children: [
              Semantics(
                label: '${l10n.reviewScore} $score',
                child: ExcludeSemantics(
                  child: SizedBox(
                    width: 96,
                    height: 96,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: score / 100,
                            strokeWidth: 9,
                            color: ride.fullyFueled ? fuel.onOk : fuel.ok,
                            backgroundColor: ride.fullyFueled
                                ? fuel.onOk.withValues(alpha: 0.25)
                                : fuel.track,
                          ),
                        ),
                        Text(
                          '$score',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: ride.fullyFueled ? fuel.onOk : null,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Gap.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.reviewScore,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: ride.fullyFueled ? fuel.onOk : null,
                      ),
                    ),
                    if (ride.fullyFueled)
                      Row(
                        children: [
                          Icon(Icons.verified, color: fuel.onOk),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l10n.reviewFullyFueled,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: fuel.onOk,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      // [BLUEPRINT] "a streak counter rewards a fully fueled ride".
      if (streak > 0) Notice(l10n.homeStreak(streak), tone: Tone.good),
      // [BLUEPRINT] "Under-fueling shows up in the review. Three rides in a
      // row below half the carbohydrate target raises a gentle flag."
      if (Review.underFueling(past))
        Notice(l10n.homeUnderFueling, tone: Tone.warn),
      if (lesson != null)
        SectionCard(
          title: l10n.reviewLessonTitle,
          icon: Icons.lightbulb_outline,
          children: [
            Text(text.lesson(lesson), style: theme.textTheme.bodyLarge),
          ],
        ),
      // Shown once, straight after the ride, when it is useful.
      if (widget.fresh)
        SectionCard(
          title: l10n.reviewRecoveryTitle,
          icon: Icons.restaurant_outlined,
          children: [Text(l10n.reviewRecoveryBody)],
        ),
      SectionCard(
        children: [
          _Row(
            icon: Icons.lunch_dining,
            color: fuel.eat,
            label: l10n.reviewCarbs,
            value: l10n.reviewOf(
              l10n.unitGrams(ride.carbsG.round().toString()),
              l10n.unitGrams(ride.carbTargetG.toString()),
            ),
            fraction: ride.carbTargetG <= 0
                ? null
                : ride.carbsG / ride.carbTargetG,
            // [BLUEPRINT] "after the ride: the tank refills with a wave".
            wave: true,
          ),
          const SizedBox(height: Gap.m),
          _Row(
            icon: Icons.water_drop,
            color: fuel.drink,
            label: l10n.reviewFluid,
            value: l10n.reviewOf(
              l10n.unitMl(ride.fluidMl.round().toString()),
              l10n.unitMl(ride.fluidTargetMl.toString()),
            ),
            fraction: ride.fluidTargetMl <= 0
                ? null
                : ride.fluidMl / ride.fluidTargetMl,
          ),
          const SizedBox(height: Gap.m),
          _Row(
            icon: Icons.task_alt,
            color: fuel.ok,
            label: l10n.reviewCues,
            value: l10n.reviewOf(done.toString(), asked.length.toString()),
            fraction: asked.isEmpty ? null : done / asked.length,
          ),
          if (low != null && high != null) ...[
            const Divider(height: Gap.l),
            Row(
              children: [
                const Icon(Icons.bolt_outlined),
                const SizedBox(width: Gap.s),
                Expanded(
                  child: _LabelAndValue(
                    label: Text(l10n.reviewEnergy),
                    value: Text(
                      l10n.briefEnergy(low.toString(), high.toString()),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      SectionCard(
        children: [
          _Question(
            text: l10n.reviewAskEnergy,
            value: _ranOut,
            onChanged: (v) => _answer(ranOut: v),
          ),
          const Divider(height: Gap.l),
          _Question(
            text: l10n.reviewAskStomach,
            value: _stomach,
            onChanged: (v) => _answer(stomach: v),
          ),
        ],
      ),
      if (data.cues.isNotEmpty)
        Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            leading: const Icon(Icons.format_list_bulleted),
            title: Text(l10n.reviewTimeline),
            shape: const Border(),
            childrenPadding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.m),
            children: [for (final cue in data.cues) _CueLine(cue: cue)],
          ),
        ),
    ];
  }

  static bool _isIntake(String kind) =>
      CueKind.values.any((k) => k.wire == kind && k.isIntake);
}

/// A label on the left and its value on the right; on a narrow screen or
/// with large text the value drops to the next line instead of running off
/// the edge.
class _LabelAndValue extends StatelessWidget {
  const _LabelAndValue({required this.label, required this.value});

  final Widget label;
  final Widget value;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: Gap.s,
    runSpacing: 2,
    children: [label, value],
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.fraction,
    this.wave = false,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final double? fraction;

  /// Fill the bar with a wave ([TankWave]) unless the phone asks for less
  /// motion.
  final bool wave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: Gap.s),
            Expanded(
              child: _LabelAndValue(
                label: Text(label, style: theme.textTheme.titleSmall),
                value: Text(value, style: theme.textTheme.titleSmall),
              ),
            ),
          ],
        ),
        if (fraction != null) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: wave && !MediaQuery.disableAnimationsOf(context)
                ? TankWave(
                    fraction: fraction!.clamp(0.0, 1.0),
                    color: color,
                    height: 10,
                    fromEmpty: true,
                  )
                : LinearProgressIndicator(
                    value: fraction!.clamp(0.0, 1.0),
                    minHeight: 10,
                    color: color,
                    backgroundColor: FuelColors.of(context).track,
                  ),
          ),
        ],
      ],
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.text,
    required this.value,
    required this.onChanged,
  });

  final String text;
  final bool? value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: Gap.s),
        SegmentedButton<bool>(
          emptySelectionAllowed: true,
          segments: [
            ButtonSegment(value: true, label: Text(l10n.actionYes)),
            ButtonSegment(value: false, label: Text(l10n.actionNo)),
          ],
          selected: {?value},
          onSelectionChanged: (choice) {
            if (choice.isNotEmpty) onChanged(choice.first);
          },
        ),
      ],
    );
  }
}

class _CueLine extends StatelessWidget {
  const _CueLine({required this.cue});

  final CueRow cue;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final fuel = FuelColors.of(context);
    final (String label, IconData icon, Color? color) = switch (cue.status) {
      'done' when cue.assumed => (l10n.statusAssumed, Icons.check, fuel.ok),
      'done' => (l10n.statusDone, Icons.check_circle, fuel.ok),
      'later' => (l10n.statusLater, Icons.schedule, null),
      'skipped' => (l10n.statusSkipped, Icons.remove_circle_outline, fuel.eat),
      'missed' => (l10n.statusMissed, Icons.cancel_outlined, fuel.heat),
      _ => (l10n.statusPending, Icons.radio_button_unchecked, null),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 56,
            child: Text(
              Fmt.clock(Duration(seconds: cue.rideClockS)),
              style: theme.textTheme.titleSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cue.cueText),
                Row(
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 4),
                    Text(label, style: theme.textTheme.bodySmall),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
