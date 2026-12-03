import 'constants.dart';
import 'cue.dart';
import 'energy.dart';
import 'heat.dart';
import 'route_profile.dart';
import 'sweat.dart';
import 'targets.dart';

/// Everything the live engine needs to know before the ride starts. Built
/// by the planner; immutable for the whole ride.
final class RideSetup {
  const RideSetup({
    required this.carb,
    required this.sweat,
    required this.plannedDuration,
    required this.plannedDistanceKm,
    required this.plannedClimbM,
    required this.riderMassKg,
    required this.intensity,
    required this.bottleCapacityMl,
    this.bikeAndKitKg = FuelConstants.defaultBikeAndKitKg,
    this.heat = const [],
    this.pantry = const [],
    this.route,
    this.confirmation = CueConfirmation.assumeDone,
  });

  final CarbPlan carb;
  final SweatProfile sweat;
  final Duration plannedDuration;
  final double plannedDistanceKm;
  final double plannedClimbM;
  final double riderMassKg;
  final double bikeAndKitKg;
  final Intensity intensity;

  /// Total water carried at the start, in mL. Zero means "not tracked":
  /// no bottle gauge and no refill cues.
  final double bottleCapacityMl;

  /// Forecast heat index, as offsets from the moment the ride starts.
  final List<HeatPoint> heat;

  /// What the rider packed.
  final List<PackedFood> pantry;

  /// Elevation profile of the planned route, if one was imported.
  final RouteProfile? route;

  final CueConfirmation confirmation;

  double get systemMassKg => riderMassKg + bikeAndKitKg;

  double get plannedWorkKJ => Energy.plannedWorkKJ(
    distanceKm: plannedDistanceKm,
    climbM: plannedClimbM,
    duration: plannedDuration,
    systemMassKg: systemMassKg,
  );

  /// Average power the plan implies. Used when there is no GPS speed.
  double get plannedPowerW => plannedDuration.inSeconds <= 0
      ? 0
      : plannedWorkKJ * 1000 / plannedDuration.inSeconds;

  double get plannedSpeedMps => plannedDuration.inSeconds <= 0
      ? 0
      : plannedDistanceKm * 1000 / plannedDuration.inSeconds;

  RideSetup copyWith({
    List<HeatPoint>? heat,
    CueConfirmation? confirmation,
    List<PackedFood>? pantry,
  }) => RideSetup(
    carb: carb,
    sweat: sweat,
    plannedDuration: plannedDuration,
    plannedDistanceKm: plannedDistanceKm,
    plannedClimbM: plannedClimbM,
    riderMassKg: riderMassKg,
    bikeAndKitKg: bikeAndKitKg,
    intensity: intensity,
    bottleCapacityMl: bottleCapacityMl,
    heat: heat ?? this.heat,
    pantry: pantry ?? this.pantry,
    route: route,
    confirmation: confirmation ?? this.confirmation,
  );

  Map<String, Object?> toJson() => {
    'carb': carb.toJson(),
    'sweat': [for (final t in sweat.tests) t.toJson()],
    'dur': plannedDuration.inSeconds,
    'km': plannedDistanceKm,
    'climb': plannedClimbM,
    'mass': riderMassKg,
    'kit': bikeAndKitKg,
    'intensity': intensity.wire,
    'bottle': bottleCapacityMl,
    'heat': [for (final h in heat) h.toJson()],
    'pantry': [for (final p in pantry) p.toJson()],
    'route': route?.toJson(),
    'confirm': confirmation.wire,
  };

  static RideSetup fromJson(Map<String, Object?> json) => RideSetup(
    carb: CarbPlan.fromJson((json['carb']! as Map).cast<String, Object?>()),
    sweat: SweatProfile([
      for (final t in json['sweat']! as List)
        SweatTest.fromJson((t as Map).cast<String, Object?>()),
    ]),
    plannedDuration: Duration(seconds: (json['dur']! as num).toInt()),
    plannedDistanceKm: (json['km']! as num).toDouble(),
    plannedClimbM: (json['climb']! as num).toDouble(),
    riderMassKg: (json['mass']! as num).toDouble(),
    bikeAndKitKg: (json['kit']! as num).toDouble(),
    intensity: Intensity.fromWire(json['intensity'] as String?),
    bottleCapacityMl: (json['bottle']! as num).toDouble(),
    heat: [
      for (final h in json['heat']! as List)
        HeatPoint.fromJson((h as Map).cast<String, Object?>()),
    ],
    pantry: [
      for (final p in json['pantry']! as List)
        PackedFood.fromJson((p as Map).cast<String, Object?>()),
    ],
    route: RouteProfile.fromJson(json['route']),
    confirmation: CueConfirmation.fromWire(json['confirm'] as String?),
  );
}

/// One reading handed to the engine. The engine never reads a clock or a
/// sensor itself: whoever calls it says what time it is and what the phone
/// measured.
final class RideTick {
  const RideTick({
    required this.wall,
    this.speedMps,
    this.grade,
    this.distanceDeltaM,
  });

  /// Time since the ride started. Monotonic.
  final Duration wall;

  /// GPS speed, or null when there is no fix. With no speed the engine runs
  /// as a plain timer and assumes the rider is moving at the planned pace.
  final double? speedMps;

  /// Road slope as a fraction (0.05 is 5% uphill), or null if unknown.
  final double? grade;

  /// Distance covered since the previous tick, when the caller measured it.
  /// Otherwise the engine uses speed times time.
  final double? distanceDeltaM;
}
