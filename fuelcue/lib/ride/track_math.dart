import 'dart:collection';

/// Road slope from a noisy GPS track.
///
/// Phone GPS altitude wanders by several metres, so slope is only believable
/// across a long enough stretch. This keeps a rolling window of the last
/// [windowM] metres and reports rise over run across it, after smoothing the
/// altitude. Until the window holds [minSpanM] metres it reports nothing and
/// the engine treats the road as flat.
final class GradeEstimator {
  GradeEstimator({
    this.windowM = 150,
    this.minSpanM = 60,
    this.smoothing = 0.25,
    this.maxGrade = 0.20,
  });

  final double windowM;
  final double minSpanM;

  /// Weight of a new altitude reading against the running value (0 to 1).
  final double smoothing;

  /// Slopes steeper than this are GPS noise, not a road.
  final double maxGrade;

  final Queue<({double distanceM, double altitudeM})> _points = Queue();
  double _distanceM = 0;
  double? _smoothed;

  /// Adds a fix [deltaM] metres along the road from the previous one.
  void add({required double deltaM, required double? altitudeM}) {
    if (!deltaM.isFinite || deltaM < 0) return;
    _distanceM += deltaM;
    if (altitudeM == null || !altitudeM.isFinite) return;
    final previous = _smoothed;
    final smoothed = previous == null
        ? altitudeM
        : previous + smoothing * (altitudeM - previous);
    _smoothed = smoothed;
    _points.addLast((distanceM: _distanceM, altitudeM: smoothed));
    while (_points.length > 2 &&
        _distanceM - _points.elementAt(1).distanceM >= windowM) {
      _points.removeFirst();
    }
  }

  /// Slope as a fraction (0.05 is 5% uphill), or null when unknown.
  double? get grade {
    if (_points.length < 2) return null;
    final first = _points.first;
    final last = _points.last;
    final run = last.distanceM - first.distanceM;
    if (run < minSpanM) return null;
    final slope = (last.altitudeM - first.altitudeM) / run;
    return slope.clamp(-maxGrade, maxGrade).toDouble();
  }

  /// The smoothed altitude, for the climb counter.
  double? get altitudeM => _smoothed;
}

/// Metres climbed, ignoring ripple.
///
/// A raw sum of every upward wiggle counts GPS noise as hills. This only
/// counts a rise once the track has gone up by [thresholdM] from its last
/// low point, the way bike computers do.
final class ClimbCounter {
  ClimbCounter({this.thresholdM = 3});

  final double thresholdM;

  double _climbM = 0;
  double? _reference;

  double get climbM => _climbM;

  void add(double? altitudeM) {
    if (altitudeM == null || !altitudeM.isFinite) return;
    final reference = _reference;
    if (reference == null) {
      _reference = altitudeM;
      return;
    }
    final change = altitudeM - reference;
    if (change >= thresholdM) {
      _climbM += change;
      _reference = altitudeM;
    } else if (change <= -thresholdM) {
      _reference = altitudeM;
    }
  }
}
