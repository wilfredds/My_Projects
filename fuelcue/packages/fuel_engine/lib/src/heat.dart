import 'dart:math' as math;

import 'constants.dart';

/// PAGASA heat index classification, plus [none] for anything cooler.
///
/// The order matters: bands are compared with [index], so a hotter band is
/// always "greater".
enum HeatBand {
  none,
  caution,
  extremeCaution,
  danger,
  extremeDanger;

  bool operator >=(HeatBand other) => index >= other.index;
  bool operator >(HeatBand other) => index > other.index;
  bool operator <(HeatBand other) => index < other.index;

  /// Stable name for storage and sync. Matches the Postgres check constraint.
  String get wire => switch (this) {
    HeatBand.none => 'none',
    HeatBand.caution => 'caution',
    HeatBand.extremeCaution => 'extreme_caution',
    HeatBand.danger => 'danger',
    HeatBand.extremeDanger => 'extreme_danger',
  };

  static HeatBand? fromWire(String? value) {
    for (final band in HeatBand.values) {
      if (band.wire == value) return band;
    }
    return null;
  }
}

/// Heat index at one moment of a ride, as an offset from the ride start.
///
/// Offsets may be negative: the planner uses the hours before the planned
/// start to work out whether leaving earlier would be cooler.
final class HeatPoint {
  const HeatPoint(this.offset, this.heatIndexC);

  final Duration offset;
  final double heatIndexC;

  Map<String, Object?> toJson() => {'o': offset.inSeconds, 'hi': heatIndexC};

  static HeatPoint fromJson(Map<String, Object?> json) => HeatPoint(
    Duration(seconds: (json['o']! as num).toInt()),
    (json['hi']! as num).toDouble(),
  );
}

abstract final class Heat {
  /// Heat index in degrees Celsius from air temperature and relative
  /// humidity.
  ///
  /// This is the United States National Weather Service algorithm (the
  /// Rothfusz regression, with Steadman's simpler formula for mild
  /// conditions and the two NWS adjustments for very dry and very humid
  /// air), as published by the NWS Weather Prediction Center under "The Heat
  /// Index Equation". PAGASA publishes heat index as the "apparent
  /// temperature" from the same two inputs; whether its operational formula
  /// matches this one digit for digit has not been verified, so treat the
  /// last degree as approximate.
  static double indexC({
    required double temperatureC,
    required double relativeHumidityPct,
  }) {
    final rh = relativeHumidityPct.clamp(0.0, 100.0);
    final t = temperatureC * 9 / 5 + 32;

    // Steadman's simple formula, averaged with the temperature. The NWS uses
    // it on its own whenever the result is below 80 F.
    final simple = 0.5 * (t + 61.0 + ((t - 68.0) * 1.2) + (rh * 0.094));
    var hi = (simple + t) / 2;

    if (hi >= 80) {
      hi =
          -42.379 +
          2.04901523 * t +
          10.14333127 * rh -
          0.22475541 * t * rh -
          0.00683783 * t * t -
          0.05481717 * rh * rh +
          0.00122874 * t * t * rh +
          0.00085282 * t * rh * rh -
          0.00000199 * t * t * rh * rh;

      if (rh < 13 && t >= 80 && t <= 112) {
        hi -= ((13 - rh) / 4) * math.sqrt((17 - (t - 95).abs()) / 17);
      } else if (rh > 85 && t >= 80 && t <= 87) {
        hi += ((rh - 85) / 10) * ((87 - t) / 5);
      }
    }

    return (hi - 32) * 5 / 9;
  }

  /// The PAGASA band a heat index falls in. PAGASA's bands are stated in
  /// whole degrees, so the value is rounded first: 32.6 C is reported as 33
  /// and is Extreme caution.
  static HeatBand band(double heatIndexC) {
    final whole = heatIndexC.round();
    if (whole >= FuelConstants.heatExtremeDangerFromC) {
      return HeatBand.extremeDanger;
    }
    if (whole >= FuelConstants.heatDangerFromC) return HeatBand.danger;
    if (whole >= FuelConstants.heatExtremeCautionFromC) {
      return HeatBand.extremeCaution;
    }
    if (whole >= FuelConstants.heatCautionFromC) return HeatBand.caution;
    return HeatBand.none;
  }

  /// The heat index in force at [offset] into the ride: the latest point at
  /// or before it, or the first point if the ride has not reached one yet.
  /// Null when there is no forecast at all.
  static double? indexAt(List<HeatPoint> timeline, Duration offset) {
    if (timeline.isEmpty) return null;
    HeatPoint? chosen;
    for (final point in timeline) {
      if (point.offset <= offset &&
          (chosen == null || point.offset >= chosen.offset)) {
        chosen = point;
      }
    }
    if (chosen != null) return chosen.heatIndexC;
    // Every point lies in the future: use the earliest one.
    return timeline.reduce((a, b) => a.offset <= b.offset ? a : b).heatIndexC;
  }

  /// The hottest heat index between [from] and [to] inclusive, counting the
  /// reading already in force at [from]. Null when there is no forecast.
  static double? peakBetween(
    List<HeatPoint> timeline,
    Duration from,
    Duration to,
  ) {
    var peak = indexAt(timeline, from);
    if (peak == null) return null;
    for (final point in timeline) {
      if (point.offset > from && point.offset <= to) {
        peak = math.max(peak!, point.heatIndexC);
      }
    }
    return peak;
  }

  /// How often to suggest a shade stop in [band], or null if never.
  static Duration? shadeInterval(HeatBand band) {
    if (band >= HeatBand.danger) return FuelConstants.shadeIntervalDanger;
    if (band >= HeatBand.extremeCaution) {
      return FuelConstants.shadeIntervalExtremeCaution;
    }
    return null;
  }

  /// When the electrolyte prompt first appears in [band], or null if never.
  /// It then repeats at the same spacing.
  static Duration? electrolyteInterval(HeatBand band) {
    if (band >= HeatBand.extremeCaution) {
      return FuelConstants.electrolyteAfterHot;
    }
    if (band >= HeatBand.caution) return FuelConstants.electrolyteAfterCaution;
    return null;
  }
}
