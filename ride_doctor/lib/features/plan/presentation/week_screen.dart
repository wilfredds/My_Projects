import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/app/widgets/heat_badge.dart';
import 'package:ride_doctor/features/plan/data/plan_providers.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/presentation/plan_text.dart';
import 'package:ride_doctor/features/plan/presentation/plan_widgets.dart';
import 'package:ride_doctor/l10n/l10n.dart';

/// Today and the next 6 days at a glance; tap a day for its details.
class WeekScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final plan = ref.watch(planProvider);
    final material = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.planWeekTitle)),
      body: SafeArea(
        child: plan == null
            ? Center(child: Text(l10n.planLoading))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  for (final (index, day) in plan.days.indexed)
                    Card(
                      child: ListTile(
                        minVerticalPadding: 12,
                        onTap: () => showPlanDaySheet(context, day),
                        title: Text(
                          index == 0
                              ? l10n.planTodayLabel
                              : index == 1
                              ? l10n.planTomorrowLabel
                              : material.formatFullDate(day.day.at(12)),
                          style: theme.textTheme.titleMedium,
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_summary(context, day)),
                            if (day.window case final window?)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: HeatBadge(window.heatRisk),
                                ),
                              ),
                            if (day.reasons.isNotEmpty)
                              Text(
                                l10n.reasonText(day.reasons.first),
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  String _summary(BuildContext context, PlanDay day) {
    final l10n = context.l10n;
    return switch (day.kind) {
      DayKind.medicalStop => l10n.medicalStopTitle,
      DayKind.painStop => l10n.painStopTitle,
      DayKind.ill => l10n.illTitle,
      DayKind.rest => '${l10n.sessionRest} · ${l10n.routineName(day.routine)}',
      DayKind.race || DayKind.training => () {
        final session = day.session!;
        return '${l10n.sessionName(session.type)} · '
            '${l10n.sessionMinutes(session.minutes)}';
      }(),
    };
  }
}
