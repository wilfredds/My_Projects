import 'constants.dart';
import 'heat.dart';

/// One weigh-in before and after a ride.
///
///     sweat rate (L/h) = (m_before - m_after + V_drunk - V_urine) / t_hours
///
/// (docs/blueprint.md, "Fluid"; the formula is the NATA 2017 method. One
/// kilogram of body mass lost is treated as one litre of sweat.)
final class SweatTest {
  const SweatTest({
    required this.weightBeforeKg,
    required this.weightAfterKg,
    required this.fluidDrunkMl,
    required this.duration,
    this.urineMl = 0,
    this.heatIndexC,
  });

  final double weightBeforeKg;
  final double weightAfterKg;
  final double fluidDrunkMl;
  final double urineMl;
  final Duration duration;

  /// Heat index during the test, if it was known. A rate measured at dawn
  /// says little about a noon ride, so every test remembers its conditions.
  final double? heatIndexC;

  double get _hours => duration.inSeconds / 3600;

  /// Sweat rate in litres per hour. Zero-length tests return 0 rather than
  /// dividing by zero; [isUsable] rejects them anyway.
  double get rateLPerH {
    if (duration.inSeconds <= 0) return 0;
    final lostL =
        (weightBeforeKg - weightAfterKg) + (fluidDrunkMl - urineMl) / 1000;
    return lostL / _hours;
  }

  /// Body mass lost over the test, as a fraction of the starting weight.
  double get bodyMassLossFraction => weightBeforeKg <= 0
      ? 0
      : (weightBeforeKg - weightAfterKg) / weightBeforeKg;

  /// The band the test was run in. A test with no recorded heat is assumed
  /// to be an ordinary warm day (Caution), which is where almost every ride
  /// in the Philippines sits.
  HeatBand get band =>
      heatIndexC == null ? HeatBand.caution : Heat.band(heatIndexC!);

  /// Whether the result is believable enough to plan from. A weighing slip
  /// or a forgotten bottle easily produces 6 L/h or a negative number, and a
  /// drink target built on that would be dangerous.
  bool get isUsable =>
      duration >= FuelConstants.sweatTestMinDuration &&
      rateLPerH >= FuelConstants.sweatRateMinPlausibleLPerH &&
      rateLPerH <= FuelConstants.sweatRateMaxPlausibleLPerH;

  Map<String, Object?> toJson() => {
    'b': weightBeforeKg,
    'a': weightAfterKg,
    'd': fluidDrunkMl,
    'u': urineMl,
    's': duration.inSeconds,
    'hi': heatIndexC,
  };

  /// Two tests with the same numbers are the same test: how the app finds
  /// the stored test behind a [SweatEstimate.used] entry.
  @override
  bool operator ==(Object other) =>
      other is SweatTest &&
      other.weightBeforeKg == weightBeforeKg &&
      other.weightAfterKg == weightAfterKg &&
      other.fluidDrunkMl == fluidDrunkMl &&
      other.urineMl == urineMl &&
      other.duration == duration &&
      other.heatIndexC == heatIndexC;

  @override
  int get hashCode => Object.hash(
    weightBeforeKg,
    weightAfterKg,
    fluidDrunkMl,
    urineMl,
    duration,
    heatIndexC,
  );

  static SweatTest fromJson(Map<String, Object?> json) => SweatTest(
    weightBeforeKg: (json['b']! as num).toDouble(),
    weightAfterKg: (json['a']! as num).toDouble(),
    fluidDrunkMl: (json['d']! as num).toDouble(),
    urineMl: (json['u']! as num).toDouble(),
    duration: Duration(seconds: (json['s']! as num).toInt()),
    heatIndexC: (json['hi'] as num?)?.toDouble(),
  );
}

/// The engine's working belief about how fast a rider sweats in one band.
final class SweatEstimate {
  const SweatEstimate({
    required this.litresPerHour,
    required this.measured,
    required this.testsUsed,
    this.used = const [],
  });

  final double litresPerHour;

  /// False when this is the built-in guess for an untested rider. The app
  /// must label an unmeasured estimate as such.
  final bool measured;
  final int testsUsed;

  /// The tests the rate came from, newest first; empty for the built-in
  /// guess. The brief cites these, and only these, beside the number.
  final List<SweatTest> used;
}

/// What the live engine needs to re-predict sweat when the heat band changes
/// mid-ride: the rider's usable tests, oldest first.
final class SweatProfile {
  const SweatProfile(this.tests);

  const SweatProfile.untested() : tests = const [];

  final List<SweatTest> tests;

  /// Predicted sweat rate in [band].
  ///
  /// With no usable test this is the default guess for the band. Otherwise
  /// it uses up to the two most recent tests from the nearest band, shifted
  /// by a fixed step per band of difference. That is deliberately simple:
  /// the adaptive model in the blueprint's later versions needs several
  /// logged rides per rider first.
  SweatEstimate predict(HeatBand band) {
    final usable = tests.where((t) => t.isUsable).toList();
    if (usable.isEmpty) {
      return SweatEstimate(
        litresPerHour: FuelConstants.defaultSweatLPerHByBand[band.index],
        measured: false,
        testsUsed: 0,
      );
    }

    var nearest = 1 << 30;
    for (final test in usable) {
      final gap = (test.band.index - band.index).abs();
      if (gap < nearest) nearest = gap;
    }
    // Newest last in the input, so take from the end.
    final chosen = usable.reversed
        .where((t) => (t.band.index - band.index).abs() == nearest)
        .take(2)
        .toList();

    var sum = 0.0;
    for (final test in chosen) {
      sum +=
          test.rateLPerH +
          FuelConstants.sweatShiftLPerHPerBand * (band.index - test.band.index);
    }
    final rate = (sum / chosen.length).clamp(
      FuelConstants.sweatRateMinPlausibleLPerH,
      FuelConstants.sweatRateMaxPlausibleLPerH,
    );
    return SweatEstimate(
      litresPerHour: rate,
      measured: true,
      testsUsed: chosen.length,
      used: List.unmodifiable(chosen),
    );
  }
}
