import 'package:drift/drift.dart' show Value;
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
import '../home/home_screen.dart';
import 'sweat_test_screen.dart';

/// Step 2 of the loop: the handful of facts the targets are built on.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final fuel = FuelColors.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final profile = ref.watch(profileProvider).value;
    final tests = ref.watch(sweatTestsProvider).value ?? const <SweatTestRow>[];
    final rides = ref.watch(ridesProvider).value ?? const <RideRow>[];
    final repo = ref.read(repositoryProvider);

    if (profile == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.profileTitle)),
        body: const Loading(),
      );
    }
    final unlocked =
        profile.highCarbEnabled ||
        Review.highCarbEligible(Repository.pastRides(rides));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileTitle)),
      body: PageBody(
        children: [
          SectionCard(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.monitor_weight_outlined),
                title: Text(l10n.weightLabel),
                subtitle: Text(l10n.weightHelp),
                trailing: Text(
                  Fmt.number(profile.weightKg),
                  style: theme.textTheme.titleLarge,
                ),
                onTap: () => showWeightDialog(context, ref),
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.favorite_outline),
                title: Text(l10n.profileMaxHr),
                trailing: Text(
                  profile.maxHeartRate?.toString() ?? '—',
                  style: theme.textTheme.titleLarge,
                ),
                onTap: () async {
                  final value = await _askNumber(
                    context,
                    title: l10n.profileMaxHr,
                    initial: profile.maxHeartRate,
                    min: Limits.maxHeartRateMin,
                    max: Limits.maxHeartRateMax,
                  );
                  if (value != null) {
                    await repo.updateProfile(
                      ProfilesCompanion(maxHeartRate: Value(value)),
                    );
                  }
                },
              ),
              const Divider(),
              RadioGroup<String>(
                groupValue: profile.experienceLevel,
                onChanged: (v) {
                  if (v != null) {
                    repo.updateProfile(
                      ProfilesCompanion(experienceLevel: Value(v)),
                    );
                  }
                },
                child: Column(
                  children: [
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'beginner',
                      title: Text(l10n.experienceBeginner),
                    ),
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'intermediate',
                      title: Text(l10n.experienceIntermediate),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SectionCard(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: profile.highCarbEnabled,
                onChanged: unlocked
                    ? (v) => repo.updateProfile(
                        ProfilesCompanion(highCarbEnabled: Value(v)),
                      )
                    : null,
                title: Text(l10n.profileHighCarb),
                subtitle: Text(
                  unlocked ? l10n.profileHighCarbNote : l10n.profileHighCarbLocked,
                ),
                secondary: Icon(unlocked ? Icons.lock_open : Icons.lock_outline),
              ),
            ],
          ),
          SectionCard(
            title: l10n.sweatTitle,
            icon: Icons.opacity,
            accent: fuel.drink,
            children: [
              if (tests.isEmpty)
                Text(l10n.sweatNone)
              else
                for (final test in tests)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.sweatRateLine(test.sweatRateLPerH.toStringAsFixed(2)),
                      style: theme.textTheme.titleMedium,
                    ),
                    subtitle: Text(
                      '${Fmt.day(test.testedAt, locale)} · '
                      '${l10n.unitMinutes(test.durationMin.toString())}'
                      '${test.heatIndexC == null ? '' : ' · ${test.heatIndexC!.round()}°C'}',
                    ),
                    trailing: IconButton(
                      tooltip: l10n.actionDelete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => repo.deleteSweatTest(test.id),
                    ),
                  ),
              const SizedBox(height: Gap.s),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SweatTestScreen(),
                  ),
                ),
                icon: const Icon(Icons.add),
                label: Text(l10n.sweatRun),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<int?> _askNumber(
  BuildContext context, {
  required String title,
  required int? initial,
  required int min,
  required int max,
}) {
  final l10n = L10n.of(context);
  final controller = TextEditingController(text: initial?.toString() ?? '');
  final form = GlobalKey<FormState>();
  return showDialog<int>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Form(
        key: form,
        child: NumberField(
          controller: controller,
          label: title,
          min: min,
          max: max,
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
              Navigator.of(context).pop(int.parse(controller.text));
            }
          },
          child: Text(l10n.actionSave),
        ),
      ],
    ),
  );
}
