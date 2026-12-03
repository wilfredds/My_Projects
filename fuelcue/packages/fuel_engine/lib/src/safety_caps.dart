import 'dart:math' as math;

import 'constants.dart';

/// The last step of every pipeline in the engine.
///
/// Nothing a rider is told to eat or drink leaves the engine without passing
/// through [SafetyCaps.limit]. Targets go through it once when they are
/// computed; every individual cue goes through it again just before it is
/// issued, this time against what the rider has actually logged in the last
/// hour. The point of doing it last, and in one place, is that no bug
/// upstream (a bad sweat test, a corrupted sync, a mistake in the scheduler)
/// can turn into "drink 3 litres an hour".
///
/// Do not add a second place that clamps. Do not add a way around this one.
abstract final class SafetyCaps {
  /// The carbohydrate ceiling for a rider, in grams per hour.
  static int carbCeilingGPerH({required bool highCarb}) => highCarb
      ? FuelConstants.carbCapGutTrainedGPerH
      : FuelConstants.carbCapGPerH;

  /// Clamps a requested hourly amount to what is safe.
  ///
  /// [carbsG] and [fluidMl] are the amounts being asked for, on top of
  /// [carbsAlreadyG] and [fluidAlreadyMl] already taken in the same hour
  /// (both zero when capping an hourly target rather than a single cue).
  ///
  /// [sweatLPerH] is the predicted sweat rate when one is known: the rider
  /// is never asked to drink more in an hour than they are expected to sweat.
  ///
  /// Non-finite or negative requests become zero: a NaN reaching a rider's
  /// screen is worse than a missed cue.
  static CappedAmounts limit({
    required double carbsG,
    required double fluidMl,
    required bool highCarb,
    double carbsAlreadyG = 0,
    double fluidAlreadyMl = 0,
    double? sweatLPerH,
  }) {
    final carbCeiling = carbCeilingGPerH(highCarb: highCarb).toDouble();
    var fluidCeiling = FuelConstants.fluidCapMlPerH.toDouble();
    if (sweatLPerH != null && sweatLPerH.isFinite && sweatLPerH > 0) {
      fluidCeiling = math.min(fluidCeiling, sweatLPerH * 1000);
    }

    final carbRoom = math.max(0.0, carbCeiling - _clean(carbsAlreadyG));
    final fluidRoom = math.max(0.0, fluidCeiling - _clean(fluidAlreadyMl));

    return CappedAmounts(
      carbsG: math.min(_clean(carbsG), carbRoom),
      fluidMl: math.min(_clean(fluidMl), fluidRoom),
    );
  }

  static double _clean(double value) => value.isFinite && value > 0 ? value : 0;
}

final class CappedAmounts {
  const CappedAmounts({required this.carbsG, required this.fluidMl});

  final double carbsG;
  final double fluidMl;
}
