import 'dart:math' as math;

import 'constants.dart';

/// One point of an elevation profile: how far along the route, how high.
///
/// There is deliberately no latitude or longitude here. The engine only
/// needs the shape of the road, and a profile without coordinates cannot
/// give away where a rider lives.
final class RoutePoint {
  const RoutePoint(this.km, this.elevationM);

  final double km;
  final double elevationM;
}

final class Climb {
  const Climb({
    required this.startKm,
    required this.endKm,
    required this.gainM,
  });

  final double startKm;
  final double endKm;
  final double gainM;

  double get lengthKm => endKm - startKm;
  double get avgGrade => lengthKm <= 0 ? 0 : gainM / (lengthKm * 1000);
}

/// The elevation profile of a planned route, and the climbs found on it.
final class RouteProfile {
  RouteProfile(List<RoutePoint> points)
    : points = List.unmodifiable(_clean(points)) {
    climbs = List.unmodifiable(_detectClimbs(this.points));
  }

  final List<RoutePoint> points;
  late final List<Climb> climbs;

  double get lengthKm => points.isEmpty ? 0 : points.last.km;

  /// Total climbing, ignoring ripples smaller than two metres. Raw GPS
  /// altitude jitters by more than that, and summing every wobble can double
  /// a route's real climbing.
  double get totalClimbM {
    if (points.length < 2) return 0;
    const threshold = 2.0;
    var gain = 0.0;
    var reference = points.first.elevationM;
    for (final point in points.skip(1)) {
      final delta = point.elevationM - reference;
      if (delta >= threshold) {
        gain += delta;
        reference = point.elevationM;
      } else if (delta <= -threshold) {
        reference = point.elevationM;
      }
    }
    return gain;
  }

  /// The first climb that starts after [km], or null.
  Climb? nextClimbAfter(double km) {
    for (final climb in climbs) {
      if (climb.startKm > km) return climb;
    }
    return null;
  }

  /// Compact form for storage: a flat list of [km, elevation] pairs.
  List<List<double>> toJson() => [
    for (final p in points) [p.km, p.elevationM],
  ];

  static RouteProfile? fromJson(Object? json) {
    if (json is! List || json.isEmpty) return null;
    final points = <RoutePoint>[];
    for (final entry in json) {
      if (entry is List && entry.length >= 2) {
        final km = entry[0];
        final elevation = entry[1];
        if (km is num && elevation is num) {
          points.add(RoutePoint(km.toDouble(), elevation.toDouble()));
        }
      }
    }
    return points.length < 2 ? null : RouteProfile(points);
  }

  /// Thins a dense track to at most [maxPoints] evenly spaced points, so a
  /// 20,000 point GPX file does not become a 20,000 point database row.
  static List<RoutePoint> downsample(
    List<RoutePoint> points, {
    int maxPoints = 600,
  }) {
    if (points.length <= maxPoints) return points;
    final step = (points.length - 1) / (maxPoints - 1);
    return [for (var i = 0; i < maxPoints; i++) points[(i * step).round()]];
  }

  /// Drops unusable points and snaps the rest to the precision the profile
  /// is stored at (one metre along the road, ten centimetres of height).
  ///
  /// Snapping here, not in [toJson], matters: climbs are detected from these
  /// numbers, so a profile read back from storage must be the very same
  /// profile, or a ride restored after the phone killed the app could see a
  /// borderline climb the original did not.
  static List<RoutePoint> _clean(List<RoutePoint> raw) {
    final cleaned = <RoutePoint>[];
    for (final point in raw) {
      if (!point.km.isFinite || !point.elevationM.isFinite) continue;
      final km = (point.km * 1000).roundToDouble() / 1000;
      final elevation = (point.elevationM * 10).roundToDouble() / 10;
      if (cleaned.isNotEmpty && km <= cleaned.last.km) continue;
      cleaned.add(RoutePoint(km, elevation));
    }
    return cleaned;
  }

  /// Finds sustained climbs.
  ///
  /// A climb runs from a low point to the following high point. It survives
  /// small dips (up to ten metres) so a climb with a short flat or a brief
  /// descent in it is one climb, not three. The gentle approach and run-off
  /// are then trimmed away, so "the climb starts in 2 km" means where the
  /// road actually tilts up, not where a long false flat began. It is kept
  /// only if what is left gains enough at a steep enough average grade to be
  /// worth eating before.
  static List<Climb> _detectClimbs(List<RoutePoint> points) {
    if (points.length < 2) return const [];
    const dipTolerance = 10.0;
    // Half the qualifying grade: anything shallower at either end is
    // approach, not climb.
    const trimGrade = FuelConstants.climbMinAvgGrade / 2;

    double grade(int from) {
      final run = (points[from + 1].km - points[from].km) * 1000;
      if (run <= 0) return 0;
      return (points[from + 1].elevationM - points[from].elevationM) / run;
    }

    final climbs = <Climb>[];
    var low = 0;
    var high = 0;

    void close() {
      var start = low;
      var end = high;
      while (start < end && grade(start) < trimGrade) {
        start++;
      }
      while (end > start && grade(end - 1) < trimGrade) {
        end--;
      }
      if (end <= start) return;
      final climb = Climb(
        startKm: points[start].km,
        endKm: points[end].km,
        gainM: points[end].elevationM - points[start].elevationM,
      );
      if (climb.gainM >= FuelConstants.climbMinGainM &&
          climb.avgGrade >= FuelConstants.climbMinAvgGrade) {
        climbs.add(climb);
      }
    }

    for (var i = 1; i < points.length; i++) {
      final elevation = points[i].elevationM;
      if (elevation > points[high].elevationM) {
        high = i;
      } else if (points[high].elevationM - elevation > dipTolerance) {
        // The road has dropped far enough that the climb is over.
        close();
        low = i;
        high = i;
      } else if (low == high && elevation <= points[low].elevationM) {
        // Flat or still descending before any climb has begun.
        low = i;
        high = i;
      }
    }
    close();
    return climbs;
  }

  /// Road grade from a change in altitude over a distance, clamped to what a
  /// road can be. Barometer noise over a few metres of travel would
  /// otherwise read as a 40% wall.
  static double gradeFrom({
    required double altitudeDeltaM,
    required double distanceM,
  }) {
    if (distanceM < 5) return 0;
    return math.max(-0.25, math.min(0.25, altitudeDeltaM / distanceM));
  }
}
