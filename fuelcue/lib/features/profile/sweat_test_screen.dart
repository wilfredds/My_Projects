import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/repository.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

/// The guided one-hour sweat test: weigh, ride, weigh again.
///
/// The arithmetic is the engine's. This screen only collects the numbers
/// and refuses to save a result the engine calls implausible, because that
/// result would become the rider's drinking target.
class SweatTestScreen extends ConsumerStatefulWidget {
  const SweatTestScreen({super.key});

  @override
  ConsumerState<SweatTestScreen> createState() => _SweatTestScreenState();
}

class _SweatTestScreenState extends ConsumerState<SweatTestScreen> {
  final _form = GlobalKey<FormState>();
  final _before = TextEditingController();
  final _after = TextEditingController();
  final _drunk = TextEditingController();
  final _urine = TextEditingController();
  final _duration = TextEditingController(text: '60');
  final _heat = TextEditingController();

  List<TextEditingController> get _all => [
    _before,
    _after,
    _drunk,
    _urine,
    _duration,
    _heat,
  ];

  @override
  void initState() {
    super.initState();
    for (final c in _all) {
      c.addListener(_changed);
    }
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  /// The test as typed so far, or null while a required number is missing.
  SweatTest? get _test {
    final before = Fmt.parse(_before.text);
    final after = Fmt.parse(_after.text);
    final drunk = Fmt.parse(_drunk.text);
    final minutes = int.tryParse(_duration.text);
    if (before == null || after == null || drunk == null || minutes == null) {
      return null;
    }
    return SweatTest(
      weightBeforeKg: before,
      weightAfterKg: after,
      fluidDrunkMl: drunk,
      urineMl: Fmt.parse(_urine.text) ?? 0,
      duration: Duration(minutes: minutes),
      heatIndexC: Fmt.parse(_heat.text),
    );
  }

  Future<void> _save() async {
    final test = _test;
    if (!_form.currentState!.validate() || test == null || !test.isUsable) {
      return;
    }
    final navigator = Navigator.of(context);
    await ref.read(repositoryProvider).addSweatTest(test);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final test = _test;
    final tooShort =
        test != null && test.duration < FuelConstants.sweatTestMinDuration;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.sweatRun)),
      body: Form(
        key: _form,
        child: PageBody(
          bottom: FilledButton(
            onPressed: test != null && test.isUsable ? _save : null,
            child: Text(l10n.actionSave),
          ),
          children: [
            SectionCard(
              children: [
                for (final (i, step) in [
                  l10n.sweatStep1,
                  l10n.sweatStep2,
                  l10n.sweatStep3,
                ].indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 13,
                          child: Text(
                            '${i + 1}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: Gap.s),
                        Expanded(child: Text(step)),
                      ],
                    ),
                  ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: NumberField(
                    controller: _before,
                    label: l10n.sweatBefore,
                    min: Limits.weightKgMin,
                    max: Limits.weightKgMax,
                    decimal: true,
                    decimals: Limits.weightDecimals,
                  ),
                ),
                const SizedBox(width: Gap.s),
                Expanded(
                  child: NumberField(
                    controller: _after,
                    label: l10n.sweatAfter,
                    min: Limits.weightKgMin,
                    max: Limits.weightKgMax,
                    decimal: true,
                    decimals: Limits.weightDecimals,
                  ),
                ),
              ],
            ),
            NumberField(
              controller: _drunk,
              label: l10n.sweatDrunk,
              min: 0,
              max: Limits.sweatFluidMlMax,
            ),
            NumberField(
              controller: _urine,
              label: l10n.sweatUrine,
              min: 0,
              max: Limits.sweatUrineMlMax,
              optional: true,
            ),
            NumberField(
              controller: _duration,
              label: l10n.sweatDuration,
              min: 1,
              max: Limits.sweatDurationMinMax,
            ),
            NumberField(
              controller: _heat,
              label: l10n.sweatHeat,
              min: Limits.heatIndexMin,
              max: Limits.heatIndexMax,
              decimal: true,
              decimals: Limits.heatDecimals,
              optional: true,
              textInputAction: TextInputAction.done,
            ),
            if (test != null)
              if (tooShort)
                Notice(l10n.sweatTooShort, tone: Tone.warn)
              else if (!test.isUsable)
                Notice(
                  l10n.sweatImplausible(test.rateLPerH.toStringAsFixed(1)),
                  tone: Tone.danger,
                )
              else
                Notice(
                  '${l10n.sweatResult(test.rateLPerH.toStringAsFixed(2))}\n'
                  '${l10n.sweatLoss((test.bodyMassLossFraction * 100).toStringAsFixed(1))}',
                  tone: Tone.good,
                ),
          ],
        ),
      ),
    );
  }
}
