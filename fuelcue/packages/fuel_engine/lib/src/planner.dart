import 'dart:math' as math;

import 'constants.dart';
import 'cue.dart';
import 'energy.dart';
import 'heat.dart';
import 'ride_engine.dart';
import 'ride_setup.dart';
import 'route_profile.dart';
import 'sweat.dart';
import 'targets.dart';

/// What the rider typed into the planner, plus what the app knows about
/// them and the weather.
final class PlanInput {
  const PlanInput({
    required this.riderMassKg,
    required this.distanceKm,
    required this.climbM,
    required this.plannedDuration,
    required this.intensity,
    required this.bottles,
    required this.bottleMl,
    this.bikeAndKitKg = FuelConstants.defaultBikeAndKitKg,
    this.highCarbEnabled = false,
    this.packed = const [],
    this.sweatTests = const [],
    this.heat = const [],
    this.route,
    this.confirmation = CueConfirmation.assumeDone,
    this.defaultFoods = const [],
  });

  final double riderMassKg;
  final double bikeAndKitKg;
  final bool highCarbEnabled;
  final double distanceKm;
  final double climbM;
  final Duration plannedDuration;

  /// The rider's own word for the effort.
  final Intensity intensity;
  final int bottles;
  final double bottleMl;
  final List<PackedFood> packed;

  /// Oldest first.
  final List<SweatTest> sweatTests;

  /// Forecast heat index as offsets from the planned start. Points before
  /// the start (negative offsets) let the planner suggest leaving earlier.
  final List<HeatPoint> heat;
  final RouteProfile? route;
  final CueConfirmation confirmation;

  /// Everyday foods to suggest when the rider has not packed enough, best
  /// first (the app passes Baon foods such as banana and suman). Their
  /// [PackedFood.quantity] is ignored.
  final List<PackedFood> defaultFoods;
}

enum BriefWarning {
  /// No weather was fetched; normal warm-day targets are assumed.
  noForecast,

  /// Danger band at some point in the ride.
  heatDanger,

  /// Extreme danger band: the app recommends not riding.
  heatExtremeDanger,

  /// The drink target is a guess until the rider runs a sweat test.
  sweatUntested,

  /// The bottles will run out before the end.
  needsRefill,

  /// No bottles at all.
  noBottles,

  /// Less food packed than the plan calls for.
  carbShortfall,

  /// Even drinking to plan, the rider is projected to lose more than 2% of
  /// body mass.
  bodyMassLoss,

  /// Over four hours: do not force plain water.
  plainWaterLongRide,

  /// Above 60 g/h needs a glucose plus fructose mix.
  highCarbNeedsMix,
}

final class RefillStop {
  const RefillStop({required this.at, required this.km});

  final Duration at;
  final double km;
}

/// One line of the cue schedule shown before the ride.
final class ScheduledCue {
  const ScheduledCue(this.cue);

  final Cue cue;

  Duration get at => cue.rideClock;
}

/// The pre-ride brief: one screen's worth of plan.
final class RideBrief {
  const RideBrief({
    required this.setup,
    required this.intensity,
    required this.raisedForClimbing,
    required this.heatKnown,
    required this.peakHeatIndexC,
    required this.peakBand,
    required this.carb,
    required this.fluid,
    required this.peakFluidMlPerHour,
    required this.totalCarbsG,
    required this.totalFluidMl,
    required this.packedCarbsG,
    required this.carbShortfallG,
    this.suggestedFood = const [],
    this.moreFood = const [],
    required this.carriedFluidMl,
    required this.refills,
    required this.electrolyteServings,
    required this.schedule,
    required this.energy,
    required this.projectedBodyMassLossFraction,
    required this.earlierStartBy,
    required this.earlierStartPeakC,
    required this.warnings,
  });

  /// Hand this to [RideEngine] to ride the plan.
  final RideSetup setup;

  /// The effort the plan was built for, after any climbing adjustment.
  final Intensity intensity;
  final bool raisedForClimbing;

  final bool heatKnown;
  final double peakHeatIndexC;
  final HeatBand peakBand;

  final CarbPlan carb;

  /// The drink plan at the start of the ride.
  final FluidPlan fluid;

  /// The highest drink target the ride reaches as the day heats up.
  final int peakFluidMlPerHour;

  /// What the cue schedule adds up to.
  final double totalCarbsG;
  final double totalFluidMl;

  final double packedCarbsG;
  final double carbShortfallG;

  /// [BLUEPRINT] "what to pack (\"2 bottles, 3 bananas, 1 electrolyte
  /// sachet\")". When the rider packed nothing, whole portions of
  /// [PlanInput.defaultFoods] that cover the plan's eat cues. They are also the ride's
  /// pantry, so every eat cue names one of them instead of a gram figure.
  final List<PackedFood> suggestedFood;

  /// When what the rider packed does not cover the plan's eat cues (too
  /// little food, or only drinks, which the ride never offers for an eat
  /// cue): whole portions to bring as well, of the food they packed most of (or, if they packed only
  /// drinks, of [PlanInput.defaultFoods]), covering every eat cue. They
  /// are added to the ride's pantry, so the cues after the rider's own
  /// food is gone name the food the brief said to bring, not grams.
  final List<PackedFood> moreFood;

  final double carriedFluidMl;

  /// Where the bottles run low if the rider drinks to plan.
  final List<RefillStop> refills;

  /// How many times the plan will say "add electrolytes".
  final int electrolyteServings;

  final List<ScheduledCue> schedule;
  final EnergyRange energy;

  /// Projected sweat loss not replaced by drinking, as a fraction of body
  /// mass. [SOURCED] NATA 2017: keep it under 2%.
  final double projectedBodyMassLossFraction;

  /// How much earlier to leave to ride in a cooler band, or null if there
  /// is nothing to gain (or no forecast for the earlier hours).
  final Duration? earlierStartBy;
  final double? earlierStartPeakC;

  final Set<BriefWarning> warnings;
}

abstract final class RidePlanner {
  /// Builds the brief for a ride.
  ///
  /// The cue schedule is not computed by a second set of rules: the planner
  /// runs the real [RideEngine] over the planned ride at the planned pace,
  /// with a rider who does everything on time. What the brief promises is
  /// therefore exactly what the ride will do.
  static RideBrief plan(PlanInput input) {
    final intensity = Targets.effectiveIntensity(
      input.intensity,
      distanceKm: input.distanceKm,
      climbM: input.climbM,
    );
    final carb = Targets.carbs(
      plannedDuration: input.plannedDuration,
      intensity: intensity,
      highCarbEnabled: input.highCarbEnabled,
    );
    final sweat = SweatProfile(input.sweatTests);

    // The ride only sees the forecast from its start onward.
    final rideHeat = <HeatPoint>[];
    final atStart = Heat.indexAt(input.heat, Duration.zero);
    if (atStart != null) {
      rideHeat.add(HeatPoint(Duration.zero, atStart));
      for (final point in input.heat) {
        if (point.offset > Duration.zero) rideHeat.add(point);
      }
      rideHeat.sort((a, b) => a.offset.compareTo(b.offset));
    }

    final asked = RideSetup(
      carb: carb,
      sweat: sweat,
      plannedDuration: input.plannedDuration,
      plannedDistanceKm: input.distanceKm,
      plannedClimbM: input.climbM,
      riderMassKg: input.riderMassKg,
      bikeAndKitKg: input.bikeAndKitKg,
      intensity: intensity,
      bottleCapacityMl: math.max(0, input.bottles) * input.bottleMl,
      heat: rideHeat,
      pantry: input.packed,
      route: input.route,
      confirmation: input.confirmation,
    );

    var packedCarbs = 0.0;
    for (final item in input.packed) {
      packedCarbs += item.carbsPerPortionG * item.quantity;
    }

    var setup = asked;
    var run = _dryRun(asked);
    var suggested = const <PackedFood>[];
    var more = const <PackedFood>[];
    // The eat cues are paid for in solid food: the ride never offers a
    // drink for one. When what was packed (nothing, only drinks, or too
    // little) does not cover them, whole portions are added: more of the
    // food packed most of, or the Baon foods. They join the pantry and the
    // plan is run again, so every eat cue names a food the brief told the
    // rider to bring instead of falling back to grams. The run changes
    // with the pantry (half portions, not grams), so this is repeated
    // until the extra food covers the plan it produced.
    final own = _solid(input.packed);
    var ownCarbs = 0.0;
    PackedFood? favourite;
    for (final item in own) {
      ownCarbs += item.carbsPerPortionG * item.quantity;
      if (favourite == null || item.quantity > favourite.quantity) {
        favourite = item;
      }
    }
    final from = favourite == null ? _solid(input.defaultFoods) : [favourite];
    var extra = const <PackedFood>[];
    for (var round = 0; round < _coverRounds; round++) {
      final next = _cover(run.carbsG - ownCarbs, from);
      if (next.isEmpty || _sameAmounts(next, extra)) break;
      extra = next;
      setup = asked.copyWith(pantry: _add(input.packed, extra));
      run = _dryRun(setup);
    }
    if (input.packed.isEmpty) {
      suggested = extra;
    } else {
      more = extra;
    }

    final peakC =
        Heat.peakBetween(rideHeat, Duration.zero, input.plannedDuration) ??
        FuelConstants.assumedHeatIndexWithoutForecastC;
    final peakBand = Heat.band(peakC);
    final startBand = Heat.band(
      atStart ?? FuelConstants.assumedHeatIndexWithoutForecastC,
    );
    final fluid = Targets.fluid(sweat: sweat, band: startBand);

    final shortfall = math.max(0.0, run.carbsG - packedCarbs);

    final lossFraction = input.riderMassKg <= 0
        ? 0.0
        : math.max(0.0, run.sweatL - run.fluidMl / 1000) / input.riderMassKg;

    final earlier = _earlierStart(input, peakBand);

    final warnings = <BriefWarning>{
      if (rideHeat.isEmpty) BriefWarning.noForecast,
      if (peakBand == HeatBand.danger) BriefWarning.heatDanger,
      if (peakBand == HeatBand.extremeDanger) BriefWarning.heatExtremeDanger,
      if (!fluid.sweat.measured) BriefWarning.sweatUntested,
      if (setup.bottleCapacityMl <= 0) BriefWarning.noBottles,
      if (run.refills.isNotEmpty) BriefWarning.needsRefill,
      if (shortfall >= FuelConstants.minCarbCueG) BriefWarning.carbShortfall,
      if (lossFraction > FuelConstants.maxBodyMassLossFraction)
        BriefWarning.bodyMassLoss,
      if (input.plannedDuration > FuelConstants.plainWaterWarningAfter)
        BriefWarning.plainWaterLongRide,
      if (carb.gramsPerHour > FuelConstants.carbCapGPerH)
        BriefWarning.highCarbNeedsMix,
    };

    return RideBrief(
      setup: setup,
      intensity: intensity,
      raisedForClimbing: intensity != input.intensity,
      heatKnown: rideHeat.isNotEmpty,
      peakHeatIndexC: peakC,
      peakBand: peakBand,
      carb: carb,
      fluid: fluid,
      peakFluidMlPerHour: run.peakFluidMlPerHour,
      totalCarbsG: run.carbsG,
      totalFluidMl: run.fluidMl,
      packedCarbsG: packedCarbs,
      carbShortfallG: shortfall,
      suggestedFood: suggested,
      moreFood: more,
      carriedFluidMl: setup.bottleCapacityMl,
      refills: run.refills,
      electrolyteServings: run.electrolyteServings,
      schedule: run.schedule,
      energy: EnergyRange.fromWork(setup.plannedWorkKJ),
      projectedBodyMassLossFraction: lossFraction,
      earlierStartBy: earlier?.by,
      earlierStartPeakC: earlier?.peakC,
      warnings: warnings,
    );
  }

  /// Enough rounds for the extra food to settle: each run with more food
  /// in the pantry changes the next by at most a portion or so.
  static const _coverRounds = 4;

  static bool _sameAmounts(List<PackedFood> a, List<PackedFood> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].quantity != b[i].quantity) return false;
    }
    return true;
  }

  /// [packed] with [extra] added: more of a food already packed raises its
  /// quantity, a new food is added after the rest.
  static List<PackedFood> _add(
    List<PackedFood> packed,
    List<PackedFood> extra,
  ) {
    final left = [...extra];
    final merged = <PackedFood>[];
    for (final item in packed) {
      final i = left.indexWhere((e) => e.id == item.id);
      if (i < 0) {
        merged.add(item);
        continue;
      }
      merged.add(
        PackedFood(
          id: item.id,
          carbsPerPortionG: item.carbsPerPortionG,
          sodiumPerPortionMg: item.sodiumPerPortionMg,
          fluidPerPortionMl: item.fluidPerPortionMl,
          quantity: item.quantity + left.removeAt(i).quantity,
          isDrink: item.isDrink,
        ),
      );
    }
    return [...merged, ...left];
  }

  /// Foods that can be eaten for carbohydrate: not drinks, not empty.
  static List<PackedFood> _solid(List<PackedFood> foods) => [
    for (final food in foods)
      if (!food.isDrink && food.carbsPerPortionG > 0) food,
  ];

  /// Up to this many portions, a suggestion is one kind of food. Past it,
  /// the foods take turns, so a long ride is not "16 bananas".
  static const _oneKindUpTo = 4;

  /// Whole portions of [foods] covering [grams], within one portion. One
  /// kind of food when that is few enough, otherwise taking turns in the
  /// order given. Empty when there is nothing to cover or nothing to use.
  static List<PackedFood> _cover(double grams, List<PackedFood> foods) {
    if (grams <= 0 || foods.isEmpty) return const [];
    final first = foods.first;
    final counts = List<int>.filled(foods.length, 0);
    final single = (grams / first.carbsPerPortionG).ceil();
    if (foods.length == 1 || single <= _oneKindUpTo) {
      counts[0] = single;
    } else {
      var covered = 0.0;
      for (var i = 0; covered < grams; i = (i + 1) % foods.length) {
        counts[i]++;
        covered += foods[i].carbsPerPortionG;
      }
    }
    return [
      for (var i = 0; i < foods.length; i++)
        if (counts[i] > 0)
          PackedFood(
            id: foods[i].id,
            carbsPerPortionG: foods[i].carbsPerPortionG,
            sodiumPerPortionMg: foods[i].sodiumPerPortionMg,
            fluidPerPortionMl: foods[i].fluidPerPortionMl,
            quantity: counts[i].toDouble(),
          ),
    ];
  }

  static _DryRun _dryRun(RideSetup setup) {
    final engine = RideEngine(
      setup.copyWith(confirmation: CueConfirmation.assumeDone),
    );
    final schedule = <ScheduledCue>[];
    final refills = <RefillStop>[];
    var carbs = 0.0;
    var fluid = 0.0;
    var electrolytes = 0;
    var sweatL = 0.0;
    var peakFluid = engine.view.fluid.mlPerHour;

    const step = Duration(minutes: 1);
    // The plan is an average pace on the flat, not a descent. A plan that
    // averages the descent-hold speed or more (35 km/h) would otherwise
    // hold every cue for the whole dry run and come back empty, so the
    // speed handed to the engine stops just under that line. The distance
    // is still covered at the real pace, so refill points stay where the
    // rider will be.
    final pace = setup.plannedSpeedMps;
    final moving = pace > FuelConstants.movingSpeedMps;
    final speed = moving
        ? math.min(pace, FuelConstants.descentHoldSpeedMps * 0.999)
        : null;
    final metresPerStep = moving ? pace * step.inSeconds : null;
    for (var wall = step; wall <= setup.plannedDuration; wall += step) {
      final events = engine.tick(
        RideTick(
          wall: wall,
          speedMps: speed,
          grade: 0,
          distanceDeltaM: metresPerStep,
        ),
      );
      final view = engine.view;
      sweatL += view.fluid.sweat.litresPerHour * step.inSeconds / 3600;
      peakFluid = math.max(peakFluid, view.fluid.mlPerHour);

      for (final event in events) {
        if (event is! CueIssued) continue;
        final cue = event.cue;
        schedule.add(ScheduledCue(cue));
        if (cue.kind == CueKind.refill) {
          refills.add(RefillStop(at: cue.rideClock, km: view.distanceKm));
          engine.refillBottles();
        } else if (cue.kind.isIntake) {
          carbs += cue.carbsG;
          fluid += cue.fluidMl;
          if (cue.withElectrolytes) electrolytes++;
          engine.respond(cue.id, CueResponse.done);
        }
      }
    }

    return _DryRun(
      schedule: schedule,
      refills: refills,
      carbsG: carbs,
      fluidMl: fluid,
      electrolyteServings: electrolytes,
      sweatL: sweatL,
      peakFluidMlPerHour: peakFluid,
    );
  }

  /// [BLUEPRINT] Danger: "earlier start time suggested". Looks at whole
  /// hours before the planned start, as far back as the forecast goes (six
  /// hours at most), and returns the smallest shift that puts the ride in a
  /// cooler band.
  static ({Duration by, double peakC})? _earlierStart(
    PlanInput input,
    HeatBand peakBand,
  ) {
    if (peakBand < HeatBand.danger) return null;
    for (var hours = 1; hours <= 6; hours++) {
      final start = Duration(hours: -hours);
      if (!input.heat.any((p) => p.offset <= start)) break;
      final peak = Heat.peakBetween(
        input.heat,
        start,
        start + input.plannedDuration,
      );
      if (peak != null && Heat.band(peak) < peakBand) {
        return (by: Duration(hours: hours), peakC: peak);
      }
    }
    return null;
  }
}

final class _DryRun {
  const _DryRun({
    required this.schedule,
    required this.refills,
    required this.carbsG,
    required this.fluidMl,
    required this.electrolyteServings,
    required this.sweatL,
    required this.peakFluidMlPerHour,
  });

  final List<ScheduledCue> schedule;
  final List<RefillStop> refills;
  final double carbsG;
  final double fluidMl;
  final int electrolyteServings;
  final double sweatL;
  final int peakFluidMlPerHour;
}
