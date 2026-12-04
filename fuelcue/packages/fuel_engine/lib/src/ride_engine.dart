import 'dart:math' as math;

import 'constants.dart';
import 'cue.dart';
import 'energy.dart';
import 'heat.dart';
import 'ride_setup.dart';
import 'safety_caps.dart';
import 'targets.dart';

/// The parts an instruction can be made of. Several parts that fall due
/// together become one [Cue]; the order here is the priority order.
enum _Part {
  coolDown,
  heatWarning,
  refill,
  drink,
  eat,
  missedMeals,
  shade,
  plainWater,
  watchdog,
}

/// Why an eating or drinking cue left the screen without being done.
enum _Away { later, skipped, interrupted }

/// A drink or eat instruction coming back after Later or Skip.
final class _Return {
  _Return({
    required this.part,
    required this.dueAt,
    required this.slotId,
    required this.presentation,
    required this.returned,
  });

  final _Part part;
  final Duration dueAt;
  final String slotId;
  final int presentation;
  final bool returned;

  Map<String, Object?> toJson() => {
    'part': part.name,
    'due': dueAt.inMicroseconds,
    'slot': slotId,
    'n': presentation,
    'returned': returned,
  };

  static _Return fromJson(Map<String, Object?> json) => _Return(
    part: _Part.values.byName(json['part']! as String),
    dueAt: Duration(microseconds: (json['due']! as num).toInt()),
    slotId: json['slot']! as String,
    presentation: (json['n']! as num).toInt(),
    returned: json['returned']! as bool,
  );
}

/// What an issued cue asked the rider to take in. Counted against the
/// hourly caps whether or not the rider tapped Done: a rider who eats
/// without tapping must still never be asked for more than the cap.
final class _Asked {
  _Asked(this.cueId, this.wall, this.carbsG, this.fluidMl);

  final String cueId;

  /// When the amount counts from: the moment the cue was shown, moved to
  /// the moment the rider confirmed it. A portion confirmed late was eaten
  /// late, and the hour it counts against starts then.
  Duration wall;
  final double carbsG;
  final double fluidMl;

  Map<String, Object?> toJson() => {
    'cue': cueId,
    'wall': wall.inMicroseconds,
    'c': carbsG,
    'f': fluidMl,
  };

  static _Asked fromJson(Map<String, Object?> json) => _Asked(
    json['cue']! as String,
    Duration(microseconds: (json['wall']! as num).toInt()),
    (json['c']! as num).toDouble(),
    (json['f']! as num).toDouble(),
  );
}

/// Something the rider logged by hand, outside a cue.
final class ManualIntake {
  const ManualIntake({
    this.carbsG = 0,
    this.fluidMl = 0,
    this.sodiumMg = 0,
    this.foodId,
    this.fromBottle = false,
    this.fromPocket = false,
  });

  final double carbsG;
  final double fluidMl;
  final double sodiumMg;
  final String? foodId;

  /// Whether the fluid came out of the rider's own bottles (as opposed to a
  /// drink bought and finished at a store).
  final bool fromBottle;

  /// Whether [foodId] is one portion of what the rider packed, taken out of
  /// their pocket (as opposed to something bought on the road). A pocket
  /// portion eaten by hand is no longer there for later cues to offer.
  final bool fromPocket;
}

/// What the ride screen shows. A snapshot; reading it changes nothing.
final class RideView {
  const RideView({
    required this.rideClock,
    required this.wall,
    required this.moving,
    required this.descentHold,
    required this.distanceKm,
    required this.tankFraction,
    required this.bottleFraction,
    required this.band,
    required this.heatIndexC,
    required this.heatKnown,
    required this.persistentHeatWarning,
    required this.activeCue,
    required this.catchUp,
    required this.carb,
    required this.fluid,
    required this.carbsLoggedG,
    required this.fluidLoggedMl,
    required this.carbsPlannedG,
    required this.fluidPlannedMl,
    required this.energy,
    required this.finished,
  });

  final Duration rideClock;
  final Duration wall;
  final bool moving;
  final bool descentHold;
  final double distanceKm;

  /// 0 to 1. A teaching picture, never shown as grams.
  final double tankFraction;

  /// 0 to 1, or null when bottles are not tracked.
  final double? bottleFraction;

  final HeatBand band;
  final double heatIndexC;

  /// False when there was no forecast and the engine is assuming a normal
  /// warm day.
  final bool heatKnown;

  /// [BLUEPRINT] Extreme danger: "A persistent warning stays on screen if
  /// the rider starts anyway."
  final bool persistentHeatWarning;

  final Cue? activeCue;
  final CatchUpCard? catchUp;
  final CarbPlan carb;
  final FluidPlan fluid;
  final double carbsLoggedG;
  final double fluidLoggedMl;
  final double carbsPlannedG;
  final double fluidPlannedMl;
  final EnergyRange energy;
  final bool finished;
}

/// What a finished ride hands to the review.
final class RideSummary {
  const RideSummary({
    required this.rideClock,
    required this.wall,
    required this.distanceKm,
    required this.workKJ,
    required this.carbGramsPerHour,
    required this.carbTargetG,
    required this.fluidTargetMl,
    required this.carbsG,
    required this.fluidMl,
    required this.sodiumMg,
    required this.cues,
    required this.intake,
    required this.ranDryAt,
    required this.peakBand,
    required this.symptomReports,
    required this.stalls,
  });

  final Duration rideClock;
  final Duration wall;
  final double distanceKm;
  final double workKJ;
  final int carbGramsPerHour;

  /// What the plan called for over the ride that was actually ridden.
  final double carbTargetG;
  final double fluidTargetMl;

  /// What the rider logged.
  final double carbsG;
  final double fluidMl;
  final double sodiumMg;

  final List<CueRecord> cues;
  final List<IntakeRecord> intake;

  /// Ride clock when the bottles first ran dry, or null if they never did.
  final Duration? ranDryAt;
  final HeatBand peakBand;
  final int symptomReports;

  /// How many times the phone suspended the app mid-ride.
  final int stalls;

  EnergyRange get energy => EnergyRange.fromWork(workKJ);
}

/// The live ride.
///
/// Deterministic: the same setup and the same sequence of calls always give
/// the same cues. It never reads a clock. Every call that advances time
/// takes the time as an argument ([RideTick.wall]); rider actions are
/// stamped with the time of the latest tick.
///
/// The app's job is to call [tick] about once a second with what the phone
/// measured, forward the rider's taps, and render what comes back.
final class RideEngine {
  RideEngine(this.setup) {
    _tankG = Energy.tankCapacityG(setup.riderMassKg);
    _bottleMl = setup.bottleCapacityMl;
    for (final item in setup.pantry) {
      _pantryLeft[item.id] = (_pantryLeft[item.id] ?? 0) + item.quantity;
    }
    _heatIndexC = _heatAt(Duration.zero);
    _band = Heat.band(_heatIndexC);
    _peakBand = _band;
    _fluid = Targets.fluid(sweat: setup.sweat, band: _band);
    _nextDrinkAt = _fluid.interval;
    _nextEatAt = setup.carb.interval;
    _nextShadeAt = Heat.shadeInterval(_band);
    _nextElectrolyteAt = Heat.electrolyteInterval(_band);
  }

  final RideSetup setup;

  // -- clocks and motion ---------------------------------------------------
  Duration _wall = Duration.zero;
  Duration _rideClock = Duration.zero;
  Duration _stationaryFor = Duration.zero;
  bool _moving = true;
  bool _descending = false;
  bool _finished = false;
  double _distanceM = 0;
  double _workKJ = 0;
  int _stalls = 0;

  // -- body model ----------------------------------------------------------
  late double _tankG;
  late double _bottleMl;
  double _carbsBurnedG = 0;
  Duration? _ranDryAt;

  // -- heat ----------------------------------------------------------------
  late double _heatIndexC;
  late HeatBand _band;
  late HeatBand _peakBand;
  late FluidPlan _fluid;
  int _symptomReports = 0;

  // -- schedule ------------------------------------------------------------
  late Duration _nextDrinkAt;
  late Duration _nextEatAt;
  Duration? _nextShadeAt;
  Duration? _nextElectrolyteAt;
  bool _electrolytesPending = false;
  bool _plainWaterNoted = false;
  bool _refillAsked = false;
  int _eatCuesIssued = 0;
  EatReason _pendingEatReason = EatReason.scheduled;
  final Set<int> _climbsHandled = {};

  // -- what was planned and what was logged ---------------------------------
  double _carbsPlannedG = 0;
  double _fluidPlannedMl = 0;
  double _carbsLoggedG = 0;
  double _fluidLoggedMl = 0;
  double _sodiumLoggedMg = 0;
  final Map<String, double> _pantryLeft = {};
  final List<IntakeRecord> _intake = [];
  final List<_Asked> _asked = [];

  // -- cues ----------------------------------------------------------------
  int _seq = 0;
  final Set<_Part> _due = {};
  final Map<_Part, _Return> _returning = {};
  final List<_Return> _returns = [];
  final List<CueRecord> _log = [];
  CueRecord? _active;

  /// For a merged cue that carries a returning part alongside a fresh one:
  /// which of its parts have already had their one return. (A cue that is
  /// all return says so in [Cue.returned].)
  final Map<String, Set<_Part>> _spentParts = {};
  Duration? _lastIssuedWall;
  int _eatMissStreak = 0;
  bool _missedWarned = false;

  // -- stops ---------------------------------------------------------------
  List<CatchUpItem>? _catchUp;
  bool _catchUpTriedThisStop = false;

  // =========================================================================
  // Public API
  // =========================================================================

  /// Advances the ride to [tick] and returns what happened.
  List<EngineEvent> tick(RideTick tick) {
    final events = <EngineEvent>[];
    if (_finished) return events;

    // Time never runs backwards, whatever the caller's clock does.
    final wall = tick.wall < _wall ? _wall : tick.wall;
    final dt = wall - _wall;
    _wall = wall;

    final stalled = dt > FuelConstants.stallGap;
    if (stalled) {
      _stalls++;
      _due.add(_Part.watchdog);
    }

    final speed = tick.speedMps;
    // A speed no bicycle reaches is a bad fix, not a ride: treated like no
    // fix at all, so it cannot drain the tank.
    final implausible =
        speed != null &&
        speed.isFinite &&
        speed > FuelConstants.maxPlausibleSpeedMps;
    final speedKnown =
        speed != null && speed.isFinite && !implausible && !stalled;
    // With no speed (no GPS fix, or a gap we slept through) the engine is a
    // timer: it assumes the rider kept riding, so cues are never silently
    // dropped because the phone lost its position.
    final moving = !speedKnown || speed >= FuelConstants.movingSpeedMps;
    final grade = tick.grade != null && tick.grade!.isFinite
        ? tick.grade!
        : 0.0;

    if (implausible && !stalled) {
      // A bad speed says nothing about the road. Holding a cue one tick too
      // long costs nothing; releasing it mid-descent is what the hold
      // prevents. So the hold stays as it was, and the grade still counts.
      _descending = _descending || grade <= FuelConstants.descentHoldGrade;
    } else {
      _descending =
          speedKnown &&
          moving &&
          (speed >= FuelConstants.descentHoldSpeedMps ||
              grade <= FuelConstants.descentHoldGrade);
    }

    if (moving) {
      if (!_moving) _endStop(events);
      _rideClock += dt;
      _advanceBody(
        dt,
        speed: speedKnown ? speed : null,
        grade: grade,
        distanceDeltaM: stalled ? null : tick.distanceDeltaM,
      );
    } else {
      _stationaryFor = _moving ? dt : _stationaryFor + dt;
    }
    _moving = moving;

    _updateHeat();
    _collectDue();
    _assumeDoneIfLeftAlone(events);
    if (!moving) _openCatchUpIfDue(events);
    _issue(events);
    return events;
  }

  /// The rider tapped Done, Later or Skip on [cueId]. A tap on anything but
  /// the cue currently showing is ignored: the moment has passed.
  ///
  /// Only eating and drinking cues can be put off or skipped. Later or Skip
  /// on a notice (heat, cool down, refill...) is ignored and the notice
  /// stays. Later on a cue that has already come back once counts as Skip:
  /// [BLUEPRINT] "A skipped cue returns once".
  List<EngineEvent> respond(String cueId, CueResponse response) {
    final events = <EngineEvent>[];
    final active = _active;
    if (_finished || active == null || active.cue.id != cueId) return events;
    final cue = active.cue;
    if (response != CueResponse.done && !cue.kind.isIntake) return events;
    final answer = response == CueResponse.later && cue.returned
        ? CueResponse.skip
        : response;
    _resolveActive(events, response: answer);
    return events;
  }

  /// The rider ate or drank something on their own.
  List<EngineEvent> logIntake(ManualIntake intake) {
    final events = <EngineEvent>[];
    if (_finished) return events;
    final foodId = intake.foodId;
    if (intake.fromPocket &&
        foodId != null &&
        intake.carbsG.isFinite &&
        intake.carbsG > 0) {
      _takeFromPantry(
        FoodSuggestion(
          foodId: foodId,
          portions: 1,
          carbsG: intake.carbsG,
          sodiumMg: intake.sodiumMg,
        ),
      );
    }
    _record(
      events,
      source: IntakeSource.manual,
      carbsG: intake.carbsG,
      fluidMl: intake.fluidMl,
      sodiumMg: intake.sodiumMg,
      foodId: intake.foodId,
      fromBottle: intake.fromBottle,
    );
    return events;
  }

  /// The rider refilled every bottle.
  List<EngineEvent> refillBottles() {
    final events = <EngineEvent>[];
    if (_finished || setup.bottleCapacityMl <= 0) return events;
    _applyRefill(events);
    final active = _active;
    if (active != null && active.cue.kind == CueKind.refill) {
      // The refill cue on screen has been answered by the refill itself.
      _active = null;
      _close(active, CueStatus.done, events);
    }
    return events;
  }

  /// The bottles are full again: the gauge, the refill reminders and the
  /// catch-up card's refill line all follow.
  void _applyRefill(List<EngineEvent> events) {
    if (setup.bottleCapacityMl <= 0) return;
    _bottleMl = setup.bottleCapacityMl;
    _refillAsked = false;
    _due.remove(_Part.refill);
    _returns.removeWhere((r) => r.part == _Part.refill);
    events.add(const BottlesRefilled());
    _removeCatchUp(CatchUpKind.refill, events);
  }

  /// The rider reported cramps or dizziness.
  /// [BLUEPRINT] a "stop and cool down" card. The blueprint lists it under
  /// the Danger band; FuelCue shows it in any band, because those symptoms
  /// mean stop whatever the forecast says.
  List<EngineEvent> reportSymptom() {
    final events = <EngineEvent>[];
    if (_finished) return events;
    _symptomReports++;
    _due.add(_Part.coolDown);
    _issue(events);
    return events;
  }

  /// The rider ticked one line of the catch-up card.
  List<EngineEvent> completeCatchUp(CatchUpKind kind) {
    final events = <EngineEvent>[];
    final items = _catchUp;
    if (_finished || items == null) return events;
    final index = items.indexWhere((i) => i.kind == kind);
    if (index < 0) return events;
    final item = items[index];

    switch (kind) {
      case CatchUpKind.refill:
        return refillBottles();
      case CatchUpKind.drink:
        _record(
          events,
          source: IntakeSource.catchUp,
          fluidMl: item.fluidMl,
          fromBottle: true,
        );
      case CatchUpKind.eat:
        _takeFromPantry(item.food);
        _record(
          events,
          source: IntakeSource.catchUp,
          carbsG: item.carbsG,
          sodiumMg: item.food?.sodiumMg ?? 0,
          foodId: item.food?.foodId,
        );
      case CatchUpKind.electrolytes:
        _electrolytesPending = false;
      case CatchUpKind.coolDown:
        break;
    }
    _removeCatchUp(kind, events);
    return events;
  }

  /// Ends the ride. Whatever cue was still showing is closed first, so the
  /// returned events may include a last [CueClosed] and [IntakeLogged].
  List<EngineEvent> finish() {
    final events = <EngineEvent>[];
    if (_finished) return events;
    if (_active != null) _resolveActive(events);
    if (_catchUp != null) {
      _catchUp = null;
      events.add(const CatchUpClosed());
    }
    _finished = true;
    return events;
  }

  /// The ride so far, in the shape the review wants. Usually read after
  /// [finish].
  RideSummary get summary => RideSummary(
    rideClock: _rideClock,
    wall: _wall,
    distanceKm: _distanceM / 1000,
    workKJ: _workKJ,
    carbGramsPerHour: setup.carb.gramsPerHour,
    carbTargetG: _carbsPlannedG,
    fluidTargetMl: _fluidPlannedMl,
    carbsG: _carbsLoggedG,
    fluidMl: _fluidLoggedMl,
    sodiumMg: _sodiumLoggedMg,
    cues: List.unmodifiable(_log),
    intake: List.unmodifiable(_intake),
    ranDryAt: _ranDryAt,
    peakBand: _peakBand,
    symptomReports: _symptomReports,
    stalls: _stalls,
  );

  RideView get view => RideView(
    rideClock: _rideClock,
    wall: _wall,
    moving: _moving,
    descentHold: _descending,
    distanceKm: _distanceM / 1000,
    tankFraction: (_tankG / Energy.tankCapacityG(setup.riderMassKg)).clamp(
      0.0,
      1.0,
    ),
    bottleFraction: setup.bottleCapacityMl <= 0
        ? null
        : (_bottleMl / setup.bottleCapacityMl).clamp(0.0, 1.0),
    band: _band,
    heatIndexC: _heatIndexC,
    heatKnown: setup.heat.isNotEmpty,
    persistentHeatWarning: _band >= HeatBand.extremeDanger,
    activeCue: _active?.cue,
    catchUp: _catchUp == null
        ? null
        : CatchUpCard(List.unmodifiable(_catchUp!)),
    carb: setup.carb,
    fluid: _fluid,
    carbsLoggedG: _carbsLoggedG,
    fluidLoggedMl: _fluidLoggedMl,
    carbsPlannedG: _carbsPlannedG,
    fluidPlannedMl: _fluidPlannedMl,
    energy: EnergyRange.fromWork(_workKJ),
    finished: _finished,
  );

  /// Every cue issued so far, with how it ended.
  List<CueRecord> get cueLog => List.unmodifiable(_log);

  // =========================================================================
  // Body model
  // =========================================================================

  void _advanceBody(
    Duration dt, {
    required double? speed,
    required double grade,
    required double? distanceDeltaM,
  }) {
    final seconds = dt.inMicroseconds / Duration.microsecondsPerSecond;
    if (seconds <= 0) return;

    final double watts;
    final double metres;
    if (speed == null) {
      watts = setup.plannedPowerW;
      metres = setup.plannedSpeedMps * seconds;
    } else {
      watts = Energy.powerW(
        speedMps: speed,
        grade: grade,
        systemMassKg: setup.systemMassKg,
      );
      metres =
          distanceDeltaM != null &&
              distanceDeltaM.isFinite &&
              distanceDeltaM >= 0
          ? distanceDeltaM
          : speed * seconds;
    }

    _distanceM += metres;
    final kJ = watts * seconds / 1000;
    _workKJ += kJ;
    final burned = Energy.carbsBurnedG(kJ, setup.intensity);
    _carbsBurnedG += burned;
    _tankG = math.max(0, _tankG - burned);
  }

  // =========================================================================
  // Heat
  // =========================================================================

  double _heatAt(Duration wall) =>
      Heat.indexAt(setup.heat, wall) ??
      FuelConstants.assumedHeatIndexWithoutForecastC;

  void _updateHeat() {
    _heatIndexC = _heatAt(_wall);
    final band = Heat.band(_heatIndexC);
    if (band == _band) return;

    final rose = band > _band;
    _band = band;
    if (band > _peakBand) _peakBand = band;
    _fluid = Targets.fluid(sweat: setup.sweat, band: band);

    // A hotter band may want sip checks sooner than the one already booked.
    final soonest = _rideClock + _fluid.interval;
    if (_nextDrinkAt > soonest) _nextDrinkAt = soonest;

    final shade = Heat.shadeInterval(band);
    if (shade == null) {
      _nextShadeAt = null;
    } else {
      final candidate = _rideClock + shade;
      final current = _nextShadeAt;
      _nextShadeAt = current == null || candidate < current
          ? candidate
          : current;
    }

    final electrolytes = Heat.electrolyteInterval(band);
    if (electrolytes == null) {
      _nextElectrolyteAt = null;
    } else {
      final candidate = _rideClock > electrolytes ? _rideClock : electrolytes;
      final current = _nextElectrolyteAt;
      _nextElectrolyteAt = current == null || candidate < current
          ? candidate
          : current;
    }

    if (rose && band >= HeatBand.danger) _due.add(_Part.heatWarning);
  }

  // =========================================================================
  // Scheduling: what has fallen due
  // =========================================================================

  /// Time the ride is expected to go on for, by whichever of the plan's
  /// clock and the plan's distance says longer. Null when the ride has run
  /// past both: at that point the engine no longer knows when it ends.
  Duration? _expectedRemaining() {
    var best = setup.plannedDuration - _rideClock;
    if (setup.plannedDistanceKm > 0 &&
        _distanceM > 0 &&
        _rideClock >= const Duration(minutes: 10)) {
      final averageMps = _distanceM / _rideClock.inSeconds;
      final leftM = setup.plannedDistanceKm * 1000 - _distanceM;
      if (averageMps > 0) {
        final byDistance = Duration(seconds: (leftM / averageMps).round());
        if (byDistance > best) best = byDistance;
      }
    }
    return best < -FuelConstants.overrunGrace ? null : best;
  }

  bool _endingWithin(Duration window) {
    final remaining = _expectedRemaining();
    return remaining != null && remaining < window;
  }

  void _collectDue() {
    // -- returns (Later / first Skip) ---------------------------------------
    final dueReturns = _returns.where((r) => _rideClock >= r.dueAt).toList();
    for (final ret in dueReturns) {
      _returns.remove(ret);
      if (_due.contains(ret.part)) {
        // A fresh instruction of the same kind is already waiting; the
        // returning one is absorbed by it.
        if (ret.part == _Part.eat) _eatSlotNotDone();
      } else {
        _due.add(ret.part);
        _returning[ret.part] = ret;
      }
    }

    // -- sip check ----------------------------------------------------------
    if (_rideClock >= _nextDrinkAt) {
      final nearEnd = _endingWithin(FuelConstants.noDrinkNearEnd);
      while (_rideClock >= _nextDrinkAt) {
        if (!nearEnd) _fluidPlannedMl += _fluid.mlPerCue;
        _nextDrinkAt += _fluid.interval;
      }
      if (!nearEnd) _addFresh(_Part.drink);
    }

    // -- eating -------------------------------------------------------------
    if (setup.carb.eats) {
      if (_rideClock >= _nextEatAt) {
        final nearEnd = _endingWithin(FuelConstants.noEatNearEnd);
        while (_rideClock >= _nextEatAt) {
          if (!nearEnd) _carbsPlannedG += setup.carb.gramsPerCue;
          _nextEatAt += setup.carb.interval;
        }
        if (!nearEnd) {
          _addFresh(_Part.eat);
          _pendingEatReason = EatReason.scheduled;
        }
      } else if (!_due.contains(_Part.eat) &&
          !_endingWithin(FuelConstants.noEatNearEnd)) {
        final early = _earlyEatReason();
        if (early != null) {
          // The next scheduled portion is brought forward, not added to:
          // its slot is consumed, and the rhythm carries on from the one
          // after, so an early cue never adds to the day's total.
          _carbsPlannedG += setup.carb.gramsPerCue;
          _nextEatAt += setup.carb.interval;
          _addFresh(_Part.eat);
          _pendingEatReason = early;
        }
      }
    }

    // -- electrolytes ride along with the next drink cue ---------------------
    final electrolytesAt = _nextElectrolyteAt;
    if (electrolytesAt != null && _rideClock >= electrolytesAt) {
      _electrolytesPending = true;
      final every = Heat.electrolyteInterval(_band)!;
      var next = electrolytesAt;
      while (_rideClock >= next) {
        next += every;
      }
      _nextElectrolyteAt = next;
    }

    // -- shade --------------------------------------------------------------
    final shadeAt = _nextShadeAt;
    if (shadeAt != null &&
        _rideClock >= shadeAt &&
        !_endingWithin(FuelConstants.noDrinkNearEnd)) {
      _due.add(_Part.shade);
      _nextShadeAt = _rideClock + Heat.shadeInterval(_band)!;
    }

    // -- long ride: plain water ---------------------------------------------
    if (!_plainWaterNoted &&
        _rideClock >= FuelConstants.plainWaterWarningAfter &&
        !_endingWithin(FuelConstants.noDrinkNearEnd)) {
      _plainWaterNoted = true;
      _due.add(_Part.plainWater);
    }

    // -- bottles nearly empty -----------------------------------------------
    if (setup.bottleCapacityMl > 0 &&
        !_refillAsked &&
        _bottleMl <= setup.bottleCapacityMl * FuelConstants.bottleLowFraction) {
      final remaining = _expectedRemaining();
      if (remaining == null ||
          remaining >= FuelConstants.refillWorthItRemaining) {
        _refillAsked = true;
        _due.add(_Part.refill);
      }
    }
  }

  /// A fresh scheduled instruction supersedes any copy of itself that was
  /// on its way back.
  void _addFresh(_Part part) {
    final absorbed =
        _returning.remove(part) != null || _returns.any((r) => r.part == part);
    _returns.removeWhere((r) => r.part == part);
    if (absorbed && part == _Part.eat) _eatSlotNotDone();
    _due.add(part);
  }

  /// Whether the next eating cue should fire now instead of on schedule.
  EatReason? _earlyEatReason() {
    final untilNext = _nextEatAt - _rideClock;
    // Only the very next portion can be pulled forward. Once it has been,
    // the following one is more than an interval away, which stops a low
    // tank from firing cue after cue.
    if (untilNext > setup.carb.interval) return null;

    // A climb starts within 2 km and the next portion would land on it:
    // eat now while the road is still flat.
    final route = setup.route;
    if (route != null) {
      final km = _distanceM / 1000;
      for (var i = 0; i < route.climbs.length; i++) {
        if (_climbsHandled.contains(i)) continue;
        final ahead = route.climbs[i].startKm - km;
        if (ahead <= 0) {
          _climbsHandled.add(i);
        } else if (ahead <= FuelConstants.climbAheadKm) {
          _climbsHandled.add(i);
          if (untilNext <= FuelConstants.climbPullForward &&
              _hasCarbRoom(setup.carb.gramsPerCue)) {
            return EatReason.climbAhead;
          }
        }
      }
    }

    // The tank is projected to drop below its floor before the next
    // scheduled portion.
    if (untilNext > FuelConstants.nagFloor &&
        _rideClock >= const Duration(minutes: 10)) {
      final burnPerSecond = _carbsBurnedG / _rideClock.inSeconds;
      final projected =
          _tankG - burnPerSecond * FuelConstants.tankProjection.inSeconds;
      final floor =
          Energy.tankCapacityG(setup.riderMassKg) *
          FuelConstants.tankFloorFraction;
      if (projected < floor && _hasCarbRoom(setup.carb.gramsPerCue)) {
        return EatReason.tankLow;
      }
    }
    return null;
  }

  // =========================================================================
  // Caps
  // =========================================================================

  /// Carbohydrate and fluid already asked for or logged in the last hour.
  ({double carbsG, double fluidMl}) _lastHour() {
    final since = _wall - const Duration(hours: 1);
    var carbs = 0.0;
    var fluid = 0.0;
    final showing = _active?.cue.id;
    for (final asked in _asked) {
      // The cue on screen always counts, however long it has been there:
      // the rider can still confirm it now.
      if (asked.wall > since || asked.cueId == showing) {
        carbs += asked.carbsG;
        fluid += asked.fluidMl;
      }
    }
    for (final record in _intake) {
      // Cue intake is already counted above, as what the cue asked for.
      if (record.source != IntakeSource.cue && record.wall > since) {
        carbs += record.carbsG;
        fluid += record.fluidMl;
      }
    }
    return (carbsG: carbs, fluidMl: fluid);
  }

  CappedAmounts _cap({required double carbsG, required double fluidMl}) {
    final already = _lastHour();
    return SafetyCaps.limit(
      carbsG: carbsG,
      fluidMl: fluidMl,
      highCarb: setup.carb.highCarb,
      carbsAlreadyG: already.carbsG,
      fluidAlreadyMl: already.fluidMl,
      sweatLPerH: _fluid.sweat.litresPerHour,
    );
  }

  bool _hasCarbRoom(double grams) =>
      _cap(carbsG: grams, fluidMl: 0).carbsG >= FuelConstants.minCarbCueG;

  // =========================================================================
  // Issuing
  // =========================================================================

  void _issue(List<EngineEvent> events) {
    if (_due.isEmpty) return;

    final urgent =
        _due.contains(_Part.coolDown) || _due.contains(_Part.heatWarning);
    var held = const <_Part>{};
    if (!urgent) {
      // At a stop the catch-up card is doing the talking, but only for what
      // it actually says. Anything the card does not carry is still said.
      final card = _catchUp;
      if (card != null) {
        held = {
          for (final part in _due)
            if (_cardCarries(card, part)) part,
        };
        if (held.length == _due.length) return;
      }
      // [BLUEPRINT] Hold cues on descents.
      if (_descending) return;
      // [BLUEPRINT] No more than one cue every 5 minutes.
      final last = _lastIssuedWall;
      if (last != null && _wall - last < FuelConstants.nagFloor) return;
    }

    _due.removeAll(held);
    final cue = _build();
    _due.addAll(held);
    if (cue == null) return;

    // [BLUEPRINT] One cue at a time: whatever was showing is closed first.
    final showing = _active;
    if (showing != null) {
      if (cue.urgent && _stillOpen(showing.cue)) {
        // An urgent cue cut in seconds after an eating or drinking cue
        // appeared. The rider has had no real chance to answer it, so it is
        // neither eaten nor missed: it comes back after the urgent one.
        _active = null;
        _close(showing, CueStatus.later, events);
        _forgetAsked(showing.cue.id);
        _sendBack(showing.cue, after: Duration.zero, why: _Away.interrupted);
        _spentParts.remove(showing.cue.id);
      } else {
        _resolveActive(events);
      }
    }

    final record = CueRecord(cue);
    _log.add(record);
    _active = record;
    _lastIssuedWall = _wall;
    if (cue.kind.isIntake) {
      _asked.add(_Asked(cue.id, _wall, cue.carbsG, cue.fluidMl));
    }
    if (cue.kind.hasEat) _eatCuesIssued++;
    events.add(CueIssued(cue));
  }

  /// Whether [cue] is an eating or drinking cue the rider could still be
  /// about to answer: in tap mode until it is replaced, otherwise until it
  /// would be assumed done.
  bool _stillOpen(Cue cue) =>
      cue.kind.isIntake &&
      (setup.confirmation == CueConfirmation.tapRequired ||
          _wall - cue.wall < FuelConstants.assumeDoneAfter);

  /// Turns the highest-priority due parts into one cue, or returns null if
  /// nothing that is due is worth saying any more.
  Cue? _build() {
    if (_due.remove(_Part.coolDown)) {
      return _cue(CueKind.coolDown, CuePriority.heat, urgent: true);
    }
    if (_due.remove(_Part.heatWarning)) {
      return _cue(CueKind.heatWarning, CuePriority.heat, urgent: true);
    }
    if (_band >= HeatBand.danger && _due.remove(_Part.shade)) {
      return _cue(CueKind.shadeStop, CuePriority.heat);
    }
    if (_due.remove(_Part.refill)) {
      return _cue(CueKind.refill, CuePriority.drink);
    }

    if (_due.contains(_Part.drink) || _due.contains(_Part.eat)) {
      final cue = _buildIntake();
      if (cue != null) return cue;
    }

    if (_due.remove(_Part.missedMeals)) {
      return _cue(CueKind.missedMeals, CuePriority.eat);
    }
    if (_due.remove(_Part.shade)) {
      return _cue(CueKind.shadeStop, CuePriority.info);
    }
    if (_due.remove(_Part.plainWater)) {
      return _cue(CueKind.plainWater, CuePriority.info);
    }
    if (_due.remove(_Part.watchdog)) {
      return _cue(CueKind.watchdog, CuePriority.info);
    }
    return null;
  }

  /// [BLUEPRINT] Cues due together merge into one ("Drink and eat").
  Cue? _buildIntake() {
    final wantDrink = _due.remove(_Part.drink);
    final wantEat = _due.remove(_Part.eat);
    final drinkReturn = wantDrink ? _returning.remove(_Part.drink) : null;
    final eatReturn = wantEat ? _returning.remove(_Part.eat) : null;

    var fluid = 0.0;
    var carbs = 0.0;
    var bottleEmpty = false;

    if (wantDrink) {
      final behind = _fluidPlannedMl - _fluidLoggedMl;
      if (behind >= FuelConstants.minFluidCueMl) {
        fluid = math.min(_fluid.mlPerCue, behind);
      }
      if (fluid > 0 && setup.bottleCapacityMl > 0 && _bottleMl <= 0) {
        // Telling a rider to drink from an empty bottle helps nobody.
        bottleEmpty = true;
        fluid = 0;
      }
    }
    if (wantEat) {
      final behind = _carbsPlannedG - _carbsLoggedG;
      final want = math.min(
        behind,
        setup.carb.gramsPerCue * FuelConstants.eatCatchUpFactor,
      );
      if (want >= FuelConstants.minCarbCueG) carbs = want;
    }

    if (bottleEmpty) {
      // Refill outranks eating; the eating part waits for the next turn.
      if (wantEat && carbs > 0) {
        _due.add(_Part.eat);
        if (eatReturn != null) _returning[_Part.eat] = eatReturn;
      }
      return _cue(CueKind.refill, CuePriority.drink, bottleEmpty: true);
    }

    // The caps are the last thing that touches the amounts.
    final carbsOwed = carbs > 0;
    final capped = _cap(carbsG: carbs, fluidMl: fluid);
    fluid = capped.fluidMl >= FuelConstants.minFluidCueMl ? capped.fluidMl : 0;
    carbs = capped.carbsG >= FuelConstants.minCarbCueG ? capped.carbsG : 0;

    FoodSuggestion? food;
    if (carbs > 0) {
      final room = _cap(carbsG: 1e6, fluidMl: 0).carbsG;
      food = _suggest(carbs, room);
      if (food != null) carbs = food.carbsG;
    }

    // A returning eating part that is not in this cue has ended here, the
    // same way whether it was due alone or beside a sip check. It ended
    // not done only if it was still owed and the cap left no room for it;
    // one dropped because the rider has eaten since (by hand, say) was not
    // missed. A part that is in the cue is decided by how the cue ends.
    if (eatReturn != null && carbs <= 0 && carbsOwed) _eatSlotNotDone();

    if (fluid <= 0 && carbs <= 0) return null;

    final kind = fluid > 0 && carbs > 0
        ? CueKind.drinkAndEat
        : (fluid > 0 ? CueKind.drink : CueKind.eat);

    // A cue keeps its slot only when it is exactly the instruction that was
    // sent away, coming back on its own.
    final _Return? origin;
    if (kind == CueKind.drink) {
      origin = drinkReturn;
    } else if (kind == CueKind.eat) {
      origin = eatReturn;
    } else if (drinkReturn != null &&
        eatReturn != null &&
        drinkReturn.slotId == eatReturn.slotId) {
      // Both parts of one cue, back together. It is a last call only if
      // both parts are; otherwise the spent part is remembered below.
      origin = drinkReturn.returned ? eatReturn : drinkReturn;
    } else {
      origin = null;
    }
    final withElectrolytes = fluid > 0 && _electrolytesPending;
    if (withElectrolytes) _electrolytesPending = false;

    EatReason? reason;
    if (carbs > 0) {
      reason = eatReturn != null
          ? EatReason.scheduled
          : (_pendingEatReason == EatReason.scheduled && _eatCuesIssued == 0
                ? EatReason.first
                : _pendingEatReason);
    }

    final cue = _cue(
      kind,
      kind == CueKind.eat ? CuePriority.eat : CuePriority.drink,
      fluidMl: fluid,
      sips: fluid > 0
          ? (fluid / FuelConstants.mlPerBigSip).round().clamp(1, 6)
          : 0,
      carbsG: carbs,
      food: food,
      eatReason: reason,
      withElectrolytes: withElectrolytes,
      origin: origin,
    );
    // A merged cue can carry a part that has already had its one return
    // beside a fresh one (or one only put off). Remember which, so a skip
    // ends only that part. (Whatever _build returns is issued, so the id is
    // the shown cue's.)
    if (!cue.returned) {
      final spent = {
        if (fluid > 0 && (drinkReturn?.returned ?? false)) _Part.drink,
        if (carbs > 0 && (eatReturn?.returned ?? false)) _Part.eat,
      };
      if (spent.isNotEmpty) _spentParts[cue.id] = spent;
    }
    return cue;
  }

  /// Picks the packed food whose half-portions come closest to [wantG]
  /// without going over [roomG]. Null when nothing packed fits; the cue then
  /// asks for grams.
  ///
  /// With [besideShowingCue] the food the cue on screen already names is
  /// treated as spoken for, so the catch-up card never offers the same last
  /// half banana a second time.
  FoodSuggestion? _suggest(
    double wantG,
    double roomG, {
    bool besideShowingCue = false,
  }) {
    final spokenFor = besideShowingCue ? _active?.cue.food : null;
    FoodSuggestion? best;
    var bestGap = double.infinity;
    for (final item in setup.pantry) {
      if (item.isDrink || item.carbsPerPortionG <= 0) continue;
      var left = _pantryLeft[item.id] ?? 0;
      if (spokenFor != null && spokenFor.foodId == item.id) {
        left -= spokenFor.portions;
      }
      if (left < 0.5) continue;

      var portions = (wantG / item.carbsPerPortionG * 2).round() / 2;
      if (portions < 0.5) portions = 0.5;
      if (portions > left) portions = (left * 2).floor() / 2;
      while (portions >= 0.5 && portions * item.carbsPerPortionG > roomG) {
        portions -= 0.5;
      }
      if (portions < 0.5) continue;

      final carbs = portions * item.carbsPerPortionG;
      final gap = (carbs - wantG).abs();
      if (gap < bestGap) {
        bestGap = gap;
        best = FoodSuggestion(
          foodId: item.id,
          portions: portions,
          carbsG: carbs,
          sodiumMg: portions * item.sodiumPerPortionMg,
        );
      }
    }
    return best;
  }

  Cue _cue(
    CueKind kind,
    CuePriority priority, {
    bool urgent = false,
    double fluidMl = 0,
    int sips = 0,
    double carbsG = 0,
    FoodSuggestion? food,
    EatReason? eatReason,
    bool withElectrolytes = false,
    bool bottleEmpty = false,
    _Return? origin,
  }) {
    final id = 'c${++_seq}';
    return Cue(
      id: id,
      slotId: origin?.slotId ?? id,
      presentation: origin?.presentation ?? 1,
      returned: origin?.returned ?? false,
      kind: kind,
      priority: priority,
      urgent: urgent,
      rideClock: _rideClock,
      wall: _wall,
      fluidMl: fluidMl,
      sips: sips,
      carbsG: carbsG,
      food: food,
      eatReason: eatReason,
      withElectrolytes: withElectrolytes,
      bottleEmpty: bottleEmpty,
      remainingKm: kind == CueKind.refill
          ? math.max(0, setup.plannedDistanceKm - _distanceM / 1000)
          : null,
      band: priority == CuePriority.heat ? _band : null,
    );
  }

  // =========================================================================
  // Closing cues
  // =========================================================================

  /// In "assume done" mode an untouched cue counts as done after a short
  /// wait, so the gauges keep up with a rider whose phone is in a pocket.
  void _assumeDoneIfLeftAlone(List<EngineEvent> events) {
    final active = _active;
    if (active == null) return;
    if (setup.confirmation != CueConfirmation.assumeDone) return;
    if (_wall - active.cue.wall >= FuelConstants.assumeDoneAfter) {
      _resolveActive(events);
    }
  }

  /// Closes the cue on screen. With no [response] nobody answered: it was
  /// replaced by the next cue, timed out, or the ride ended.
  void _resolveActive(List<EngineEvent> events, {CueResponse? response}) {
    final record = _active!;
    _active = null;
    final cue = record.cue;

    if (response == null) {
      if (!cue.kind.isIntake) {
        // A notice that has been on screen has been delivered.
        _close(record, CueStatus.done, events, assumed: true);
      } else if (setup.confirmation == CueConfirmation.assumeDone) {
        _complete(record, events, assumed: true);
      } else {
        _close(record, CueStatus.missed, events);
        if (cue.kind.hasEat) _eatSlotNotDone();
      }
      return;
    }

    switch (response) {
      case CueResponse.done:
        if (cue.kind.isIntake) {
          _complete(record, events, assumed: false);
        } else {
          _close(record, CueStatus.done, events);
        }
      case CueResponse.later:
        _close(record, CueStatus.later, events);
        _forgetAsked(cue.id);
        _sendBack(cue, after: FuelConstants.cueReturnAfter, why: _Away.later);
      case CueResponse.skip:
        _close(record, CueStatus.skipped, events);
        _forgetAsked(cue.id);
        // [BLUEPRINT] A skipped cue returns once, then becomes a note in
        // the review.
        _sendBack(cue, after: FuelConstants.cueReturnAfter, why: _Away.skipped);
    }
    if (cue.kind == CueKind.refill &&
        cue.bottleEmpty &&
        response == CueResponse.done) {
      // "Stop and refill before you ride on" answered Done: the rider
      // stopped and refilled. Done on "refill at the next store" is only a
      // got-it; the Refilled button records that refill when it happens.
      _applyRefill(events);
    }
    _spentParts.remove(cue.id);
  }

  /// Whether [part] of [cue] has already had its one return.
  bool _partReturned(Cue cue, _Part part) =>
      cue.returned || (_spentParts[cue.id]?.contains(part) ?? false);

  void _close(
    CueRecord record,
    CueStatus status,
    List<EngineEvent> events, {
    bool assumed = false,
  }) {
    record.status = status;
    record.assumed = assumed;
    events.add(CueClosed(record.cue, status, assumed: assumed));
  }

  void _complete(
    CueRecord record,
    List<EngineEvent> events, {
    required bool assumed,
  }) {
    final cue = record.cue;
    _close(record, CueStatus.done, events, assumed: assumed);
    for (final asked in _asked) {
      if (asked.cueId == cue.id) asked.wall = _wall;
    }
    if (cue.fluidMl > 0) {
      _record(
        events,
        source: IntakeSource.cue,
        fluidMl: cue.fluidMl,
        fromBottle: true,
        cueId: cue.id,
      );
    }
    if (cue.carbsG > 0) {
      _takeFromPantry(cue.food);
      _record(
        events,
        source: IntakeSource.cue,
        carbsG: cue.carbsG,
        sodiumMg: cue.food?.sodiumMg ?? 0,
        foodId: cue.food?.foodId,
        cueId: cue.id,
      );
    }
  }

  /// Sends the parts of an eating or drinking cue back to be shown again
  /// [after] from now (the moment of the tap).
  ///
  /// After Later or Skip, a part that has already had its one return ends
  /// here instead (Later on a returned cue is a skip); any other part comes
  /// back, and a skipped one comes back marked as its one return. A cue put
  /// off by an urgent cue comes back exactly as it was.
  ///
  /// An electrolyte line the cue carried was not done either: it is owed
  /// again, so it rides along with the returning drink, or with the next
  /// sip check or the catch-up card at a stop, whichever comes first.
  void _sendBack(Cue cue, {required Duration after, required _Away why}) {
    final dueAt = _rideClock + after;
    if (cue.withElectrolytes) _electrolytesPending = true;
    void send(_Part part) {
      final alreadyBack = _partReturned(cue, part);
      if (alreadyBack && why != _Away.interrupted) {
        if (part == _Part.eat) _eatSlotNotDone();
        return;
      }
      _returns.add(
        _Return(
          part: part,
          dueAt: dueAt,
          slotId: cue.slotId,
          presentation: cue.presentation + 1,
          returned: alreadyBack || why == _Away.skipped,
        ),
      );
    }

    if (cue.kind.hasDrink) send(_Part.drink);
    if (cue.kind.hasEat) send(_Part.eat);
  }

  void _forgetAsked(String cueId) =>
      _asked.removeWhere((a) => a.cueId == cueId);

  /// One eating instruction has ended without being done.
  void _eatSlotNotDone() {
    _eatMissStreak++;
    if (_eatMissStreak >= FuelConstants.missedMealsWarnAt && !_missedWarned) {
      _missedWarned = true;
      _due.add(_Part.missedMeals);
    }
  }

  // =========================================================================
  // Intake
  // =========================================================================

  void _record(
    List<EngineEvent> events, {
    required IntakeSource source,
    double carbsG = 0,
    double fluidMl = 0,
    double sodiumMg = 0,
    String? foodId,
    String? cueId,
    bool fromBottle = false,
  }) {
    double clean(double v) => v.isFinite && v > 0 ? v : 0;
    final carbs = clean(carbsG);
    final fluid = clean(fluidMl);
    final sodium = clean(sodiumMg);
    if (carbs <= 0 && fluid <= 0 && sodium <= 0) return;

    _carbsLoggedG += carbs;
    _fluidLoggedMl += fluid;
    _sodiumLoggedMg += sodium;
    if (carbs > 0) {
      // Eating by any route (a cue, the catch-up card, a manual log) ends a
      // run of missed meals.
      _eatMissStreak = 0;
      _missedWarned = false;
      _due.remove(_Part.missedMeals);
    }
    _tankG = math.min(Energy.tankCapacityG(setup.riderMassKg), _tankG + carbs);
    if (fromBottle && fluid > 0 && setup.bottleCapacityMl > 0) {
      _bottleMl = math.max(0, _bottleMl - fluid);
      if (_bottleMl <= 0) _ranDryAt ??= _rideClock;
    }

    final record = IntakeRecord(
      wall: _wall,
      rideClock: _rideClock,
      source: source,
      carbsG: carbs,
      fluidMl: fluid,
      sodiumMg: sodium,
      foodId: foodId,
      cueId: cueId,
    );
    _intake.add(record);
    events.add(IntakeLogged(record));
  }

  void _takeFromPantry(FoodSuggestion? food) {
    if (food == null) return;
    final left = _pantryLeft[food.foodId];
    if (left == null) return;
    _pantryLeft[food.foodId] = math.max(0, left - food.portions);
  }

  // =========================================================================
  // Stops
  // =========================================================================

  /// [BLUEPRINT] After 30 seconds stationary, a catch-up card shows what to
  /// do at this stop: refill, eat, cool down.
  void _openCatchUpIfDue(List<EngineEvent> events) {
    if (_catchUpTriedThisStop) return;
    if (_stationaryFor < FuelConstants.catchUpAfter) return;
    _catchUpTriedThisStop = true;

    final items = <CatchUpItem>[];

    if (setup.bottleCapacityMl > 0 &&
        _bottleMl <
            setup.bottleCapacityMl * FuelConstants.bottleRefillAtStopFraction) {
      items.add(const CatchUpItem(CatchUpKind.refill));
    }

    // The cue on screen is still there to be confirmed, so the card only
    // asks for what that cue does not already cover.
    final showing = _active?.cue;
    final fluidBehind =
        _fluidPlannedMl - _fluidLoggedMl - (showing?.fluidMl ?? 0);
    final carbsBehind = _carbsPlannedG - _carbsLoggedG - (showing?.carbsG ?? 0);
    final capped = _cap(
      carbsG: carbsBehind >= FuelConstants.catchUpMinCarbsG
          ? math.min(
              carbsBehind,
              setup.carb.gramsPerCue * FuelConstants.eatCatchUpFactor,
            )
          : 0,
      fluidMl: fluidBehind >= FuelConstants.catchUpMinFluidMl
          ? math.min(fluidBehind, FuelConstants.catchUpMaxFluidMl)
          : 0,
    );

    if (capped.fluidMl >= FuelConstants.minFluidCueMl) {
      items.add(
        CatchUpItem(
          CatchUpKind.drink,
          fluidMl: capped.fluidMl,
          sips: (capped.fluidMl / FuelConstants.mlPerBigSip).round().clamp(
            1,
            8,
          ),
        ),
      );
    }
    if (capped.carbsG >= FuelConstants.minCarbCueG) {
      final room = _cap(carbsG: 1e6, fluidMl: 0).carbsG;
      final food = _suggest(capped.carbsG, room, besideShowingCue: true);
      items.add(
        CatchUpItem(
          CatchUpKind.eat,
          carbsG: food?.carbsG ?? capped.carbsG,
          food: food,
        ),
      );
    }
    if (_electrolytesPending) {
      items.add(const CatchUpItem(CatchUpKind.electrolytes));
    }
    if (_band >= HeatBand.extremeCaution) {
      items.add(const CatchUpItem(CatchUpKind.coolDown));
    }

    if (items.isEmpty) return;
    _catchUp = items;
    events.add(CatchUpOpened(CatchUpCard(List.unmodifiable(items))));
  }

  /// Whether the open card already tells the rider what [part] would say,
  /// so the cue can wait until the stop is over. A shade stop is the stop
  /// the rider is already making. With the bottles empty a sip check would
  /// only say "refill", which the card's refill line already says.
  bool _cardCarries(List<CatchUpItem> card, _Part part) {
    bool has(CatchUpKind kind) => card.any((i) => i.kind == kind);
    return switch (part) {
      _Part.drink =>
        has(CatchUpKind.drink) ||
            (has(CatchUpKind.refill) &&
                setup.bottleCapacityMl > 0 &&
                _bottleMl <= 0),
      _Part.eat => has(CatchUpKind.eat),
      _Part.refill => has(CatchUpKind.refill),
      _Part.shade => true,
      _Part.coolDown ||
      _Part.heatWarning ||
      _Part.missedMeals ||
      _Part.plainWater ||
      _Part.watchdog => false,
    };
  }

  void _removeCatchUp(CatchUpKind kind, List<EngineEvent> events) {
    final items = _catchUp;
    if (items == null) return;
    items.removeWhere((i) => i.kind == kind);
    if (items.isEmpty) {
      _catchUp = null;
      events.add(const CatchUpClosed());
    }
  }

  void _endStop(List<EngineEvent> events) {
    if (_stationaryFor >= FuelConstants.shadeStopCountsAfter) {
      // A real stop has just done the job of the next shade stop.
      final shade = Heat.shadeInterval(_band);
      if (shade != null) _nextShadeAt = _rideClock + shade;
      _due.remove(_Part.shade);
    }
    _stationaryFor = Duration.zero;
    _catchUpTriedThisStop = false;
    if (_catchUp != null) {
      _catchUp = null;
      events.add(const CatchUpClosed());
    }
  }

  // =========================================================================
  // Snapshot: surviving the phone killing the app mid-ride
  // =========================================================================

  /// Everything needed to carry on from exactly here. JSON-safe.
  Map<String, Object?> toJson() => {
    'v': 1,
    'wall': _wall.inMicroseconds,
    'ride': _rideClock.inMicroseconds,
    'still': _stationaryFor.inMicroseconds,
    'moving': _moving,
    'descending': _descending,
    'finished': _finished,
    'dist': _distanceM,
    'work': _workKJ,
    'stalls': _stalls,
    'tank': _tankG,
    'bottle': _bottleMl,
    'burned': _carbsBurnedG,
    'dry': _ranDryAt?.inMicroseconds,
    'hi': _heatIndexC,
    'band': _band.index,
    'peak': _peakBand.index,
    'symptoms': _symptomReports,
    'nextDrink': _nextDrinkAt.inMicroseconds,
    'nextEat': _nextEatAt.inMicroseconds,
    'nextShade': _nextShadeAt?.inMicroseconds,
    'nextElec': _nextElectrolyteAt?.inMicroseconds,
    'elecPending': _electrolytesPending,
    'plainWater': _plainWaterNoted,
    'refillAsked': _refillAsked,
    'eatIssued': _eatCuesIssued,
    'eatReason': _pendingEatReason.name,
    'climbs': _climbsHandled.toList()..sort(),
    'carbsPlanned': _carbsPlannedG,
    'fluidPlanned': _fluidPlannedMl,
    'carbs': _carbsLoggedG,
    'fluid': _fluidLoggedMl,
    'sodium': _sodiumLoggedMg,
    'pantry': Map<String, Object?>.of(_pantryLeft),
    'intake': [for (final r in _intake) r.toJson()],
    'asked': [for (final a in _asked) a.toJson()],
    'seq': _seq,
    'due': [for (final p in _due) p.name],
    'returning': {
      for (final e in _returning.entries) e.key.name: e.value.toJson(),
    },
    'returns': [for (final r in _returns) r.toJson()],
    'log': [for (final r in _log) r.toJson()],
    'active': _active?.cue.id,
    'spent': {
      for (final e in _spentParts.entries)
        e.key: [for (final p in e.value) p.name],
    },
    'lastIssued': _lastIssuedWall?.inMicroseconds,
    'missStreak': _eatMissStreak,
    'missWarned': _missedWarned,
    'catchUp': _catchUp == null
        ? null
        : [for (final i in _catchUp!) i.toJson()],
    'catchUpTried': _catchUpTriedThisStop,
  };

  /// Rebuilds an engine from [toJson]'s output and the same [setup].
  factory RideEngine.restore(RideSetup setup, Map<String, Object?> json) {
    Duration us(String key) =>
        Duration(microseconds: (json[key]! as num).toInt());
    Duration? usOrNull(String key) => json[key] == null ? null : us(key);
    double d(String key) => (json[key]! as num).toDouble();
    int i(String key) => (json[key]! as num).toInt();
    Map<String, Object?> map(Object? o) => (o! as Map).cast<String, Object?>();

    final engine = RideEngine(setup);
    engine
      .._wall = us('wall')
      .._rideClock = us('ride')
      .._stationaryFor = us('still')
      .._moving = json['moving']! as bool
      .._descending = json['descending']! as bool
      .._finished = json['finished']! as bool
      .._distanceM = d('dist')
      .._workKJ = d('work')
      .._stalls = i('stalls')
      .._tankG = d('tank')
      .._bottleMl = d('bottle')
      .._carbsBurnedG = d('burned')
      .._ranDryAt = usOrNull('dry')
      .._heatIndexC = d('hi')
      .._band = HeatBand.values[i('band')]
      .._peakBand = HeatBand.values[i('peak')]
      .._symptomReports = i('symptoms')
      .._nextDrinkAt = us('nextDrink')
      .._nextEatAt = us('nextEat')
      .._nextShadeAt = usOrNull('nextShade')
      .._nextElectrolyteAt = usOrNull('nextElec')
      .._electrolytesPending = json['elecPending']! as bool
      .._plainWaterNoted = json['plainWater']! as bool
      .._refillAsked = json['refillAsked']! as bool
      .._eatCuesIssued = i('eatIssued')
      .._pendingEatReason = EatReason.values.byName(
        json['eatReason']! as String,
      )
      .._carbsPlannedG = d('carbsPlanned')
      .._fluidPlannedMl = d('fluidPlanned')
      .._carbsLoggedG = d('carbs')
      .._fluidLoggedMl = d('fluid')
      .._sodiumLoggedMg = d('sodium')
      .._seq = i('seq')
      .._lastIssuedWall = usOrNull('lastIssued')
      .._eatMissStreak = i('missStreak')
      .._missedWarned = json['missWarned']! as bool
      .._catchUpTriedThisStop = json['catchUpTried']! as bool;

    engine._fluid = Targets.fluid(sweat: setup.sweat, band: engine._band);
    engine._climbsHandled
      ..clear()
      ..addAll((json['climbs']! as List).map((e) => (e as num).toInt()));
    engine._pantryLeft
      ..clear()
      ..addAll(
        map(json['pantry']).map((k, v) => MapEntry(k, (v! as num).toDouble())),
      );
    engine._intake.addAll(
      (json['intake']! as List).map((e) => IntakeRecord.fromJson(map(e))),
    );
    engine._asked.addAll(
      (json['asked']! as List).map((e) => _Asked.fromJson(map(e))),
    );
    engine._due.addAll(
      (json['due']! as List).map((e) => _Part.values.byName(e as String)),
    );
    map(json['returning']).forEach((key, value) {
      engine._returning[_Part.values.byName(key)] = _Return.fromJson(
        map(value),
      );
    });
    engine._returns.addAll(
      (json['returns']! as List).map((e) => _Return.fromJson(map(e))),
    );
    engine._log.addAll(
      (json['log']! as List).map((e) => CueRecord.fromJson(map(e))),
    );
    // Absent in snapshots written before per-part returns were tracked.
    final spent = json['spent'] as Map?;
    if (spent != null) {
      spent.forEach((key, value) {
        engine._spentParts[key as String] = {
          for (final p in value as List) _Part.values.byName(p as String),
        };
      });
    }
    final activeId = json['active'] as String?;
    if (activeId != null) {
      for (final record in engine._log) {
        if (record.cue.id == activeId) engine._active = record;
      }
    }
    final catchUp = json['catchUp'] as List?;
    if (catchUp != null) {
      engine._catchUp = [
        for (final item in catchUp) CatchUpItem.fromJson(map(item)),
      ];
    }
    return engine;
  }
}
