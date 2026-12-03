import 'dart:math' as math;

import 'constants.dart';
import 'targets.dart';

/// Energy burned, shown the only honest way a phone can show it: as a range.
final class EnergyRange {
  const EnergyRange({required this.lowKcal, required this.highKcal});

  final int lowKcal;
  final int highKcal;

  /// The range around [workKJ] of mechanical work, a quarter either way,
  /// rounded outward-neutral to the nearest 50 kcal.
  factory EnergyRange.fromWork(double workKJ) {
    final kcal = math.max(0.0, workKJ) * FuelConstants.kcalPerKJOfWork;
    const step = FuelConstants.energyRoundingKcal;
    int round(double value) => (value / step).round() * step;
    return EnergyRange(
      lowKcal: round(kcal * (1 - FuelConstants.energyUncertainty)),
      highKcal: round(kcal * (1 + FuelConstants.energyUncertainty)),
    );
  }
}

abstract final class Energy {
  /// Power at the pedals, in watts, from speed and slope alone:
  ///
  ///     P = v (m g (Crr + grade) + 1/2 rho CdA v^2) / efficiency
  ///
  /// Negative results (coasting downhill) are returned as zero: the rider is
  /// not being paid back the energy, they are braking or freewheeling.
  static double powerW({
    required double speedMps,
    required double grade,
    required double systemMassKg,
  }) {
    if (!speedMps.isFinite || speedMps <= 0) return 0;
    final safeGrade = grade.isFinite ? grade.clamp(-0.25, 0.25) : 0.0;
    final rollingAndGravity =
        systemMassKg *
        FuelConstants.gravity *
        (FuelConstants.rollingResistance + safeGrade);
    final drag =
        0.5 *
        FuelConstants.airDensity *
        FuelConstants.dragArea *
        speedMps *
        speedMps;
    final watts =
        speedMps *
        (rollingAndGravity + drag) /
        FuelConstants.drivetrainEfficiency;
    return math.max(0.0, watts);
  }

  /// Mechanical work in kJ for a planned ride: riding the distance on the
  /// flat at the average speed, plus lifting rider and bike up the climbing.
  /// Descents are assumed to give nothing back, which they mostly do not.
  static double plannedWorkKJ({
    required double distanceKm,
    required double climbM,
    required Duration duration,
    required double systemMassKg,
  }) {
    final seconds = duration.inSeconds;
    if (seconds <= 0 || distanceKm <= 0) return 0;
    final speed = distanceKm * 1000 / seconds;
    final flatW = powerW(speedMps: speed, grade: 0, systemMassKg: systemMassKg);
    final climbJ =
        systemMassKg *
        FuelConstants.gravity *
        math.max(0.0, climbM) /
        FuelConstants.drivetrainEfficiency;
    return (flatW * seconds + climbJ) / 1000;
  }

  /// Grams of carbohydrate burned for [workKJ] at [intensity].
  static double carbsBurnedG(double workKJ, Intensity intensity) =>
      math.max(0.0, workKJ) *
      FuelConstants.kcalPerKJOfWork *
      FuelConstants.carbShareOfEnergyByIntensity[intensity.index] /
      FuelConstants.kcalPerGramCarb;

  /// Size of the rider's fuel tank in grams. A teaching model: see
  /// [FuelConstants.tankGPerKg].
  static double tankCapacityG(double riderMassKg) =>
      (riderMassKg * FuelConstants.tankGPerKg).clamp(
        FuelConstants.tankMinG,
        FuelConstants.tankMaxG,
      );
}
