import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/app/widgets/form_fields.dart';
import 'package:ride_doctor/core/app/environment.dart';
import 'package:ride_doctor/core/database/database_providers.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/data/plan_providers.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/presentation/plan_text.dart';
import 'package:ride_doctor/features/profile/domain/number_rule.dart';
import 'package:ride_doctor/l10n/l10n.dart';

/// Limits for the ride log.
abstract final class RideLimits {
  static const minutes = NumberRule(min: 1, max: 720, whole: true);
}

/// The evening check-in: the ride (if any), sleep, soreness, pain, illness
/// and warning signs. Every question needs an explicit answer and nothing is
/// pre-selected (docs/PLAN.md 1), except what the rider already said today.
class CheckInScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> {
  final _form = GlobalKey<FormState>();
  final _minutes = TextEditingController();
  late final CalendarDay _day;
  bool? _rode;
  int? _effort;
  RideKind? _kind;
  SleepQuality? _sleep;
  Soreness? _soreness;
  PainLevel? _pain;
  bool _painChangesMovement = false;
  Illness? _illness;
  bool? _anyWarning;
  final _warnings = <WarningSign>{};

  /// The day's record as it was when the form opened.
  DailyCheckIn? _stored;

  /// The warning-sign question started answered, from a stop still in force.
  bool _warningPrefilled = false;
  String? _existingRideId;
  bool _showErrors = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _day = CalendarDay.of(ref.read(clockProvider)());
    final checkIn = ref
        .read(checkInsProvider)
        .value
        ?.where((c) => c.day == _day)
        .firstOrNull;
    _stored = checkIn;
    if (checkIn != null) {
      _sleep = checkIn.sleep;
      _soreness = checkIn.soreness;
      _pain = checkIn.pain;
      _painChangesMovement = checkIn.painChangesMovement;
      _illness = checkIn.illness;
      // Warning signs reported earlier today are shown as the answer only
      // while their stop is still in force. Once a professional has cleared
      // them the question is asked afresh: a "yes" now is a new report, and
      // must stop the plan again.
      final plan = ref.read(planProvider);
      final stopped = plan == null || plan.today.kind == DayKind.medicalStop;
      if (checkIn.warningSigns.isNotEmpty && stopped) {
        _anyWarning = true;
        _warningPrefilled = true;
        _warnings.addAll(checkIn.warningSigns);
      }
    }
    final ride = ref
        .read(completedRidesProvider)
        .value
        ?.where((r) => r.day == _day)
        .lastOrNull;
    if (ride != null) {
      _rode = true;
      _existingRideId = ride.id;
      _minutes.text = '${ride.minutes}';
      _effort = ride.effort;
      _kind = ride.kind;
    } else {
      // Pre-fill what was planned; the rider can change it.
      final session = ref.read(planProvider)?.today.session;
      if (session != null) {
        _kind = _kindFor(session.type);
        _minutes.text = '${session.minutes}';
      }
    }
  }

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  static RideKind _kindFor(SessionType type) => switch (type) {
    SessionType.recoverySpin => RideKind.recovery,
    SessionType.easyEndurance || SessionType.openers => RideKind.easy,
    SessionType.longRide => RideKind.long,
    SessionType.skills => RideKind.skills,
    SessionType.tempo => RideKind.tempo,
    SessionType.threshold ||
    SessionType.hillRepeats ||
    SessionType.raceAccelerations ||
    SessionType.sharpener => RideKind.hard,
    SessionType.race => RideKind.race,
    SessionType.rest => RideKind.easy,
  };

  bool get _complete =>
      _rode != null &&
      (_rode == false || (_effort != null && _kind != null)) &&
      _sleep != null &&
      _soreness != null &&
      _pain != null &&
      _illness != null &&
      _anyWarning != null &&
      (_anyWarning == false || _warnings.isNotEmpty);

  Future<void> _save() async {
    setState(() => _showErrors = true);
    final formValid =
        _rode != true || (_form.currentState?.validate() ?? false);
    if (!formValid || !_complete || _saving) return;
    setState(() => _saving = true);
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final repository = await ref.read(planRepositoryProvider.future);
    final stored = _stored;
    final reported = _anyWarning ?? false ? {..._warnings} : <WarningSign>{};
    await repository.saveCheckIn(
      DailyCheckIn(
        day: _day,
        sleep: _sleep,
        soreness: _soreness,
        pain: _pain,
        painChangesMovement:
            _pain == PainLevel.moderate && _painChangesMovement,
        illness: _illness,
        // Signs already cleared today stay on the record; the answer given
        // now is added to them.
        warningSigns: _warningPrefilled
            ? reported
            : {...?stored?.warningSigns, ...reported},
      ).stamped(
        now: ref.read(clockProvider)(),
        stored: stored,
        affirmed: reported.isNotEmpty && !_warningPrefilled,
      ),
    );
    if (_rode ?? false) {
      await repository.saveRide(
        CompletedRide(
          id: _existingRideId ?? ref.read(idGeneratorProvider)(),
          day: _day,
          minutes: int.parse(_minutes.text.trim()),
          effort: _effort!,
          kind: _kind!,
        ),
      );
    } else if (_existingRideId != null) {
      await repository.deleteRide(_existingRideId!);
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.checkInSaved)));
    if (router.canPop()) router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final persists = ref.watch(appStorageProvider).persists;
    String? missing(Object? value) =>
        _showErrors && value == null ? l10n.checkInAnswerAll : null;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.checkInTitle)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ScrollingColumn(
            children: [
              Text(
                persists ? l10n.checkInPrivate : l10n.checkInPreviewPrivate,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              ChoiceField<bool>(
                label: l10n.checkInRodeQuestion,
                options: const [true, false],
                optionLabel: (v) => v ? l10n.checkInYes : l10n.checkInNo,
                value: _rode,
                onChanged: (v) => setState(() => _rode = v),
                errorText: missing(_rode),
              ),
              // Visibility, not `if`: inserting fields above others would
              // rebuild them and wipe their messages (ADR-0022).
              Visibility(
                visible: _rode ?? false,
                maintainState: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppNumberField(
                      controller: _minutes,
                      label: l10n.checkInMinutes,
                      rule: RideLimits.minutes,
                      unit: l10n.unitMinutes,
                    ),
                    _EffortPicker(
                      value: _effort,
                      onChanged: (v) => setState(() => _effort = v),
                      errorText: _rode ?? false ? missing(_effort) : null,
                    ),
                    ChoiceField<RideKind>(
                      label: l10n.checkInKind,
                      options: RideKind.values,
                      optionLabel: l10n.rideKindName,
                      value: _kind,
                      onChanged: (v) => setState(() => _kind = v),
                      errorText: _rode ?? false ? missing(_kind) : null,
                    ),
                  ],
                ),
              ),
              ChoiceField<SleepQuality>(
                label: l10n.checkInSleepQuestion,
                options: SleepQuality.values,
                optionLabel: (v) => switch (v) {
                  SleepQuality.good => l10n.sleepGood,
                  SleepQuality.okay => l10n.sleepOkay,
                  SleepQuality.poor => l10n.sleepPoor,
                },
                value: _sleep,
                onChanged: (v) => setState(() => _sleep = v),
                errorText: missing(_sleep),
              ),
              ChoiceField<Soreness>(
                label: l10n.checkInSorenessQuestion,
                why: l10n.checkInSorenessHelp,
                options: Soreness.values,
                optionLabel: (v) => switch (v) {
                  Soreness.none => l10n.sorenessNone,
                  Soreness.aLittle => l10n.sorenessALittle,
                  Soreness.aLot => l10n.sorenessALot,
                },
                value: _soreness,
                onChanged: (v) => setState(() => _soreness = v),
                errorText: missing(_soreness),
              ),
              ChoiceField<PainLevel>(
                label: l10n.checkInPainQuestion,
                options: PainLevel.values,
                optionLabel: (v) => switch (v) {
                  PainLevel.none => l10n.painNone,
                  PainLevel.mild => l10n.painMild,
                  PainLevel.moderate => l10n.painModerate,
                  PainLevel.severe => l10n.painSevere,
                },
                value: _pain,
                onChanged: (v) => setState(() => _pain = v),
                errorText: missing(_pain),
              ),
              Visibility(
                visible: _pain == PainLevel.moderate,
                maintainState: true,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.checkInPainMovement),
                  value: _painChangesMovement,
                  onChanged: (v) => setState(() => _painChangesMovement = v),
                ),
              ),
              ChoiceField<Illness>(
                label: l10n.checkInIllQuestion,
                options: Illness.values,
                optionLabel: (v) => switch (v) {
                  Illness.none => l10n.illNone,
                  Illness.mildAboveNeck => l10n.illMild,
                  Illness.wholeBody => l10n.illWholeBody,
                },
                value: _illness,
                onChanged: (v) => setState(() => _illness = v),
                errorText: missing(_illness),
              ),
              ChoiceField<bool>(
                label: l10n.checkInWarningQuestion,
                options: const [false, true],
                optionLabel: (v) =>
                    v ? l10n.checkInWarningYes : l10n.checkInWarningNone,
                value: _anyWarning,
                onChanged: (v) => setState(() => _anyWarning = v),
                errorText: missing(_anyWarning),
              ),
              Visibility(
                visible: _anyWarning ?? false,
                maintainState: true,
                child: WarningSignPicker(
                  selected: _warnings,
                  onChanged: (sign, on) => setState(
                    () => on ? _warnings.add(sign) : _warnings.remove(sign),
                  ),
                ),
              ),
              InlineError(
                _showErrors && (_anyWarning ?? false) && _warnings.isEmpty
                    ? l10n.checkInAnswerAll
                    : null,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(l10n.checkInSave),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The 0-10 effort scale, with the words at their positions.
class _EffortPicker extends StatelessWidget {
  const new({
    required this.value,
    required this.onChanged,
    required this.errorText,
  });

  final int? value;
  final ValueChanged<int> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ChoiceField<int>(
      label: l10n.checkInEffortQuestion,
      why: l10n.checkInEffortHelp,
      options: const [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
      optionLabel: (v) => switch (v) {
        0 || 1 || 2 || 3 || 4 || 5 || 7 || 10 => '$v ${l10n.effortAnchor(v)}',
        _ => '$v',
      },
      value: value,
      onChanged: onChanged,
      errorText: errorText,
    );
  }
}

/// The warning signs, as switches. Shared with the "Something feels
/// wrong?" sheet on Today.
class WarningSignPicker extends StatelessWidget {
  const new({required this.selected, required this.onChanged, super.key});

  final Set<WarningSign> selected;
  final void Function(WarningSign sign, bool on) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: [
        for (final sign in WarningSign.values)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.warningSignName(sign)),
            value: selected.contains(sign),
            onChanged: (on) => onChanged(sign, on ?? false),
          ),
      ],
    );
  }
}

extension CheckInText on AppLocalizations {
  String rideKindName(RideKind kind) => switch (kind) {
    RideKind.recovery => rideKindRecovery,
    RideKind.easy => rideKindEasy,
    RideKind.long => rideKindLong,
    RideKind.skills => rideKindSkills,
    RideKind.tempo => rideKindTempo,
    RideKind.hard => rideKindHard,
    RideKind.race => rideKindRace,
    RideKind.group => rideKindGroup,
    RideKind.other => rideKindOther,
  };

  String warningSignName(WarningSign sign) => switch (sign) {
    WarningSign.chestPain => warningChestPain,
    WarningSign.fainting => warningFainting,
    WarningSign.unusualBreathlessness => warningBreathless,
    WarningSign.palpitations => warningPalpitations,
    WarningSign.confusionInHeat => warningConfusion,
    WarningSign.severeJointPain => warningJointPain,
    WarningSign.swelling => warningSwelling,
    WarningSign.dizziness => warningDizziness,
  };
}
