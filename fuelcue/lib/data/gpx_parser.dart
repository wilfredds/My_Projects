import 'dart:math' as math;

import 'package:fuel_engine/fuel_engine.dart';
import 'package:xml/xml.dart' show XmlException;
import 'package:xml/xml_events.dart';

/// Largest GPX input [parseGpx] will look at, in characters (20 MB).
///
/// A day-long ride recorded every second is about 10 MB, so anything past
/// this is not a route, and reading it would only stall the phone.
const int gpxMaxInputLength = 20 * 1024 * 1024;

const int _maxNameLength = 80;

/// The most text kept from one captured element (a name, a height or a
/// time). Generous, so indentation around a name never pushes it out.
const int _maxCaptured = 4096;
const int _maxProfilePoints = 600;
const double _earthRadiusKm = 6371.0088;
const double _minElevationM = -500;
const double _maxElevationM = 9000;

/// A GPX file could not be read as a route.
///
/// [message] is written for the rider and never quotes the file, so it cannot
/// leak a coordinate into a log or an error report.
class GpxException implements Exception {
  GpxException(this.message);

  final String message;

  @override
  String toString() => 'GpxException: $message';
}

/// Everything FuelCue keeps from an imported GPX file.
///
/// **Privacy.** There is deliberately no list of coordinates here, and none
/// may be added. A GPX track starts and ends at somebody's front door; the
/// app needs the shape of the road ([profile] is distance and height only)
/// and one coarse position for a weather lookup. [startLatitude] and
/// [startLongitude] are that position, rounded to one decimal place (about
/// 11 km), which is the precision the database column keeps as well.
class GpxRoute {
  const GpxRoute({
    required this.distanceKm,
    required this.climbM,
    required this.pointCount,
    this.name,
    this.profile,
    this.recordedDuration,
    this.startLatitude,
    this.startLongitude,
  });

  /// The track's name, else the route's, else the file's. Trimmed, at most 80
  /// characters, and null when the file gives none.
  final String? name;

  /// Great-circle distance summed over every usable point.
  final double distanceKm;

  /// Total climbing as [RouteProfile.totalClimbM] counts it, or 0 when the
  /// file carries no elevation.
  final double climbM;

  /// The elevation profile, thinned to at most 600 points. Null when fewer
  /// than two points have a usable elevation.
  final RouteProfile? profile;

  /// Time between the first and last timestamps, when the file is a recorded
  /// ride rather than a planned one.
  final Duration? recordedDuration;

  /// Latitude of the first point, rounded to one decimal place.
  final double? startLatitude;

  /// Longitude of the first point, rounded to one decimal place.
  final double? startLongitude;

  /// How many usable points the file held.
  final int pointCount;
}

/// Reads a GPX 1.0 or 1.1 document.
///
/// Track points are used when the file has any (every track and segment, in
/// document order); otherwise route points are. Points without a usable
/// latitude and longitude are skipped. Throws [GpxException], and nothing
/// else, when [content] is too large, is not well-formed XML, or holds fewer
/// than two usable points.
///
/// The document is read in a single pass and the coordinates are folded into
/// running totals as they go by; they are never collected.
GpxRoute parseGpx(String content) {
  if (content.length > gpxMaxInputLength) {
    throw GpxException('This GPX file is too large to import.');
  }

  final reader = _GpxReader();
  try {
    for (final event in parseEvents(content, validateNesting: true)) {
      reader.read(event);
    }
  } on XmlException {
    // The parser's own message is not passed on: it can quote the file.
    throw GpxException('This file is damaged or is not a GPX file.');
  }

  final points = reader.track.count > 0 ? reader.track : reader.route;
  if (points.count == 0) {
    throw GpxException('This file has no track or route in it.');
  }
  if (points.count < 2) {
    throw GpxException('This route needs at least two points.');
  }

  RouteProfile? profile;
  if (points.elevations.length >= 2) {
    final candidate = RouteProfile(
      RouteProfile.downsample(points.elevations, maxPoints: _maxProfilePoints),
    );
    // The profile drops points that do not move along the road, so a file
    // whose points all sit on one spot can still come out too short to use.
    if (candidate.points.length >= 2) profile = candidate;
  }

  return GpxRoute(
    name:
        reader.trackName ??
        reader.routeName ??
        reader.metadataName ??
        reader.fileName,
    distanceKm: points.distanceKm,
    climbM: profile?.totalClimbM ?? 0,
    profile: profile,
    recordedDuration: _durationBetween(points.firstTime, points.lastTime),
    startLatitude: _roundToTenth(points.startLatitude),
    startLongitude: _roundToTenth(points.startLongitude),
    pointCount: points.count,
  );
}

/// The pieces of text the reader collects.
enum _Text { elevation, time, trackName, routeName, metadataName, fileName }

/// Walks the XML events once, keeping only what [GpxRoute] needs.
///
/// Elements are matched by local name, so the GPX 1.0 and 1.1 namespaces,
/// and files that put a prefix on every element, all read the same.
final class _GpxReader {
  final track = _Points();
  final route = _Points();

  String? trackName;
  String? routeName;
  String? metadataName;

  /// GPX 1.0 keeps the file's name directly under the root element.
  String? fileName;

  /// Local names of the elements currently open, outermost first.
  final _open = <String>[];

  /// Where the point being read will go, or null between points.
  _Points? _point;
  int _pointDepth = 0;
  double? _latitude;
  double? _longitude;
  String? _elevation;
  String? _time;

  _Text? _capturing;
  int _captureDepth = 0;

  /// The text of the element being captured. A buffer, not a string joined
  /// piece by piece: a crafted file can split one name into hundreds of
  /// thousands of CDATA sections, and joining them one at a time takes
  /// quadratic time. Capped at [_maxCaptured], far more than a name, a
  /// height or a time needs.
  final _captured = StringBuffer();

  void read(XmlEvent event) {
    switch (event) {
      case XmlStartElementEvent():
        _start(event);
      case XmlEndElementEvent():
        _end();
      case XmlTextEvent():
        _capture(event.value);
      case XmlCDATAEvent():
        _capture(event.value);
    }
  }

  void _capture(String text) {
    if (_capturing == null) return;
    final room = _maxCaptured - _captured.length;
    if (room <= 0) return;
    _captured.write(text.length <= room ? text : text.substring(0, room));
  }

  void _start(XmlStartElementEvent element) {
    final name = element.localName;

    if (_point == null && (name == 'trkpt' || name == 'rtept')) {
      _point = name == 'trkpt' ? track : route;
      _latitude = _coordinate(element, 'lat', 90);
      _longitude = _coordinate(element, 'lon', 180);
      _elevation = null;
      _time = null;
      if (element.isSelfClosing) {
        _finishPoint();
      } else {
        _open.add(name);
        _pointDepth = _open.length;
      }
      return;
    }

    if (element.isSelfClosing) return;
    final parent = _open.isEmpty ? null : _open.last;
    _open.add(name);
    if (_capturing != null) return;

    final _Text? wanted;
    if (_point != null) {
      // Only the point's own children: an extension may carry an <ele> or a
      // <time> of its own further down.
      final isChild = _open.length == _pointDepth + 1;
      wanted = switch (name) {
        'ele' when isChild => _Text.elevation,
        'time' when isChild => _Text.time,
        _ => null,
      };
    } else if (name == 'name') {
      // Waypoints and authors have names too; only these parents count. The
      // first name that is not blank wins.
      wanted = switch (parent) {
        'trk' when trackName == null => _Text.trackName,
        'rte' when routeName == null => _Text.routeName,
        'metadata' when metadataName == null => _Text.metadataName,
        'gpx' when fileName == null => _Text.fileName,
        _ => null,
      };
    } else {
      wanted = null;
    }

    if (wanted != null) {
      _capturing = wanted;
      _captureDepth = _open.length;
      _captured.clear();
    }
  }

  void _end() {
    final capturing = _capturing;
    if (capturing != null && _open.length == _captureDepth) {
      _capturing = null;
      final text = _captured.toString();
      _captured.clear();
      switch (capturing) {
        case _Text.elevation:
          _elevation = text;
        case _Text.time:
          _time = text;
        case _Text.trackName:
          trackName = _cleanName(text);
        case _Text.routeName:
          routeName = _cleanName(text);
        case _Text.metadataName:
          metadataName = _cleanName(text);
        case _Text.fileName:
          fileName = _cleanName(text);
      }
    }

    if (_open.isNotEmpty) _open.removeLast();
    if (_point != null && _open.length < _pointDepth) _finishPoint();
  }

  void _finishPoint() {
    final points = _point!;
    _point = null;
    final latitude = _latitude;
    final longitude = _longitude;
    if (latitude == null || longitude == null) return;
    points.add(latitude, longitude, _parseElevation(_elevation), _time);
  }

  /// A `lat` or `lon` attribute, or null when it is missing, is not a
  /// number, or lies outside plus or minus [limit] degrees.
  static double? _coordinate(
    XmlStartElementEvent element,
    String name,
    double limit,
  ) {
    for (final attribute in element.attributes) {
      if (attribute.name != name) continue;
      final value = double.tryParse(attribute.value);
      if (value == null || !value.isFinite || value.abs() > limit) return null;
      return value;
    }
    return null;
  }
}

/// Running totals for one kind of point (track or route).
///
/// Only the previous point is remembered, to measure the next leg from.
final class _Points {
  int count = 0;
  double distanceKm = 0;
  double? startLatitude;
  double? startLongitude;

  /// Distance along the route and height, for the points that have a height.
  final elevations = <RoutePoint>[];

  /// The raw text of the first and last `<time>` seen. Only these two are
  /// ever parsed, however long the file is.
  String? firstTime;
  String? lastTime;

  double _previousLatitude = 0;
  double _previousLongitude = 0;

  void add(
    double latitude,
    double longitude,
    double? elevationM,
    String? time,
  ) {
    if (count == 0) {
      startLatitude = latitude;
      startLongitude = longitude;
    } else {
      distanceKm += _haversineKm(
        _previousLatitude,
        _previousLongitude,
        latitude,
        longitude,
      );
    }
    _previousLatitude = latitude;
    _previousLongitude = longitude;
    count++;

    if (elevationM != null) elevations.add(RoutePoint(distanceKm, elevationM));
    if (time != null) {
      firstTime ??= time;
      lastTime = time;
    }
  }
}

double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
  const toRadians = math.pi / 180;
  final phi1 = lat1 * toRadians;
  final phi2 = lat2 * toRadians;
  final sinHalfPhi = math.sin((phi2 - phi1) / 2);
  final sinHalfLambda = math.sin((lon2 - lon1) * toRadians / 2);
  final a =
      sinHalfPhi * sinHalfPhi +
      math.cos(phi1) * math.cos(phi2) * sinHalfLambda * sinHalfLambda;
  // Rounding can push `a` a hair past 1 for points on opposite sides of the
  // globe, and asin of that is not a number.
  return 2 * _earthRadiusKm * math.asin(math.min(1.0, math.sqrt(a)));
}

/// An `<ele>` value in metres, or null when it is not a height the profile
/// can use. Some devices write a placeholder such as -32768 when they have
/// no reading.
double? _parseElevation(String? text) {
  if (text == null) return null;
  final value = double.tryParse(text);
  if (value == null || !value.isFinite) return null;
  if (value < _minElevationM || value > _maxElevationM) return null;
  return value;
}

Duration? _durationBetween(String? firstText, String? lastText) {
  final first = _parseTime(firstText);
  final last = _parseTime(lastText);
  if (first == null || last == null) return null;
  final elapsed = last.difference(first);
  return elapsed > Duration.zero ? elapsed : null;
}

DateTime? _parseTime(String? text) {
  if (text == null) return null;
  final parsed = DateTime.tryParse(text.trim());
  if (parsed == null || parsed.isUtc) return parsed;
  // GPX times are UTC. One written without a zone would be read in the
  // phone's own zone, and a daylight-saving change in the middle of the ride
  // would then move the duration by an hour.
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
    parsed.millisecond,
    parsed.microsecond,
  );
}

/// Characters a plan name may not hold: the database rejects control
/// characters and angle brackets. They become a space, and so does any run
/// of whitespace, so a name wrapped over several lines reads as one line.
final RegExp _unsafeInName = RegExp(r'[\s\u0000-\u001F\u007F-\u009F<>]+');

String? _cleanName(String raw) {
  var name = raw.replaceAll(_unsafeInName, ' ').trim();
  if (name.isEmpty) return null;
  if (name.length > _maxNameLength) {
    var end = _maxNameLength;
    // Never cut an emoji (a surrogate pair) in half: the lone half that is
    // left is not valid text.
    final last = name.codeUnitAt(end - 1);
    if (last >= 0xD800 && last <= 0xDBFF) end--;
    name = name.substring(0, end).trimRight();
  }
  return name;
}

double? _roundToTenth(double? degrees) {
  if (degrees == null) return null;
  final rounded = (degrees * 10).roundToDouble() / 10;
  // Not "-0.0", which is what a point just south of the equator rounds to.
  return rounded == 0 ? 0.0 : rounded;
}
