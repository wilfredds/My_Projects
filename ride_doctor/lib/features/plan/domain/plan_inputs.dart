import 'package:meta/meta.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/core/time/clock_time.dart';
import 'package:ride_doctor/features/profile/domain/bike.dart';
import 'package:ride_doctor/features/profile/domain/rider_profile.dart';
import 'package:ride_doctor/features/race_prep/domain/race_debrief.dart';
import 'package:ride_doctor/features/race_prep/domain/race_event.dart';
import 'package:ride_doctor/features/weather/domain/forecast.dart';

/// Parts of the day a rider usually rides in (docs/PLAN.md section 1).
enum TimeSlot {
  earlyMorning(5, 8),
  morning(8, 11),
  midday(11, 14),
  afternoon(14, 17),
  evening(17, 20);

  new(this.startHour, this.endHour);

  final int startHour;
  final int endHour;

  ClockTime get start => ClockTime(startHour);
}

/// The rider's answers in the Plan setup sheet. Every field has a default,
/// so a rider who skips the sheet still gets a plan.
@immutable
final class PlanSettings {
  const new({
    required this.ridingDays,
    required this.startedOn,
    this.longRideDay,
    this.usualSlot,
    this.hasTrainer = false,
    this.trainerRoomCooled = false,
    this.heatAcclimatised,
    this.heatAnsweredOn,
  });

  /// The defaults for a rider who has not answered (docs/PLAN.md 1).
  factory defaults({required int ridesPerWeek, required CalendarDay today}) =>
      PlanSettings(
        ridingDays: defaultRidingDays(ridesPerWeek),
        startedOn: today,
      );

  /// ISO weekdays, 1 = Monday ... 7 = Sunday.
  final Set<int> ridingDays;

  /// The week the plan counts from: settle-in weeks, recovery weeks.
  final CalendarDay startedOn;

  /// A weekday, or null for the default (see [effectiveLongRideDay]).
  final int? longRideDay;
  final TimeSlot? usualSlot;
  final bool hasTrainer;

  /// Air-conditioned or otherwise cool. A trainer in a hot room is no
  /// escape from the heat, so without this indoor rides follow the outdoor
  /// heat category.
  final bool trainerRoomCooled;

  /// "Have you ridden outdoors in hot weather at least 5 times in the last
  /// 2 weeks?" Null when not asked.
  final bool? heatAcclimatised;
  final CalendarDay? heatAnsweredOn;

  /// The long-ride day: the rider's choice if it is a riding day, else
  /// Sunday, else Saturday, else the last riding day; none with fewer than 3
  /// riding days.
  int? get effectiveLongRideDay {
    if (ridingDays.length < 3) return null;
    final chosen = longRideDay;
    if (chosen != null && ridingDays.contains(chosen)) return chosen;
    if (ridingDays.contains(DateTime.sunday)) return DateTime.sunday;
    if (ridingDays.contains(DateTime.saturday)) return DateTime.saturday;
    return (ridingDays.toList()..sort()).last;
  }

  /// Acclimatised only on a "yes" given in the last 30 days: acclimatisation
  /// fades without heat exposure (docs/SCIENCE.md, plan structure).
  bool acclimatisedOn(CalendarDay day) {
    final answeredOn = heatAnsweredOn;
    if (heatAcclimatised != true || answeredOn == null) return false;
    final age = answeredOn.daysUntil(day);
    return age >= 0 && age <= 30;
  }

  PlanSettings copyWith({
    Set<int>? ridingDays,
    CalendarDay? startedOn,
    int? longRideDay,
    TimeSlot? usualSlot,
    bool? hasTrainer,
    bool? trainerRoomCooled,
    bool? heatAcclimatised,
    CalendarDay? heatAnsweredOn,
  }) => PlanSettings(
    ridingDays: ridingDays ?? this.ridingDays,
    startedOn: startedOn ?? this.startedOn,
    longRideDay: longRideDay ?? this.longRideDay,
    usualSlot: usualSlot ?? this.usualSlot,
    hasTrainer: hasTrainer ?? this.hasTrainer,
    trainerRoomCooled: trainerRoomCooled ?? this.trainerRoomCooled,
    heatAcclimatised: heatAcclimatised ?? this.heatAcclimatised,
    heatAnsweredOn: heatAnsweredOn ?? this.heatAnsweredOn,
  );
}

/// Riding days from rides per week, for a rider who has not chosen
/// (docs/PLAN.md 1). Spreads the rides and keeps Monday free after a
/// weekend. Our own convention.
Set<int> defaultRidingDays(int ridesPerWeek) => switch (ridesPerWeek) {
  <= 2 => {DateTime.wednesday, DateTime.sunday},
  3 => {DateTime.tuesday, DateTime.thursday, DateTime.sunday},
  4 => {
    DateTime.tuesday,
    DateTime.thursday,
    DateTime.saturday,
    DateTime.sunday,
  },
  5 => {
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.saturday,
    DateTime.sunday,
  },
  6 => {for (var d = DateTime.tuesday; d <= DateTime.sunday; d++) d},
  _ => {for (var d = DateTime.monday; d <= DateTime.sunday; d++) d},
};

/// What kind of ride the rider says it was. Pre-filled from the plan; the
/// rider can change it.
enum RideKind { recovery, easy, long, skills, tempo, hard, race, group, other }

/// The highest whole-ride effort expected for each kind (docs/PLAN.md 7.1).
/// A rating 2 or more above it means the ride was harder than planned.
int expectedMaxEffort(RideKind kind) => switch (kind) {
  RideKind.recovery => 2,
  RideKind.easy => 3,
  RideKind.skills => 4,
  RideKind.long || RideKind.tempo => 5,
  RideKind.hard => 7,
  RideKind.race || RideKind.group || RideKind.other => 10,
};

/// A finished ride.
@immutable
final class CompletedRide {
  const new({
    required this.id,
    required this.day,
    required this.minutes,
    required this.effort,
    required this.kind,
    this.indoor = false,
  });

  final String id;
  final CalendarDay day;
  final int minutes;

  /// The whole ride's effort, 0-10 (docs/SCIENCE.md 7.9).
  final int effort;
  final RideKind kind;
  final bool indoor;

  int get load => effort * minutes;

  /// Counts as a quality session for spacing and the weekly allowance.
  bool get wasQuality =>
      effort >= 6 ||
      kind == RideKind.tempo ||
      kind == RideKind.hard ||
      kind == RideKind.race;

  bool get harderThanPlanned =>
      effort >= expectedMaxEffort(kind) + 2 ||
      (effort >= 9 && kind != RideKind.race);
}

enum SleepQuality { good, okay, poor }

enum Soreness { none, aLittle, aLot }

/// Pain in words the rider can choose quickly; "severe" is a warning sign
/// in its own right (docs/PLAN.md 7.1).
enum PainLevel { none, mild, moderate, severe }

enum Illness {
  none,

  /// Runny nose, sneezing, a mild sore throat only.
  mildAboveNeck,

  /// Fever, chills, body aches, a chest cough, vomiting or diarrhoea.
  wholeBody,
}

/// Signs that always mean "stop and seek medical care" (PROMPT.md section
/// 3), never training or fit advice.
enum WarningSign {
  chestPain,
  fainting,
  unusualBreathlessness,
  palpitations,
  confusionInHeat,
  severeJointPain,
  swelling,
  dizziness,
}

/// One day's check-in. Any field can be unanswered: the morning "slept
/// badly" tap or a warning sign may be all there is.
@immutable
final class DailyCheckIn {
  const new({
    required this.day,
    this.sleep,
    this.soreness,
    this.pain,
    this.painChangesMovement = false,
    this.illness,
    this.warningSigns = const {},
    this.warningAt,
  });

  final CalendarDay day;

  /// The night that ended on the morning of [day].
  final SleepQuality? sleep;
  final Soreness? soreness;
  final PainLevel? pain;

  /// "Does it change how you walk or pedal?"
  final bool painChangesMovement;
  final Illness? illness;
  final Set<WarningSign> warningSigns;

  bool get anyPain => pain != null && pain != PainLevel.none;

  /// When the warning signs or severe pain here were last reported. It
  /// orders them against a clearance given the same day: a professional's
  /// check covers what was reported before it, never what comes after.
  /// Null in records from before this was kept; those count as reported
  /// first.
  final DateTime? warningAt;

  /// A warning sign, or pain the rider calls severe.
  bool get medicalStop => warningSigns.isNotEmpty || pain == PainLevel.severe;

  /// This check-in as it is saved over [stored], the day's earlier record,
  /// at [now].
  ///
  /// **Warning signs and severe pain are add-only within a day.** Whatever
  /// this check-in says, the ones already on record stay: the stop they
  /// cause is lifted only by a medical professional's check, never by
  /// editing the answer (docs/PLAN.md 7.1).
  ///
  /// [warningAt] moves to [now] when this reports something [stored] did
  /// not - a new warning sign, or pain newly called severe - or when
  /// [affirmed]: the rider has just reported a sign through "Something
  /// feels wrong?", or answered a question asked afresh after a clearance.
  /// Otherwise the earlier time is kept, so saving the day again (the
  /// "slept badly" tap, a corrected ride) does not re-open a stop that has
  /// since been cleared.
  DailyCheckIn savedOver(
    DailyCheckIn? stored, {
    required DateTime now,
    bool affirmed = false,
  }) {
    final wasSevere = stored?.pain == PainLevel.severe;
    final merged = DailyCheckIn(
      day: day,
      sleep: sleep,
      soreness: soreness,
      pain: wasSevere ? PainLevel.severe : pain,
      painChangesMovement:
          painChangesMovement ||
          (wasSevere && (stored?.painChangesMovement ?? false)),
      illness: illness,
      warningSigns: {...?stored?.warningSigns, ...warningSigns},
    );
    if (!merged.medicalStop) return merged;
    final newSign = warningSigns
        .difference(stored?.warningSigns ?? const {})
        .isNotEmpty;
    final newlySevere = pain == PainLevel.severe && !wasSevere;
    return merged.copyWith(
      warningAt: affirmed || newSign || newlySevere ? now : stored?.warningAt,
    );
  }

  /// A copy with some answers replaced. Others, [warningAt] included, are
  /// kept.
  DailyCheckIn copyWith({
    SleepQuality? sleep,
    Set<WarningSign>? warningSigns,
    DateTime? warningAt,
  }) => DailyCheckIn(
    day: day,
    sleep: sleep ?? this.sleep,
    soreness: soreness,
    pain: pain,
    painChangesMovement: painChangesMovement,
    illness: illness,
    warningSigns: warningSigns ?? this.warningSigns,
    warningAt: warningAt ?? this.warningAt,
  );
}

/// Something the rider chose for one day (docs/PLAN.md 7.6).
enum DayChoiceKind { makeEasier, skip, rideIndoors, rideAtUsualTime, move }

@immutable
final class DayChoice {
  const new({required this.day, required this.kind, this.moveTo})
    : assert(
        (kind == DayChoiceKind.move) == (moveTo != null),
        'only a move has a target day',
      );

  final CalendarDay day;
  final DayChoiceKind kind;
  final CalendarDay? moveTo;
}

enum ClearanceKind {
  /// "I have talked to a doctor and I'm cleared for hard training."
  hardTraining,

  /// "A medical professional has checked me."
  warningSign,
}

@immutable
final class Clearance {
  const new({required this.kind, required this.day, this.at});

  final ClearanceKind kind;
  final CalendarDay day;

  /// The moment it was given, to order it against a warning sign reported
  /// the same day ([DailyCheckIn.warningAt]). Null counts as given last.
  final DateTime? at;
}

/// Everything the plan is a function of.
@immutable
final class PlanInputs {
  const new({
    required this.now,
    required this.profile,
    required this.settings,
    this.pedals,
    this.sensors = const {},
    this.readinessYes = false,
    this.races = const [],
    this.debriefs = const {},
    this.rides = const [],
    this.checkIns = const [],
    this.choices = const [],
    this.clearances = const [],
    this.forecast,
    this.forecastFreshness,
  });

  final DateTime now;
  final RiderProfile profile;
  final PlanSettings settings;

  /// Null when no bike is set up: treated as flat pedals.
  final PedalType? pedals;
  final Set<SensorKind> sensors;
  final bool readinessYes;
  final List<RaceEvent> races;

  /// By race id.
  final Map<String, RaceDebrief> debriefs;
  final List<CompletedRide> rides;
  final List<DailyCheckIn> checkIns;
  final List<DayChoice> choices;
  final List<Clearance> clearances;

  /// The forecast to plan with; null when there is none to use.
  final Forecast? forecast;
  final ForecastFreshness? forecastFreshness;

  CalendarDay get today => CalendarDay.of(now);

  bool get flatPedals => pedals != PedalType.clipless;

  bool get canUseHeartRate =>
      sensors.contains(SensorKind.hrStrap) ||
      sensors.contains(SensorKind.smartwatch);

  bool get canUsePower =>
      sensors.contains(SensorKind.powerMeter) && profile.ftpWatts != null;
}
