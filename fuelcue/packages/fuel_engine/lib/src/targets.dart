import 'constants.dart';
import 'heat.dart';
import 'safety_caps.dart';
import 'sweat.dart';

/// How hard the rider expects the ride to feel. There is no power meter and
/// no FTP in FuelCue, so this is the rider's own word for it.
enum Intensity {
  easy,
  moderate,
  hard;

  String get wire => name;

  static Intensity fromWire(String? value) => Intensity.values.firstWhere(
    (i) => i.name == value,
    orElse: () => Intensity.moderate,
  );
}

/// The eating plan for one ride. Fixed for the whole ride.
final class CarbPlan {
  const CarbPlan({
    required this.gramsPerHour,
    required this.interval,
    required this.highCarb,
  });

  /// Target in grams of carbohydrate per hour. Zero means water only.
  final int gramsPerHour;

  /// Time between eating cues, and the time of the first one.
  final Duration interval;

  /// Whether this ride is allowed above 60 g/h (gut-trained rider, ride over
  /// three hours). It selects the ceiling [SafetyCaps] enforces.
  final bool highCarb;

  bool get eats => gramsPerHour > 0;

  /// Grams asked for at each eating cue.
  double get gramsPerCue => gramsPerHour * interval.inSeconds / 3600;

  Map<String, Object?> toJson() => {
    'g': gramsPerHour,
    'i': interval.inSeconds,
    'h': highCarb,
  };

  static CarbPlan fromJson(Map<String, Object?> json) => CarbPlan(
    gramsPerHour: (json['g']! as num).toInt(),
    interval: Duration(seconds: (json['i']! as num).toInt()),
    highCarb: json['h']! as bool,
  );
}

/// The drinking plan in one heat band. Recomputed when the band changes.
final class FluidPlan {
  const FluidPlan({
    required this.mlPerHour,
    required this.interval,
    required this.sweat,
  });

  final int mlPerHour;
  final Duration interval;

  /// The sweat estimate the target was built from, kept so the app can say
  /// whether it is a measurement or a guess.
  final SweatEstimate sweat;

  double get mlPerCue => mlPerHour * interval.inSeconds / 3600;

  /// The same amount as a spoken count: "three big sips".
  int get sipsPerCue =>
      (mlPerCue / FuelConstants.mlPerBigSip).round().clamp(2, 6);
}

abstract final class Targets {
  /// The effort the plan is built for: the rider's choice, moved up one step
  /// when the route is climb-heavy.
  static Intensity effectiveIntensity(
    Intensity chosen, {
    required double distanceKm,
    required double climbM,
  }) {
    final climbHeavy =
        distanceKm > 0 && climbM / distanceKm >= FuelConstants.climbHeavyMPerKm;
    if (!climbHeavy) return chosen;
    return switch (chosen) {
      Intensity.easy => Intensity.moderate,
      Intensity.moderate || Intensity.hard => Intensity.hard,
    };
  }

  /// The carbohydrate plan for a ride.
  ///
  /// Planned ride time picks the band; effort moves the target one step up
  /// or down the ladder; the cap is applied last.
  static CarbPlan carbs({
    required Duration plannedDuration,
    required Intensity intensity,
    required bool highCarbEnabled,
  }) {
    if (plannedDuration < FuelConstants.carbNoneBelow) {
      return const CarbPlan(
        gramsPerHour: 0,
        interval: FuelConstants.eatIntervalAt30,
        highCarb: false,
      );
    }

    final int base;
    if (plannedDuration <= FuelConstants.carbBand30UpTo) {
      base = 30;
    } else if (plannedDuration <= FuelConstants.carbBand45UpTo) {
      base = 45;
    } else {
      base = 60;
    }

    const ladder = FuelConstants.carbLadderGPerH;
    final floor = ladder.indexOf(FuelConstants.carbFloorWhenEatingGPerH);
    var step = ladder.indexOf(base);
    switch (intensity) {
      case Intensity.easy:
        step -= 1;
      case Intensity.moderate:
        break;
      case Intensity.hard:
        step += 1;
    }
    step = step.clamp(floor, ladder.length - 1);

    // Only a gut-trained rider on a ride over three hours may go above 60.
    final highCarb =
        highCarbEnabled && plannedDuration > FuelConstants.carbBand45UpTo;

    final capped = SafetyCaps.limit(
      carbsG: ladder[step].toDouble(),
      fluidMl: 0,
      highCarb: highCarb,
    ).carbsG.round();

    return CarbPlan(
      gramsPerHour: capped,
      interval: capped <= 30
          ? FuelConstants.eatIntervalAt30
          : FuelConstants.eatInterval,
      highCarb: highCarb,
    );
  }

  /// The drinking plan for [band]: replace most of the predicted sweat,
  /// never more than the sweat itself, never more than the hard cap.
  static FluidPlan fluid({
    required SweatProfile sweat,
    required HeatBand band,
  }) {
    final estimate = sweat.predict(band);
    final wanted =
        estimate.litresPerHour * 1000 * FuelConstants.sweatReplacementFraction;
    const step = FuelConstants.fluidRoundingMl;
    var rounded = (wanted / step).round() * step;
    if (rounded < FuelConstants.fluidFloorMlPerH) {
      rounded = FuelConstants.fluidFloorMlPerH;
    }

    final capped = SafetyCaps.limit(
      carbsG: 0,
      fluidMl: rounded.toDouble(),
      highCarb: false,
      sweatLPerH: estimate.litresPerHour,
    ).fluidMl;

    return FluidPlan(
      // Floor, so that rounding can never lift the target above the cap.
      mlPerHour: capped.floor(),
      interval: band >= HeatBand.danger
          ? FuelConstants.drinkIntervalDanger
          : FuelConstants.drinkInterval,
      sweat: estimate,
    );
  }
}
