import 'package:ride_doctor/core/science/explained.dart';
import 'package:ride_doctor/core/science/fuelling.dart';
import 'package:ride_doctor/core/science/heat_index.dart';
import 'package:ride_doctor/core/science/training_load.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/domain/session_library.dart';
import 'package:ride_doctor/features/plan/domain/week_numbers.dart';
import 'package:ride_doctor/features/plan/domain/week_template.dart';
import 'package:ride_doctor/features/profile/domain/rider_profile.dart';
import 'package:ride_doctor/features/race_prep/domain/countdown.dart';
import 'package:ride_doctor/features/race_prep/domain/race_debrief.dart';
import 'package:ride_doctor/features/race_prep/domain/race_event.dart';
import 'package:ride_doctor/features/weather/domain/forecast.dart';
import 'package:ride_doctor/features/weather/domain/ride_window.dart';

/// Two check-ins for one day, as one: the worse answer of each question,
/// and every warning sign. The app keeps one per day, but the plan must not
/// depend on the order records arrive in.
DailyCheckIn mergeCheckIns(DailyCheckIn a, DailyCheckIn b) {
  T? worse<T extends Enum>(T? x, T? y) {
    if (x == null) return y;
    if (y == null) return x;
    return x.index >= y.index ? x : y;
  }

  // SleepQuality runs good -> poor, Soreness none -> aLot, PainLevel none ->
  // severe, Illness none -> wholeBody: a higher index is always worse.
  return DailyCheckIn(
    day: a.day,
    sleep: worse(a.sleep, b.sleep),
    soreness: worse(a.soreness, b.soreness),
    pain: worse(a.pain, b.pain),
    painChangesMovement: a.painChangesMovement || b.painChangesMovement,
    illness: worse(a.illness, b.illness),
    warningSigns: {...a.warningSigns, ...b.warningSigns},
  );
}

/// Days the plan shows: today and the next 6.
const planDays = 7;

/// The longest ride the plan allows in danger heat (PROMPT.md 7.10:
/// "danger -> an early-morning window or indoor/easy session"). Our own
/// number.
const shortHotRideMinutes = 45;

/// The plan for today and the next 6 days (docs/PLAN.md).
///
/// A pure function: no clock, database or network inside. The same inputs
/// give the same plan, whatever order the lists arrive in.
DailyPlan buildPlan(PlanInputs inputs) => _Builder(inputs).build();

final class _Builder {
  new(PlanInputs raw) : inputs = raw, today = raw.today {
    rides = [...raw.rides]
      ..sort((a, b) {
        final byDay = a.day.compareTo(b.day);
        return byDay != 0 ? byDay : a.id.compareTo(b.id);
      });
    checkIns = {};
    for (final c in raw.checkIns) {
      final earlier = checkIns[c.day];
      checkIns[c.day] = earlier == null ? c : mergeCheckIns(earlier, c);
    }
    races = [...raw.races]
      ..sort((a, b) {
        final byStart = a.startsAt.compareTo(b.startsAt);
        return byStart != 0 ? byStart : a.id.compareTo(b.id);
      });
    history = History(
      rides: rides,
      checkIns: raw.checkIns,
      races: races,
      startedOn: raw.settings.startedOn,
    );
    load = loadTrend(
      rides: [
        for (final r in rides)
          LoggedRide(day: r.day, minutes: r.minutes, effort: r.effort),
      ],
      checkInDays: [for (final c in raw.checkIns) c.day],
      today: today,
    );
  }

  final PlanInputs inputs;
  final CalendarDay today;
  late final List<CompletedRide> rides;
  late final Map<CalendarDay, DailyCheckIn> checkIns;
  late final List<RaceEvent> races;
  late final History history;
  late final Explained<LoadTrend> load;

  final _weeks = <CalendarDay, WeekPlan>{};
  final _templates = <CalendarDay, WeekTemplate>{};

  DailyPlan build() {
    final days = <PlanDay>[];
    for (var i = 0; i < planDays; i++) {
      days.add(_planDay(today.addDays(i)));
    }
    final weekStarts = {for (final d in days) d.day.weekStart}.toList()..sort();
    return DailyPlan(
      days: days,
      weeks: [for (final w in weekStarts) _week(w)],
      load: load,
    );
  }

  // --- Week level ---------------------------------------------------------

  bool get _bigWeek => load.value.bigWeek;

  /// No growth this week or next (docs/PLAN.md 2.5). Judged from today.
  late final bool _holdGrowth = () {
    if (_bigWeek) return true;
    final weekAgo = today.addDays(-7);
    final recentRides = rides.where(
      (r) => !r.day.isBefore(weekAgo) && r.day.isBefore(today),
    );
    if (recentRides.where((r) => r.harderThanPlanned).length >= 2) return true;
    final recentCheckIns = checkIns.values.where(
      (c) => !c.day.isBefore(weekAgo) && !c.day.isAfter(today),
    );
    if (recentCheckIns.any(
      (c) => c.anyPain || (c.illness != null && c.illness != Illness.none),
    )) {
      return true;
    }
    if (recentCheckIns.where((c) => c.sleep == SleepQuality.poor).length >= 3) {
      return true;
    }
    if (inputs.clearances.any(
      (c) => !c.day.isAfter(today) && c.day.daysUntil(today) < 7,
    )) {
      return true;
    }
    final illnessReturn = _illnessReturnDay(today);
    return illnessReturn != null && illnessReturn.daysUntil(today) < 7;
  }();

  WeekPlan _week(CalendarDay weekStart) => _weeks[weekStart] ??= planWeek(
    history: history,
    inputs: inputs,
    weekStart: weekStart,
    holdGrowth: _holdGrowth,
  );

  WeekTemplate _template(CalendarDay weekStart) =>
      _templates[weekStart] ??= () {
        final week = _week(weekStart);
        final weekEnd = weekStart.addDays(6);
        final raceSoon = races.any((r) {
          final day = CalendarDay.of(r.startsAt);
          return !day.isBefore(today);
        });
        // A race inside the week uses one of its quality slots.
        final racesInWeek = races.where((r) {
          final day = CalendarDay.of(r.startsAt);
          return !day.isBefore(weekStart) && !day.isAfter(weekEnd);
        }).length;
        final quality = (week.quality - racesInWeek).clamp(0, 3);
        WeekTemplate layout(WeekPlan w) => buildTemplate(
          ridingDays: inputs.settings.ridingDays,
          longDay: inputs.settings.effectiveLongRideDay,
          quality: quality,
          level: w.level,
          goal: inputs.profile.goal,
          raceOnCalendar: raceSoon,
          targetMinutes: w.target.value,
          longCap: w.longRideCap,
        );
        final held = layout(week);
        if (!_holdGrowth) return held;
        // A smaller week can drop a riding day and hand its minutes to the
        // others. A hold must never make any one day longer than it would
        // have been without it, so each day keeps the shorter of the two.
        final free = layout(
          planWeek(
            history: history,
            inputs: inputs,
            weekStart: weekStart,
            holdGrowth: false,
          ),
        );
        return WeekTemplate(
          roles: held.roles,
          minutes: {
            for (final d in held.minutes.keys)
              d: held.minutes[d]! < free.minutes[d]!
                  ? held.minutes[d]!
                  : free.minutes[d]!,
          },
          routines: held.routines,
          qualityPlaced: held.qualityPlaced,
        );
      }();

  // --- Day level ----------------------------------------------------------

  PlanDay _planDay(CalendarDay day) {
    final week = _week(day.weekStart);
    final template = _template(day.weekStart);
    final limit = _Limit();
    final reasons = <PlanReason>[];
    final notes = <SessionNote>[];

    // 1. The planned session, before anything lowers it.
    var role = template.roles[day.weekday]!;
    var minutes = template.minutes[day.weekday]!;
    var type = _typeFor(role, week, day);
    var routine = template.routines[day.weekday] ?? Routine.none;

    // A rider-confirmed move (docs/PLAN.md 7.6).
    final move = _validMove(day.weekStart);
    if (move != null) {
      final (from, to) = move;
      if (day == from || day == to) {
        final other = day == from ? to : from;
        role = template.roles[other.weekday]!;
        minutes = template.minutes[other.weekday]!;
        type = _typeFor(role, week, other);
        routine = template.routines[other.weekday] ?? Routine.none;
        reasons.add(PlanReason.moved);
      }
    } else if (_requestedMove(day.weekStart) case (final from, _)
        when from == day) {
      reasons.add(PlanReason.moveIgnored);
    }

    // 2. Races: race day, the final 7 days, the taper, the days after.
    final raceToday = races.where((r) => CalendarDay.of(r.startsAt) == day);
    if (raceToday.isNotEmpty) {
      return _raceDay(day, raceToday.first);
    }
    final race = _nextRace(day);
    var taperFactor = 100;
    var halveReps = false;
    if (race != null) {
      final raceDay = CalendarDay.of(race.startsAt);
      final daysTo = day.daysUntil(raceDay);
      final taper = _taperDays(race);
      if (daysTo <= 7) {
        reasons.add(PlanReason.raceWeek);
        taperFactor = taper == longTaperDays ? 45 : 55;
        final layout = _finalWeekType(day, raceDay);
        type = layout;
        minutes = switch (layout) {
          SessionType.openers => 35,
          SessionType.sharpener => 45,
          SessionType.rest => 0,
          SessionType.longRide ||
          SessionType.easyEndurance => minutes < 60 ? minutes : 60,
          _ => minutes,
        };
        if (layout == SessionType.longRide) type = SessionType.easyEndurance;
        if (daysTo <= 4) {
          routine = routine == Routine.none ? Routine.none : Routine.mobility;
        }
        if (layout == SessionType.rest) routine = Routine.mobility;
      } else if (taper == longTaperDays && daysTo <= 14) {
        reasons.add(PlanReason.taper);
        taperFactor = 65;
        halveReps = true;
      }
    }
    final afterRace = _afterRace(day, limit);
    if (afterRace) reasons.add(PlanReason.afterRace);
    if (_racesClose(day)) reasons.add(PlanReason.twoRacesClose);

    if (taperFactor < 100 && !_isFixedLength(type)) {
      minutes = round5(minutes * taperFactor / 100);
    }

    // 3. Check-ins, illness, readiness, sleep, soreness, effort, spacing.
    _checkInRules(day, week, limit, reasons, type);

    // 4. Rider choices for the day.
    final choices = inputs.choices.where((c) => c.day == day).toList();
    var indoor = false;
    var atUsualTime = false;
    for (final choice in choices) {
      switch (choice.kind) {
        case DayChoiceKind.skip:
          limit.lower(SessionClass.rest);
          reasons.add(PlanReason.skipped);
        case DayChoiceKind.makeEasier:
          limit.lower(_oneStepDown(type.sessionClass));
          if (type.isQuality || type == SessionType.longRide) {
            limit.minutes(round5(minutes * 0.75));
          }
          reasons.add(PlanReason.madeEasier);
        case DayChoiceKind.rideIndoors:
          if (inputs.settings.hasTrainer) indoor = true;
        case DayChoiceKind.rideAtUsualTime:
          atUsualTime = true;
        case DayChoiceKind.move:
          break;
      }
    }

    // Stops end the day here: no session, no weather.
    if (limit.medicalStop) {
      return PlanDay(
        day: day,
        kind: DayKind.medicalStop,
        routine: Routine.none,
        reasons: _ordered(reasons),
        provisional: _provisional(day),
      );
    }
    if (limit.painStop || limit.ill) {
      return PlanDay(
        day: day,
        kind: limit.painStop ? DayKind.painStop : DayKind.ill,
        routine: Routine.none,
        reasons: _ordered(reasons),
        provisional: _provisional(day),
      );
    }

    // 5. Weather for the planned (possibly already lowered) session.
    var sessionType = _clampType(type, limit);
    var sessionMinutes = _clampMinutes(sessionType, type, minutes, limit);
    RideWindow? window;
    var movedFromUsual = false;
    var oneRepFewer = false;
    var extraRest = 0;
    if (sessionType != SessionType.rest) {
      final weather = _weather(
        day: day,
        type: sessionType,
        minutes: sessionMinutes,
        indoor: indoor,
        atUsualTime: atUsualTime,
        limit: limit,
        reasons: reasons,
        notes: notes,
      );
      window = weather.window;
      movedFromUsual = weather.movedFromUsual;
      indoor = weather.indoor;
      oneRepFewer = weather.oneRepFewer;
      extraRest = weather.extraRestSeconds;
      sessionType = _clampType(sessionType, limit);
      sessionMinutes = _clampMinutes(sessionType, type, sessionMinutes, limit);
    }

    // 6. The final session.
    if (sessionType == SessionType.rest) {
      final restRoutine = _restRoutine(routine, limit, role);
      return PlanDay(
        day: day,
        kind: DayKind.rest,
        routine: restRoutine,
        reasons: _ordered(reasons),
        provisional: _provisional(day),
        moveSuggestion: _moveSuggestion(day, type, reasons),
      );
    }
    final session = buildSession(
      sessionType,
      sessionMinutes,
      shape: SessionShape(
        step: _stepFor(sessionType, week),
        maxEffort: limit.maxEffort,
        stridesAllowed: limit.strides,
        oneRepFewer: oneRepFewer,
        extraRestSeconds: extraRest,
        halveReps: halveReps,
        indoor: indoor,
        raceType: race?.type ?? _latestRaceType,
        canUseHeartRate: inputs.canUseHeartRate,
        canUsePower: inputs.canUsePower,
      ),
    );
    _sessionNotes(session, window, indoor, notes);
    return PlanDay(
      day: day,
      kind: DayKind.training,
      session: session,
      routine: Routine.none,
      reasons: _ordered(reasons),
      window: indoor ? null : window,
      windowMovedFromUsual: movedFromUsual && !indoor,
      notes: _rankedNotes(notes),
      provisional: _provisional(day),
      moveSuggestion: _moveSuggestion(day, type, reasons),
    );
  }

  bool _provisional(CalendarDay day) => today.daysUntil(day) >= 2;

  // --- Session type from the template -------------------------------------

  SessionType _typeFor(DayRole role, WeekPlan week, CalendarDay day) =>
      switch (role) {
        DayRole.rest => SessionType.rest,
        DayRole.recovery => SessionType.recoverySpin,
        DayRole.easy => SessionType.easyEndurance,
        DayRole.skills => SessionType.skills,
        DayRole.long => SessionType.longRide,
        DayRole.quality => _qualityType(week),
      };

  /// docs/PLAN.md 4, "Quality type".
  SessionType _qualityType(WeekPlan week) {
    if (inputs.readinessYes && !_cleared(ClearanceKind.hardTraining)) {
      return SessionType.tempo;
    }
    if (week.kind == WeekKind.settleIn ||
        week.level == RiderLevel.starter ||
        week.level == RiderLevel.beginner) {
      return SessionType.tempo;
    }
    final k = history.weekIndex(week.weekStart);
    switch (inputs.profile.goal) {
      case RidingGoal.ridePainFree || RidingGoal.generalFitness:
        return SessionType.tempo;
      case RidingGoal.buildEndurance:
        return k.isEven ? SessionType.tempo : SessionType.threshold;
      case RidingGoal.finishFirstRace || RidingGoal.raceFaster:
        break;
    }
    final next = _nextRace(week.weekStart);
    if (next?.type == RaceType.timeTrial) return SessionType.threshold;
    final rotation = _rotation;
    return rotation[k % rotation.length];
  }

  late final List<SessionType> _rotation = () {
    final debrief = _latestDebrief;
    final struggles = debrief?.struggles ?? const <StruggleArea>{};
    final list = <SessionType>[
      if (struggles.contains(StruggleArea.climbs)) SessionType.hillRepeats,
      if (struggles.contains(StruggleArea.accelerations) ||
          struggles.contains(StruggleArea.sprint))
        SessionType.raceAccelerations,
      if (struggles.contains(StruggleArea.pacing)) SessionType.threshold,
    ];
    return list.isEmpty
        ? const [SessionType.hillRepeats, SessionType.threshold]
        : list;
  }();

  RaceDebrief? get _latestDebrief {
    RaceDebrief? latest;
    for (final debrief in inputs.debriefs.values) {
      if (latest == null || debrief.recordedAt.isAfter(latest.recordedAt)) {
        latest = debrief;
      }
    }
    return latest;
  }

  RaceType? get _latestRaceType {
    final past = races.where((r) => r.startsAt.isBefore(inputs.now));
    return past.isEmpty ? null : past.last.type;
  }

  int _stepFor(SessionType type, WeekPlan week) {
    final beginner =
        week.level == RiderLevel.starter || week.level == RiderLevel.beginner;
    if (!beginner) return week.step;
    final cap = type == SessionType.tempo ? 2 : 1;
    return week.step < cap ? week.step : cap;
  }

  // --- Races ---------------------------------------------------------------

  int _taperDays(RaceEvent race) {
    final added = race.addedAt;
    if (added == null) return shortTaperDays;
    return taperDaysFor(addedAt: added, raceStart: race.startsAt);
  }

  /// The earliest race on or after [day].
  RaceEvent? _nextRace(CalendarDay day) {
    for (final race in races) {
      if (!CalendarDay.of(race.startsAt).isBefore(day)) return race;
    }
    return null;
  }

  /// The layout of the final 7 days (docs/PLAN.md 6).
  SessionType _finalWeekType(CalendarDay day, CalendarDay raceDay) {
    final riding = inputs.settings.ridingDays;
    bool ridesOn(CalendarDay d) => riding.contains(d.weekday);
    final minus1 = raceDay.addDays(-1);
    final minus2 = raceDay.addDays(-2);
    final openersDay = ridesOn(minus1)
        ? minus1
        : ridesOn(minus2)
        ? minus2
        : null;
    if (day == openersDay) return SessionType.openers;
    if (day == minus1 || day == minus2) return SessionType.rest;
    // The sharpener: the latest riding day in race-5 .. race-3 that is 3 or
    // more days after any earlier race.
    CalendarDay? sharpenerDay;
    for (var back = 3; back <= 5; back++) {
      final candidate = raceDay.addDays(-back);
      if (!ridesOn(candidate)) continue;
      final tooSoon = races.any((r) {
        final d = CalendarDay.of(r.startsAt);
        return d.isBefore(raceDay) &&
            !d.isAfter(candidate) &&
            d.daysUntil(candidate) < 3;
      });
      if (!tooSoon) {
        sharpenerDay = candidate;
        break;
      }
    }
    if (day == sharpenerDay) return SessionType.sharpener;
    if (!ridesOn(day)) return SessionType.rest;
    return SessionType.easyEndurance;
  }

  /// Limits in the days after a race (docs/PLAN.md 6). True when one
  /// applies.
  bool _afterRace(CalendarDay day, _Limit limit) {
    var applied = false;
    for (final race in races) {
      final raceDay = CalendarDay.of(race.startsAt);
      final after = raceDay.daysUntil(day);
      if (after < 1) continue;
      final long = _expectedRaceMinutes(race) >= 90;
      if (after == 1) {
        limit
          ..lower(SessionClass.recovery)
          ..minutes(30)
          ..routine(Routine.mobility);
        applied = true;
      } else if (after == 2) {
        limit
          ..lower(SessionClass.easy)
          ..minutes(60);
        applied = true;
      } else if (after == 3 && long) {
        limit.lower(SessionClass.easy);
        applied = true;
      }
    }
    return applied;
  }

  int _expectedRaceMinutes(RaceEvent race) {
    final given = race.durationMinutes;
    if (given != null) return given;
    final km =
        race.distanceKm ??
        (race.laps != null && race.lapLengthKm != null
            ? race.laps! * race.lapLengthKm!
            : null);
    if (km == null) return 60;
    final speed = switch (race.type) {
      RaceType.criterium || RaceType.timeTrial => 30,
      RaceType.roadRace => 27,
      RaceType.gravel => 20,
      RaceType.mtbXc => 12,
    };
    return (km / speed * 60).round();
  }

  bool _racesClose(CalendarDay day) {
    final upcoming = races
        .where((r) => !CalendarDay.of(r.startsAt).isBefore(day))
        .toList();
    if (upcoming.length < 2) return false;
    final first = CalendarDay.of(upcoming[0].startsAt);
    final second = CalendarDay.of(upcoming[1].startsAt);
    return day.daysUntil(first) <= 7 && first.daysUntil(second) < 7;
  }

  PlanDay _raceDay(CalendarDay day, RaceEvent race) {
    final advice = <RaceAdvice>[];
    final reasons = <PlanReason>[PlanReason.raceDay];
    final checkIn = checkIns[day];
    if (_medicalStopOn(day) || (checkIn?.medicalStop ?? false)) {
      advice.add(RaceAdvice.doNotRaceSeekCare);
    }
    final yesterday = checkIns[day.addDays(-1)];
    if (_painStopOn(day) || (yesterday?.pain == PainLevel.moderate)) {
      advice.add(RaceAdvice.adviseNotRacingPain);
    }
    if (_illOn(day)) advice.add(RaceAdvice.noRacingWithFever);
    final forecastDay = _usableForecastDay(day);
    if (forecastDay != null) {
      final start = race.startsAt;
      final window = describeWindow(
        day: forecastDay,
        start: start,
        durationMinutes: _expectedRaceMinutes(race).clamp(10, 600),
      );
      if (window != null) {
        if (window.thunderstorm) advice.add(RaceAdvice.thunderFollowOrganiser);
        if (window.heatRisk == HeatRisk.extremeDanger) {
          advice.add(RaceAdvice.adviseNotStartingHeat);
        } else if (window.heatRisk == HeatRisk.danger) {
          advice.add(RaceAdvice.dangerHeatOnlyIfUsedToIt);
        }
      }
    }
    if (advice.isNotEmpty) reasons.add(PlanReason.raceAdvice);
    final medical = advice.contains(RaceAdvice.doNotRaceSeekCare);
    return PlanDay(
      day: day,
      kind: medical ? DayKind.medicalStop : DayKind.race,
      session: medical
          ? null
          : buildSession(SessionType.race, _expectedRaceMinutes(race)),
      routine: Routine.none,
      reasons: medical ? [PlanReason.medicalStop, ...reasons] : reasons,
      raceId: race.id,
      raceAdvice: advice,
      notes: medical
          ? const []
          : _rankedNotes([
              SessionNote.heatWarningSigns,
              SessionNote.drink,
              if (_expectedRaceMinutes(race) >= 60) SessionNote.fuel,
            ]),
      provisional: _provisional(day),
    );
  }

  // --- Check-in rules (docs/PLAN.md 7.1) ----------------------------------

  bool _cleared(ClearanceKind kind, {CalendarDay? since}) =>
      inputs.clearances.any(
        (c) =>
            c.kind == kind &&
            !c.day.isAfter(today) &&
            (since == null || !c.day.isBefore(since)),
      );

  /// The first day of the warning sign still in force on [day], if any.
  CalendarDay? _medicalStopSince(CalendarDay day) {
    final signs = <CalendarDay>[
      for (final c in checkIns.values)
        if (c.medicalStop && !c.day.isAfter(day)) c.day,
      for (final d in inputs.debriefs.values)
        if (d.hasRedFlag && !CalendarDay.of(d.recordedAt).isAfter(day))
          CalendarDay.of(d.recordedAt),
    ]..sort();
    for (final sign in signs) {
      final cleared = inputs.clearances.any(
        (c) =>
            c.kind == ClearanceKind.warningSign &&
            !c.day.isBefore(sign) &&
            !c.day.isAfter(day),
      );
      if (!cleared) return sign;
    }
    return null;
  }

  bool _medicalStopOn(CalendarDay day) => _medicalStopSince(day) != null;

  /// Days since a warning-sign clearance, if it is the latest event.
  bool _recentlyCleared(CalendarDay day) => inputs.clearances.any(
    (c) =>
        c.kind == ClearanceKind.warningSign &&
        !c.day.isAfter(day) &&
        c.day.daysUntil(day) < 3,
  );

  bool _painStopOn(CalendarDay day) {
    // The latest check-in on or before [day] that answered the pain
    // question decides: a stop stays until one shows no or mild pain and
    // normal movement.
    final answered =
        checkIns.values
            .where((c) => !c.day.isAfter(day) && c.pain != null)
            .toList()
          ..sort((a, b) => a.day.compareTo(b.day));
    if (answered.isEmpty) return false;
    final last = answered.last;
    return last.pain == PainLevel.moderate && last.painChangesMovement;
  }

  bool _illOn(CalendarDay day) {
    final answered =
        checkIns.values
            .where((c) => !c.day.isAfter(day) && c.illness != null)
            .toList()
          ..sort((a, b) => a.day.compareTo(b.day));
    return answered.isNotEmpty && answered.last.illness == Illness.wholeBody;
  }

  /// The first "well" check-in after a whole-body illness, on or before
  /// [day].
  CalendarDay? _illnessReturnDay(CalendarDay day) {
    final answered =
        checkIns.values
            .where((c) => !c.day.isAfter(day) && c.illness != null)
            .toList()
          ..sort((a, b) => a.day.compareTo(b.day));
    CalendarDay? returnDay;
    var wasIll = false;
    for (final c in answered) {
      if (c.illness == Illness.wholeBody) {
        wasIll = true;
        returnDay = null;
      } else if (wasIll) {
        returnDay ??= c.day;
        wasIll = false;
      }
    }
    return returnDay;
  }

  void _checkInRules(
    CalendarDay day,
    WeekPlan week,
    _Limit limit,
    List<PlanReason> reasons,
    SessionType planned,
  ) {
    if (_medicalStopOn(day)) {
      limit.medicalStop = true;
      reasons.add(PlanReason.medicalStop);
      return;
    }
    if (_recentlyCleared(day)) {
      limit.lower(SessionClass.easy);
      reasons.add(PlanReason.medicalCleared);
    }
    if (_painStopOn(day)) {
      limit.painStop = true;
      reasons.add(PlanReason.painStop);
      return;
    }
    if (_illOn(day)) {
      limit.ill = true;
      reasons.add(PlanReason.ill);
      return;
    }
    final returnDay = _illnessReturnDay(day.addDays(-1));
    if (returnDay != null) {
      final after = returnDay.daysUntil(day);
      if (after == 1) {
        limit
          ..lower(SessionClass.recovery)
          ..minutes(30);
        reasons.add(PlanReason.returnAfterIllness);
      } else if (after == 2) {
        limit
          ..lower(SessionClass.easy)
          ..minutes(60);
        reasons.add(PlanReason.returnAfterIllness);
      }
    }

    final yesterday = checkIns[day.addDays(-1)];
    final twoDaysAgo = checkIns[day.addDays(-2)];
    if (yesterday?.pain == PainLevel.moderate) {
      limit
        ..lower(SessionClass.recovery)
        ..minutes(30)
        ..noStrides()
        ..routine(Routine.mobility);
      reasons.add(PlanReason.painYesterday);
    } else if (yesterday?.pain == PainLevel.mild) {
      limit
        ..lower(SessionClass.easy)
        ..minutes(60)
        ..noStrides();
      reasons.add(PlanReason.painYesterday);
    }
    if (twoDaysAgo?.pain == PainLevel.moderate) {
      limit.lower(SessionClass.easy);
      if (!reasons.contains(PlanReason.painYesterday)) {
        reasons.add(PlanReason.painYesterday);
      }
    }
    if (_painRecurring(day)) {
      limit
        ..lower(SessionClass.easy)
        ..noStrides();
      reasons.add(PlanReason.painRecurring);
    }
    if (yesterday?.illness == Illness.mildAboveNeck) {
      limit
        ..lower(SessionClass.easy)
        ..minutes(60)
        ..noStrides();
      reasons.add(PlanReason.coldYesterday);
    }
    if (inputs.readinessYes && !_cleared(ClearanceKind.hardTraining)) {
      limit
        ..effort(4)
        ..noStrides()
        ..lower(SessionClass.moderate);
      reasons.add(PlanReason.readinessHold);
    }

    // Sleep: the night before [day], and the one before that.
    final lastNight = checkIns[day]?.sleep;
    final nightBefore = yesterday?.sleep;
    if (lastNight == SleepQuality.poor && nightBefore == SleepQuality.poor) {
      limit
        ..lower(SessionClass.recovery)
        ..minutes(45);
      reasons.add(PlanReason.twoPoorNights);
    } else if (lastNight == SleepQuality.poor) {
      limit
        ..lower(SessionClass.easy)
        ..sleepTrim()
        ..noStrides();
      reasons.add(PlanReason.poorSleep);
    }
    if (yesterday?.soreness == Soreness.aLot) {
      limit
        ..lower(SessionClass.recovery)
        ..minutes(45)
        ..routine(Routine.mobility);
      reasons.add(PlanReason.verySore);
    } else if (twoDaysAgo?.soreness == Soreness.aLot) {
      limit.lower(SessionClass.easy);
      reasons.add(PlanReason.verySore);
    }

    // Effort and spacing, from rides actually done.
    final rodeYesterday = rides.where((r) => r.day == day.addDays(-1));
    if (rodeYesterday.any((r) => r.harderThanPlanned)) {
      limit.lower(SessionClass.easy);
      reasons.add(PlanReason.harderThanPlanned);
    } else if (rodeYesterday.any((r) => r.wasQuality)) {
      limit.lower(SessionClass.easy);
      reasons.add(PlanReason.hardYesterday);
    }
    final qualityDone = rides
        .where(
          (r) =>
              !r.day.isBefore(day.weekStart) &&
              r.day.isBefore(day) &&
              r.wasQuality,
        )
        .length;
    // The sharpener is part of the taper, not an extra hard day.
    if (week.quality > 0 &&
        qualityDone >= week.quality &&
        planned != SessionType.sharpener) {
      limit.lower(SessionClass.easy);
      reasons.add(PlanReason.qualityDone);
    } else if (week.quality == 0 &&
        qualityDone > 0 &&
        planned.isQuality &&
        planned != SessionType.sharpener) {
      limit.lower(SessionClass.easy);
      reasons.add(PlanReason.qualityDone);
    }

    // The big week removes tomorrow's quality only with another sign.
    if (_bigWeek && day == today.addDays(1)) {
      final todays = checkIns[today];
      final otherSign =
          todays?.sleep == SleepQuality.poor ||
          todays?.soreness == Soreness.aLot ||
          rides.any((r) => r.day == today && r.harderThanPlanned);
      if (otherSign) {
        limit.lower(SessionClass.easy);
        reasons.add(PlanReason.bigWeek);
      }
    }
    if (_bigWeek && day == today && !reasons.contains(PlanReason.bigWeek)) {
      reasons.add(PlanReason.bigWeek);
    }
    if (week.returning && day.weekStart == today.weekStart) {
      reasons.add(PlanReason.returning);
    }
    if (week.kind == WeekKind.settleIn && !week.returning) {
      reasons.add(PlanReason.settleIn);
    }
    if (week.kind == WeekKind.recovery) reasons.add(PlanReason.recoveryWeek);
  }

  bool _painRecurring(CalendarDay day) {
    final recent =
        checkIns.values
            .where((c) => c.day.isBefore(day) && c.pain != null)
            .toList()
          ..sort((a, b) => b.day.compareTo(a.day));
    // Two pain-free check-ins in a row clear it.
    if (recent.length >= 2 && !recent[0].anyPain && !recent[1].anyPain) {
      return false;
    }
    final lastFour = recent.take(4);
    return lastFour.where((c) => c.anyPain).length >= 3;
  }

  // --- Weather (docs/PLAN.md 7.3-7.5) --------------------------------------

  DayWeather? _usableForecastDay(CalendarDay day) {
    final forecast = inputs.forecast;
    final freshness = inputs.forecastFreshness;
    if (forecast == null ||
        freshness == null ||
        freshness == ForecastFreshness.expired) {
      return null;
    }
    return forecast.dayOf(day);
  }

  _Weather _weather({
    required CalendarDay day,
    required SessionType type,
    required int minutes,
    required bool indoor,
    required bool atUsualTime,
    required _Limit limit,
    required List<PlanReason> reasons,
    required List<SessionNote> notes,
  }) {
    final settings = inputs.settings;
    final coolRoom = settings.hasTrainer && settings.trainerRoomCooled;
    final keySession = type.isQuality || type == SessionType.longRide;
    final forecastDay = _usableForecastDay(day);
    if (forecastDay == null) {
      reasons.add(PlanReason.noForecast);
      if (!indoor && keySession) notes.add(SessionNote.rideBeforeTen);
      return _Weather(indoor: indoor);
    }
    if (inputs.forecastFreshness == ForecastFreshness.stale) {
      reasons.add(PlanReason.staleForecast);
    }
    if (indoor && coolRoom) return const _Weather(indoor: true);

    final windows = daylightWindows(
      day: forecastDay,
      durationMinutes: minutes,
      notBefore: day == today ? inputs.now : null,
      stepMinutes: 30,
    );
    final slot = settings.usualSlot;
    final preferred = (slot?.start ?? TimeSlot.earlyMorning.start).on(day);
    final inSlot = slot == null
        ? windows
        : [
            for (final w in windows)
              if (w.start.hour >= slot.startHour && w.start.hour < slot.endHour)
                w,
          ];
    if (windows.isEmpty) {
      // Today: no time left in daylight. Later days: the forecast does not
      // cover the whole of a ride.
      if (day == today) {
        reasons.add(PlanReason.noWindowLeft);
      } else {
        reasons.add(PlanReason.noForecast);
        if (!indoor && keySession) notes.add(SessionNote.rideBeforeTen);
      }
      return _Weather(indoor: indoor);
    }
    final threshold = keySession ? HeatRisk.extremeCaution : HeatRisk.danger;
    final usual = bestWindow(windows: inSlot, preferredStart: preferred);
    final anyBest = bestWindow(windows: windows, preferredStart: preferred);
    var chosen = usual;
    var moved = false;
    if (!atUsualTime &&
        (usual == null || usual.heatRisk.index >= threshold.index)) {
      if (anyBest != null &&
          (usual == null || anyBest.heatRisk.index < usual.heatRisk.index)) {
        chosen = anyBest;
        moved = slot != null;
      }
    }
    if (chosen == null) {
      // Every window has a storm.
      reasons.add(PlanReason.stormAllDay);
      if (settings.hasTrainer) {
        return _heatRules(
          window: anyBest,
          type: type,
          indoor: true,
          coolRoom: coolRoom,
          limit: limit,
          reasons: reasons,
          notes: notes,
          moved: false,
          fallbackRisk: _coolestCategory(windows),
        );
      }
      limit.lower(SessionClass.rest);
      return const _Weather();
    }
    // Too hot for the whole ride? A short easy ride may still fit in a
    // cooler window (dawn is often a category cooler for 45 minutes than
    // for 90). Doing this here, not only when a check-in has already
    // shortened the ride, keeps "more data never makes a day harder" true.
    if (chosen.heatRisk.index >= HeatRisk.danger.index &&
        minutes > shortHotRideMinutes) {
      final short = bestWindow(
        windows: daylightWindows(
          day: forecastDay,
          durationMinutes: shortHotRideMinutes,
          notBefore: day == today ? inputs.now : null,
          stepMinutes: 30,
        ),
        preferredStart: preferred,
      );
      if (short != null && short.heatRisk.index < chosen.heatRisk.index) {
        chosen = short;
        moved =
            slot != null &&
            !(short.start.hour >= slot.startHour &&
                short.start.hour < slot.endHour);
        limit
          ..lower(SessionClass.easy)
          ..minutes(shortHotRideMinutes);
      }
    }
    if (moved) reasons.add(PlanReason.windowMoved);
    return _heatRules(
      window: chosen,
      type: type,
      indoor: indoor,
      coolRoom: coolRoom,
      limit: limit,
      reasons: reasons,
      notes: notes,
      moved: moved,
    );
  }

  /// Indoors, the rider can pick the coolest time of day.
  HeatRisk _coolestCategory(List<RideWindow> windows) => windows
      .map((w) => w.heatRisk)
      .reduce((a, b) => a.index < b.index ? a : b);

  _Weather _heatRules({
    required RideWindow? window,
    required SessionType type,
    required bool indoor,
    required bool coolRoom,
    required _Limit limit,
    required List<PlanReason> reasons,
    required List<SessionNote> notes,
    required bool moved,
    HeatRisk? fallbackRisk,
  }) {
    final risk = window?.heatRisk ?? fallbackRisk ?? HeatRisk.notHazardous;
    final keySession = type.isQuality || type == SessionType.longRide;
    final acclimatised = inputs.settings.acclimatisedOn(today);
    var goIndoor = indoor;
    var oneRepFewer = false;
    var extraRest = 0;
    switch (risk) {
      case HeatRisk.extremeDanger:
        reasons.add(PlanReason.heatExtremeDanger);
        if (coolRoom) {
          goIndoor = true;
        } else {
          limit.lower(SessionClass.rest);
        }
      case HeatRisk.danger:
        reasons.add(PlanReason.heatDanger);
        if (coolRoom) {
          goIndoor = true;
        } else {
          limit
            ..lower(SessionClass.easy)
            ..minutes(shortHotRideMinutes);
        }
      case HeatRisk.extremeCaution:
        reasons.add(PlanReason.heatExtremeCaution);
        if (!acclimatised && keySession) {
          reasons.add(PlanReason.notAcclimatised);
          if (type.isQuality) {
            limit
              ..lower(SessionClass.easy)
              ..minutes(60);
          } else {
            limit.minutes(90);
          }
        } else if (type.isQuality) {
          oneRepFewer = true;
          extraRest = 60;
        } else if (type == SessionType.longRide) {
          limit.minutes(120);
        } else {
          limit.minutes(90);
        }
      case HeatRisk.caution || HeatRisk.notHazardous:
        break;
    }
    if (window != null && !goIndoor) {
      if (window.rain == RainLevel.likely) {
        reasons.add(PlanReason.rainLikely);
        limit.noStrides();
        if (type == SessionType.skills) limit.lower(SessionClass.easy);
        if (type.isQuality) {
          if (inputs.settings.hasTrainer) {
            goIndoor = true;
          } else {
            limit.lower(SessionClass.easy);
          }
        }
        if (type == SessionType.longRide) limit.minutes(90);
      }
      if (window.rain == RainLevel.likely ||
          window.rain == RainLevel.possible) {
        notes.add(SessionNote.wetRoads);
      }
      final uv = window.maxUvIndex?.round();
      if (uv != null && uv >= 8) {
        notes.add(SessionNote.uvExtra);
      } else if (uv != null && uv >= 3) {
        notes.add(SessionNote.uv);
      }
    }
    if (risk.index >= HeatRisk.extremeCaution.index &&
        !(goIndoor && coolRoom)) {
      notes.add(SessionNote.heatWarningSigns);
    }
    if (risk.index >= HeatRisk.extremeCaution.index && window != null) {
      notes.add(SessionNote.electrolytes);
    }
    return _Weather(
      window: window,
      movedFromUsual: moved,
      indoor: goIndoor,
      oneRepFewer: oneRepFewer,
      extraRestSeconds: extraRest,
    );
  }

  // --- Clamping -------------------------------------------------------------

  SessionType _clampType(SessionType type, _Limit limit) {
    if (type == SessionType.rest) return type;
    final max = limit.maxClass;
    if (type.sessionClass.index <= max.index) {
      // Openers and the sharpener keep their type; strides limits shape them.
      return type;
    }
    return switch (max) {
      SessionClass.rest => SessionType.rest,
      SessionClass.recovery => SessionType.recoverySpin,
      SessionClass.easy =>
        type == SessionType.longRide &&
                (limit.maxMinutes ?? 300) >=
                    typeBounds(SessionType.longRide).min
            ? SessionType.longRide
            : SessionType.easyEndurance,
      SessionClass.moderate => SessionType.tempo,
      SessionClass.hard => type,
    };
  }

  int _clampMinutes(
    SessionType type,
    SessionType planned,
    int minutes,
    _Limit limit,
  ) {
    if (type == SessionType.rest) return 0;
    if (type == SessionType.longRide &&
        (limit.maxMinutes ?? 300) < typeBounds(SessionType.longRide).min) {
      return _clampMinutes(SessionType.easyEndurance, planned, minutes, limit);
    }
    var m = minutes;
    if (limit.sleepTrimmed && planned.isQuality) m = round5(m * 0.75);
    if (limit.sleepTrimmed && planned == SessionType.longRide) {
      m = round5(m * 0.8);
    }
    if (limit.sleepTrimmed && planned.isQuality && m > 60) m = 60;
    final cap = limit.maxMinutes;
    if (cap != null && m > cap) m = cap;
    final bounds = typeBounds(type);
    if (m > bounds.max) m = bounds.max;
    if (m < bounds.min) m = bounds.min;
    // A cap below the type's minimum wins: never longer than a rule allows.
    if (cap != null && m > cap) m = cap;
    return m;
  }

  bool _isFixedLength(SessionType type) =>
      type == SessionType.openers ||
      type == SessionType.sharpener ||
      type == SessionType.rest;

  SessionClass _oneStepDown(SessionClass c) => switch (c) {
    SessionClass.hard || SessionClass.moderate => SessionClass.easy,
    SessionClass.easy => SessionClass.recovery,
    SessionClass.recovery || SessionClass.rest => SessionClass.rest,
  };

  Routine _restRoutine(Routine planned, _Limit limit, DayRole role) {
    // A riding day lowered to rest gets mobility at most.
    final base = role == DayRole.rest ? planned : Routine.mobility;
    return limit.routineCap(base);
  }

  // --- Moves (docs/PLAN.md 7.6) -------------------------------------------

  (CalendarDay, CalendarDay)? _requestedMove(CalendarDay weekStart) {
    final moves =
        inputs.choices
            .where(
              (c) =>
                  c.kind == DayChoiceKind.move &&
                  c.day.weekStart == weekStart &&
                  c.moveTo != null,
            )
            .toList()
          ..sort((a, b) => a.day.compareTo(b.day));
    if (moves.isEmpty) return null;
    return (moves.first.day, moves.first.moveTo!);
  }

  (CalendarDay, CalendarDay)? _validMove(CalendarDay weekStart) {
    final requested = _requestedMove(weekStart);
    if (requested == null) return null;
    final (from, to) = requested;
    return _moveTargetValid(from, to) ? requested : null;
  }

  bool _moveTargetValid(CalendarDay from, CalendarDay to) {
    if (to.weekStart != from.weekStart || !to.isAfter(from)) return false;
    final template = _template(from.weekStart);
    final fromRole = template.roles[from.weekday]!;
    if (!isKeyRole(fromRole)) return false;
    if (template.roles[to.weekday] != DayRole.easy) return false;
    // Key days stay 2 or more apart after the swap.
    final roles = {...template.roles}
      ..[to.weekday] = fromRole
      ..[from.weekday] = DayRole.easy;
    final keys = [
      for (var d = 1; d <= 7; d++)
        if (isKeyRole(roles[d]!)) d,
    ];
    for (final a in keys) {
      for (final b in keys) {
        if (a < b && (b - a) < 2) return false;
      }
    }
    // Not within 2 days of a race.
    if (races.any((r) {
      final d = CalendarDay.of(r.startsAt);
      return to.daysUntil(d).abs() <= 2;
    })) {
      return false;
    }
    // A forecast that is not too hot or wet for it.
    final forecastDay = _usableForecastDay(to);
    if (forecastDay == null) return false;
    final windows = daylightWindows(
      day: forecastDay,
      durationMinutes: template.minutes[from.weekday]!.clamp(20, 300),
      stepMinutes: 30,
    );
    final best = bestWindow(
      windows: windows,
      preferredStart: TimeSlot.earlyMorning.start.on(to),
    );
    return best != null &&
        best.heatRisk.index <= HeatRisk.extremeCaution.index &&
        best.rain != RainLevel.likely;
  }

  CalendarDay? _moveSuggestion(
    CalendarDay day,
    SessionType planned,
    List<PlanReason> reasons,
  ) {
    if (day != today) return null;
    if (!(planned.isQuality || planned == SessionType.longRide)) return null;
    const lowering = {
      PlanReason.heatDanger,
      PlanReason.heatExtremeDanger,
      PlanReason.stormAllDay,
      PlanReason.rainLikely,
      PlanReason.notAcclimatised,
      PlanReason.poorSleep,
    };
    if (!reasons.any(lowering.contains)) return null;
    if (_requestedMove(day.weekStart) != null) return null;
    for (
      var d = day.addDays(1);
      d.weekStart == day.weekStart;
      d = d.addDays(1)
    ) {
      if (_moveTargetValid(day, d)) return d;
    }
    return null;
  }

  // --- Notes ----------------------------------------------------------------

  void _sessionNotes(
    PlannedSession session,
    RideWindow? window,
    bool indoor,
    List<SessionNote> notes,
  ) {
    final minutes = session.minutes;
    final hot =
        window != null && window.heatRisk.index >= HeatRisk.caution.index;
    if (minutes >= 60 || hot) notes.add(SessionNote.drink);
    if (minutes >= 120) notes.add(SessionNote.electrolytes);
    if (carbohydrateDuringRide(rideMinutes: minutes).value.needed) {
      notes.add(SessionNote.fuel);
    }
    if (indoor) notes.add(SessionNote.indoorHeat);
    final cramps =
        _latestDebrief?.symptoms.contains(RaceSymptom.cramps) ?? false;
    if (cramps &&
        (session.type == SessionType.longRide || session.type.isQuality)) {
      notes.add(SessionNote.cramps);
    }
    if (inputs.profile.goal == RidingGoal.finishFirstRace &&
        session.type == SessionType.longRide) {
      notes.add(SessionNote.pacingFirstRace);
    }
  }

  /// Safety first, then heat, then fuel and drink, then the rest; no
  /// duplicates.
  List<SessionNote> _rankedNotes(List<SessionNote> notes) {
    const order = [
      SessionNote.heatWarningSigns,
      SessionNote.rideBeforeTen,
      SessionNote.uvExtra,
      SessionNote.wetRoads,
      SessionNote.drink,
      SessionNote.electrolytes,
      SessionNote.fuel,
      SessionNote.uv,
      SessionNote.indoorHeat,
      SessionNote.cramps,
      SessionNote.pacingFirstRace,
      SessionNote.timeTrialPacing,
    ];
    final unique = notes.toSet();
    return [
      for (final note in order)
        if (unique.contains(note)) note,
    ];
  }

  /// Headline order (docs/PLAN.md 7.7); no duplicates.
  List<PlanReason> _ordered(List<PlanReason> reasons) {
    final unique = reasons.toSet();
    return [
      for (final reason in PlanReason.values)
        if (unique.contains(reason)) reason,
    ];
  }
}

final class _Weather {
  const new({
    this.window,
    this.movedFromUsual = false,
    this.indoor = false,
    this.oneRepFewer = false,
    this.extraRestSeconds = 0,
  });

  final RideWindow? window;
  final bool movedFromUsual;
  final bool indoor;
  final bool oneRepFewer;
  final int extraRestSeconds;
}

/// The most restrictive value of each constraint so far. Every method only
/// ever lowers, which is why the order rules run in cannot matter.
final class _Limit {
  SessionClass maxClass = SessionClass.hard;
  int? maxMinutes;
  int maxEffort = maxPlannedEffort;
  bool strides = true;
  Routine maxRoutine = Routine.strength;
  bool medicalStop = false;
  bool painStop = false;
  bool ill = false;
  bool sleepTrimmed = false;

  void lower(SessionClass to) {
    if (to.index < maxClass.index) maxClass = to;
  }

  void minutes(int cap) {
    final current = maxMinutes;
    if (current == null || cap < current) maxMinutes = cap;
  }

  void effort(int cap) {
    if (cap < maxEffort) maxEffort = cap;
  }

  void noStrides() => strides = false;

  void sleepTrim() => sleepTrimmed = true;

  void routine(Routine cap) {
    if (cap.index < maxRoutine.index) maxRoutine = cap;
  }

  Routine routineCap(Routine planned) =>
      planned.index > maxRoutine.index ? maxRoutine : planned;
}
