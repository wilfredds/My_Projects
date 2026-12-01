import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/app/widgets/form_fields.dart';
import 'package:ride_doctor/core/app/environment.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/data/plan_providers.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/l10n/l10n.dart';

const _anySlot = 'any';

/// The Plan setup sheet: riding days, the long-ride day, the usual time, an
/// indoor trainer, and heat (docs/PLAN.md 1). Every answer has a default, so
/// skipping it is fine.
class PlanSetupScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<PlanSetupScreen> createState() => _PlanSetupScreenState();
}

class _PlanSetupScreenState extends ConsumerState<PlanSetupScreen> {
  late Set<int> _days;
  int? _longDay;
  TimeSlot? _slot;
  late bool _trainer;
  late bool _cooled;
  bool? _heat;

  /// The rider answered the heat question in this visit.
  bool _heatAnswered = false;
  late PlanSettings _start;
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    final today = CalendarDay.of(ref.read(clockProvider)());
    _start =
        ref.read(effectivePlanSettingsProvider) ??
        PlanSettings.defaults(ridesPerWeek: 3, today: today);
    _days = {..._start.ridingDays};
    _longDay = _start.effectiveLongRideDay;
    _slot = _start.usualSlot;
    _trainer = _start.hasTrainer;
    _cooled = _start.trainerRoomCooled;
    // A "yes" counts for 30 days (docs/PLAN.md 7.3). After that the
    // question is shown unanswered, not as a "yes" the rider could renew
    // for another 30 days just by saving the screen for something else.
    final expiredYes =
        (_start.heatAcclimatised ?? false) && !_start.acclimatisedOn(today);
    _heat = expiredYes ? null : _start.heatAcclimatised;
  }

  Future<void> _save() async {
    setState(() => _showErrors = true);
    if (_days.isEmpty) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final today = CalendarDay.of(ref.read(clockProvider)());
    final repository = await ref.read(planRepositoryProvider.future);
    await repository.saveSettings(
      PlanSettings(
        ridingDays: _days,
        startedOn: _start.startedOn,
        longRideDay: _longDay != null && _days.contains(_longDay)
            ? _longDay
            : null,
        usualSlot: _slot,
        hasTrainer: _trainer,
        trainerRoomCooled: _trainer && _cooled,
        heatAcclimatised: _heat,
        // Dated today only when it was answered today.
        heatAnsweredOn: _heat == null
            ? null
            : _heatAnswered
            ? today
            : _start.heatAnsweredOn ?? today,
      ),
    );
    messenger.showSnackBar(SnackBar(content: Text(l10n.planSetupSaved)));
    if (router.canPop()) router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final material = MaterialLocalizations.of(context);
    // Monday 2 January 2023 + n days gives each weekday's name.
    String weekdayName(int weekday) => material
        .formatFullDate(DateTime(2023, 1, 1 + weekday))
        .split(',')
        .first;
    final sorted = _days.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.planSetupTitle)),
      body: SafeArea(
        child: ScrollingColumn(
          children: [
            Text(
              l10n.planSetupDays,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                for (var d = DateTime.monday; d <= DateTime.sunday; d++)
                  FilterChip(
                    label: Text(weekdayName(d)),
                    selected: _days.contains(d),
                    onSelected: (on) =>
                        setState(() => on ? _days.add(d) : _days.remove(d)),
                  ),
              ],
            ),
            InlineError(
              _showErrors && _days.isEmpty ? l10n.planSetupDaysError : null,
            ),
            Visibility(
              visible: _days.length >= 3,
              maintainState: true,
              child: ChoiceField<int>(
                label: l10n.planSetupLongDay,
                options: sorted,
                optionLabel: weekdayName,
                value: _longDay != null && _days.contains(_longDay)
                    ? _longDay
                    : null,
                onChanged: (v) => setState(() => _longDay = v),
              ),
            ),
            // "It varies" is the absence of a slot; ChoiceField needs a
            // non-null value, so it stands in as a marker.
            ChoiceField<Object>(
              label: l10n.planSetupSlot,
              options: const [_anySlot, ...TimeSlot.values],
              optionLabel: (slot) => switch (slot) {
                TimeSlot.earlyMorning => l10n.slotEarlyMorning,
                TimeSlot.morning => l10n.slotMorning,
                TimeSlot.midday => l10n.slotMidday,
                TimeSlot.afternoon => l10n.slotAfternoon,
                TimeSlot.evening => l10n.slotEvening,
                _ => l10n.slotAny,
              },
              value: _slot ?? _anySlot,
              onChanged: (v) =>
                  setState(() => _slot = v is TimeSlot ? v : null),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.planSetupTrainer),
              value: _trainer,
              onChanged: (v) => setState(() => _trainer = v),
            ),
            Visibility(
              visible: _trainer,
              maintainState: true,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.planSetupCooled),
                subtitle: Text(l10n.planSetupCooledHelp),
                value: _cooled,
                onChanged: (v) => setState(() => _cooled = v),
              ),
            ),
            ChoiceField<bool>(
              label: l10n.planSetupHeat,
              why: l10n.planSetupHeatHelp,
              options: const [true, false],
              optionLabel: (v) => v ? l10n.checkInYes : l10n.checkInNo,
              value: _heat,
              onChanged: (v) => setState(() {
                _heat = v;
                _heatAnswered = true;
              }),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: Text(l10n.commonSave)),
          ],
        ),
      ),
    );
  }
}
