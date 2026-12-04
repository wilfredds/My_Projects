import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/data/gpx_parser.dart';

// Distances in this file were worked out separately from the parser, with
// the haversine formula on a sphere of radius 6371.0088 km. On that sphere
// one degree of latitude is 6371.0088 * pi / 180 = 111.19508 km.
const double _kmPerDegreeOfLatitude = 111.19508;

/// Within half a percent of [expectedKm].
Matcher _aboutKm(double expectedKm) => closeTo(expectedKm, expectedKm * 0.005);

String _gpx11(String body) =>
    '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="test" xmlns="http://www.topografix.com/GPX/1/1">
$body
</gpx>''';

/// A track of points one hundredth of a degree apart, going north.
String _northboundTrack(int points, {String name = ''}) {
  final body = StringBuffer('<trk>$name<trkseg>');
  for (var i = 0; i < points; i++) {
    body.write('<trkpt lat="${(i * 0.01).toStringAsFixed(2)}" lon="10"/>');
  }
  body.write('</trkseg></trk>');
  return _gpx11(body.toString());
}

final Matcher _throwsGpxException = throwsA(isA<GpxException>());

void main() {
  group('a GPX 1.1 track', () {
    // Five points north-east of Manila. Leg lengths by hand: 1.000756,
    // 1.076003, 1.629052 and 2.223902 km, 5.929713 km in all.
    final route = parseGpx('''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="A Bike Computer"
     xmlns="http://www.topografix.com/GPX/1/1"
     xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
     xsi:schemaLocation="http://www.topografix.com/GPX/1/1 http://www.topografix.com/GPX/1/1/gpx.xsd">
  <metadata>
    <name>export-2026-11-01.gpx</name>
    <author><name>A Rider</name></author>
    <time>2026-11-02T01:00:00Z</time>
  </metadata>
  <wpt lat="14.7" lon="121.2"><ele>999</ele><name>Cafe</name></wpt>
  <trk>
    <name>  Antipolo Climb
    </name>
    <trkseg>
      <trkpt lat="14.59951" lon="120.98422"><ele>10.0</ele><time>2026-11-01T22:00:00Z</time></trkpt>
      <trkpt lat="14.60851" lon="120.98422"><ele>30.0</ele><time>2026-11-01T22:09:00Z</time></trkpt>
      <trkpt lat="14.60851" lon="120.99422"><ele>31.0</ele><time>2026-11-01T22:17:00Z</time></trkpt>
      <trkpt lat="14.61951" lon="121.00422"><ele>25.0</ele><time>2026-11-01T22:28:00Z</time></trkpt>
      <trkpt lat="14.63951" lon="121.00422"><ele>60.0</ele><time>2026-11-01T22:40:30Z</time></trkpt>
    </trkseg>
  </trk>
</gpx>''');

    test('measures the distance by haversine', () {
      expect(route.distanceKm, _aboutKm(5.929713));
      expect(route.pointCount, 5);
    });

    test('takes the name from the track, trimmed', () {
      expect(route.name, 'Antipolo Climb');
    });

    test('builds an elevation profile and totals the climbing', () {
      final profile = route.profile!;
      expect(profile.points, hasLength(5));
      expect(profile.points.first.km, 0);
      expect(profile.points.first.elevationM, 10);
      expect(profile.points[1].km, _aboutKm(1.000756));
      expect(profile.lengthKm, _aboutKm(5.929713));
      // 10 to 30 is 20 m, the 1 m ripple to 31 is ignored, and 25 to 60 is
      // another 35 m.
      expect(route.climbM, 55);
      expect(route.climbM, profile.totalClimbM);
    });

    test('measures the recorded time from first point to last', () {
      expect(route.recordedDuration, const Duration(minutes: 40, seconds: 30));
    });

    test('keeps only a rounded start position', () {
      expect(route.startLatitude, 14.6);
      expect(route.startLongitude, 121.0);
    });
  });

  group('which points are read', () {
    test('element names match by local name, whatever the prefix', () {
      // GPX 1.0 namespace, bound to a prefix on every element.
      final route = parseGpx('''
<?xml version="1.0"?>
<g:gpx version="1.0" creator="test" xmlns:g="http://www.topografix.com/GPX/1/0">
  <g:name>Old File</g:name>
  <g:trk>
    <g:trkseg>
      <g:trkpt lat="0.00" lon="10"><g:ele>5</g:ele></g:trkpt>
      <g:trkpt lat="0.03" lon="10"><g:ele>45</g:ele></g:trkpt>
    </g:trkseg>
  </g:trk>
</g:gpx>''');

      expect(route.pointCount, 2);
      expect(route.distanceKm, _aboutKm(0.03 * _kmPerDegreeOfLatitude));
      expect(route.climbM, 40);
      expect(route.name, 'Old File');
    });

    test('a byte-order mark, comments and sensor extensions are harmless', () {
      final route = parseGpx(
        '\u{FEFF}<?xml version="1.0" encoding="UTF-8"?>\r\n'
        '<!DOCTYPE gpx>\r\n'
        '<!-- exported by a bike computer -->\r\n'
        '<gpx version="1.1" creator="test"'
        ' xmlns="http://www.topografix.com/GPX/1/1"'
        ' xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1">\r\n'
        '<trk><type>cycling</type><trkseg>\r\n'
        '<trkpt lat="0.00" lon="10"><!-- start --><ele>5</ele>'
        '<time>2026-11-01T22:00:00.000Z</time>'
        '<extensions><gpxtpx:TrackPointExtension>'
        '<gpxtpx:atemp>29.0</gpxtpx:atemp><gpxtpx:hr>131</gpxtpx:hr>'
        '</gpxtpx:TrackPointExtension></extensions></trkpt>\r\n'
        '<trkpt lat="0.01" lon="10"><ele>9</ele>'
        '<time>2026-11-01T22:03:00.000Z</time>'
        '<extensions><gpxtpx:TrackPointExtension>'
        '<gpxtpx:atemp>29.0</gpxtpx:atemp><gpxtpx:hr>140</gpxtpx:hr>'
        '</gpxtpx:TrackPointExtension></extensions></trkpt>\r\n'
        '</trkseg></trk></gpx>\r\n',
      );

      expect(route.pointCount, 2);
      expect(route.distanceKm, _aboutKm(0.01 * _kmPerDegreeOfLatitude));
      expect(route.climbM, 4);
      expect(route.recordedDuration, const Duration(minutes: 3));
      expect(route.name, isNull);
    });

    test('every track and segment is joined in document order', () {
      final route = parseGpx(
        _gpx11('''
<trk><name>Day One</name>
  <trkseg><trkpt lat="0.00" lon="10"/><trkpt lat="0.01" lon="10"/></trkseg>
  <trkseg><trkpt lat="0.02" lon="10"/><trkpt lat="0.03" lon="10"/></trkseg>
</trk>
<trk><name>Day Two</name>
  <trkseg>
    <trkpt lat="0.04" lon="10"/><trkpt lat="0.05" lon="10"/><trkpt lat="0.06" lon="10"/>
  </trkseg>
</trk>'''),
      );

      expect(route.pointCount, 7);
      // Six hundredths of a degree end to end, so the gaps between segments
      // are counted as ridden.
      expect(route.distanceKm, _aboutKm(0.06 * _kmPerDegreeOfLatitude));
      expect(route.name, 'Day One');
      expect(route.startLatitude, 0.0);
      expect(route.startLongitude, 10.0);
    });

    test('route points are used when there are no track points', () {
      final route = parseGpx(
        _gpx11('''
<metadata><name>Metadata Name</name></metadata>
<rte>
  <name>Sunday Loop</name>
  <rtept lat="0.00" lon="10"><ele>100</ele><name>Start</name></rtept>
  <rtept lat="0.02" lon="10"><ele>130</ele></rtept>
  <rtept lat="0.03" lon="10"><ele>120</ele></rtept>
</rte>'''),
      );

      expect(route.pointCount, 3);
      expect(route.distanceKm, _aboutKm(0.03 * _kmPerDegreeOfLatitude));
      expect(route.climbM, 30);
      expect(route.profile!.points, hasLength(3));
      expect(route.name, 'Sunday Loop');
      expect(route.recordedDuration, isNull);
    });

    test('track points win when a file has both', () {
      final route = parseGpx(
        _gpx11(
          '''
<rte>
  <rtept lat="50.0" lon="-3.0"/><rtept lat="50.5" lon="-3.0"/><rtept lat="51.0" lon="-3.0"/>
</rte>
<trk><trkseg><trkpt lat="0.00" lon="10"/><trkpt lat="0.01" lon="10"/></trkseg></trk>''',
        ),
      );

      expect(route.pointCount, 2);
      expect(route.distanceKm, _aboutKm(0.01 * _kmPerDegreeOfLatitude));
      expect(route.startLatitude, 0.0);
    });

    test('points with an unusable position are skipped', () {
      final route = parseGpx(
        _gpx11('''
<trk><trkseg>
  <trkpt lat="10.00" lon="20.0"/>
  <trkpt lon="20.0"/>
  <trkpt lat="10.5"/>
  <trkpt lat="north" lon="20.0"/>
  <trkpt lat="10.5" lon=""/>
  <trkpt lat="10,5" lon="20.0"/>
  <trkpt lat="NaN" lon="20.0"/>
  <trkpt lat="10.5" lon="Infinity"/>
  <trkpt lat="90.01" lon="20.0"/>
  <trkpt lat="-91" lon="20.0"/>
  <trkpt lat="10.5" lon="180.5"/>
  <trkpt lat="10.5" lon="-181"/>
  <trkpt lat="10.01" lon="20.0"/>
  <trkpt lat="10.02" lon="20.0"/>
</trkseg></trk>'''),
      );

      expect(route.pointCount, 3);
      // Had any of the points at latitude 10.5 been kept, this would be over
      // a hundred kilometres.
      expect(route.distanceKm, _aboutKm(0.02 * _kmPerDegreeOfLatitude));
    });

    test('the poles and the antimeridian are valid positions', () {
      final poles = parseGpx(
        _gpx11(
          '<trk><trkseg><trkpt lat="90" lon="180"/><trkpt lat="-90" lon="-180"/></trkseg></trk>',
        ),
      );
      expect(poles.distanceKm, _aboutKm(180 * _kmPerDegreeOfLatitude));

      // Two hundredths of a degree of longitude on the equator, crossing
      // from 179.99 east to 179.99 west: the short way round.
      final dateline = parseGpx(
        _gpx11(
          '<trk><trkseg><trkpt lat="0" lon="179.99"/><trkpt lat="0" lon="-179.99"/></trkseg></trk>',
        ),
      );
      expect(dateline.distanceKm, _aboutKm(0.02 * _kmPerDegreeOfLatitude));
    });
  });

  group('elevation', () {
    test('a file without elevation has no profile and no climb', () {
      final route = parseGpx(_northboundTrack(4));

      expect(route.profile, isNull);
      expect(route.climbM, 0);
      expect(route.pointCount, 4);
      expect(route.distanceKm, _aboutKm(0.03 * _kmPerDegreeOfLatitude));
    });

    test('a single point with elevation is not a profile', () {
      final route = parseGpx(
        _gpx11('''
<trk><trkseg>
  <trkpt lat="0.00" lon="10"><ele>100</ele></trkpt>
  <trkpt lat="0.01" lon="10"/>
</trkseg></trk>'''),
      );

      expect(route.profile, isNull);
      expect(route.climbM, 0);
    });

    test('points without a usable elevation still advance the distance', () {
      final route = parseGpx(
        _gpx11('''
<trk><trkseg>
  <trkpt lat="0.00" lon="10"><ele>100</ele></trkpt>
  <trkpt lat="0.01" lon="10"/>
  <trkpt lat="0.02" lon="10"><ele>unknown</ele></trkpt>
  <trkpt lat="0.03" lon="10"><ele>-32768</ele></trkpt>
  <trkpt lat="0.04" lon="10"><ele>9000.5</ele></trkpt>
  <trkpt lat="0.05" lon="10"><ele>NaN</ele></trkpt>
  <trkpt lat="0.06" lon="10"><ele/></trkpt>
  <trkpt lat="0.07" lon="10"><extensions><ele>5000</ele></extensions></trkpt>
  <trkpt lat="0.08" lon="10"><ele> 150.0 </ele></trkpt>
</trkseg></trk>'''),
      );

      expect(route.pointCount, 9);
      expect(route.distanceKm, _aboutKm(0.08 * _kmPerDegreeOfLatitude));
      final profile = route.profile!;
      expect(profile.points, hasLength(2));
      expect(profile.points.first.km, 0);
      expect(profile.points.first.elevationM, 100);
      // The second height sits at the full distance, not one step along.
      expect(profile.points.last.km, _aboutKm(0.08 * _kmPerDegreeOfLatitude));
      expect(profile.points.last.elevationM, 150);
      expect(route.climbM, 50);
    });

    test('the lowest and highest heights allowed are kept', () {
      final route = parseGpx(
        _gpx11('''
<trk><trkseg>
  <trkpt lat="0.00" lon="10"><ele>-500</ele></trkpt>
  <trkpt lat="0.01" lon="10"><ele>9000</ele></trkpt>
</trkseg></trk>'''),
      );

      expect(route.profile!.points.map((p) => p.elevationM), [-500, 9000]);
    });

    test('points stacked on one spot do not make a profile', () {
      final route = parseGpx(
        _gpx11('''
<trk><trkseg>
  <trkpt lat="14.6" lon="121.0"><ele>20</ele></trkpt>
  <trkpt lat="14.6" lon="121.0"><ele>40</ele></trkpt>
</trkseg></trk>'''),
      );

      expect(route.pointCount, 2);
      expect(route.distanceKm, 0);
      expect(route.profile, isNull);
      expect(route.climbM, 0);
    });
  });

  group('name', () {
    test('falls back to the route, then to the file', () {
      final fromRoute = parseGpx(
        _gpx11(
          '''
<metadata><name>From Metadata</name></metadata>
<rte><name>From Route</name></rte>
<trk><name>   </name><trkseg><trkpt lat="0" lon="10"/><trkpt lat="0.01" lon="10"/></trkseg></trk>''',
        ),
      );
      expect(fromRoute.name, 'From Route');

      final fromMetadata = parseGpx(
        _gpx11(
          '''
<metadata><name>From Metadata</name></metadata>
<trk><name/><trkseg><trkpt lat="0" lon="10"/><trkpt lat="0.01" lon="10"/></trkseg></trk>''',
        ),
      );
      expect(fromMetadata.name, 'From Metadata');
    });

    test('is null when the file gives none', () {
      expect(parseGpx(_northboundTrack(2)).name, isNull);
      expect(
        parseGpx(_northboundTrack(2, name: '<name> \n </name>')).name,
        isNull,
      );
    });

    test('ignores the names of waypoints, points and authors', () {
      final route = parseGpx(
        _gpx11('''
<metadata><author><name>A Rider</name></author></metadata>
<wpt lat="1" lon="1"><name>Cafe</name></wpt>
<trk><trkseg>
  <trkpt lat="0" lon="10"><name>Start</name></trkpt>
  <trkpt lat="0.01" lon="10"/>
</trkseg></trk>'''),
      );

      expect(route.name, isNull);
    });

    test('reads CDATA and entities', () {
      expect(
        parseGpx(
          _northboundTrack(2, name: '<name><![CDATA[Tagaytay & Back]]></name>'),
        ).name,
        'Tagaytay & Back',
      );
      expect(
        parseGpx(_northboundTrack(2, name: '<name>Tagaytay &amp; Back</name>'))
            .name,
        'Tagaytay & Back',
      );
    });

    test('is cut to 80 characters', () {
      final long = 'Long ride ' * 20;
      final name = parseGpx(_northboundTrack(2, name: '<name>$long</name>'))
          .name!;

      expect(name.length, lessThanOrEqualTo(80));
      expect(long, startsWith(name));
      expect(name, name.trim());

      final exactly80 = 'x' * 80;
      expect(
        parseGpx(_northboundTrack(2, name: '<name>$exactly80</name>')).name,
        exactly80,
      );
    });

    test('is never cut through the middle of an emoji', () {
      // 79 letters, then an emoji that takes two UTF-16 code units: cutting
      // at 80 would leave half of it.
      final name = parseGpx(
        _northboundTrack(2, name: '<name>${'x' * 79}\u{1F6B4} more</name>'),
      ).name;

      expect(name, 'x' * 79);
    });

    test('is one line, without characters the database refuses', () {
      final name = parseGpx(
        _northboundTrack(
          2,
          name: '<name>Morning\n\t  Ride &lt;b&gt;fast&lt;/b&gt;&#7;</name>',
        ),
      ).name;

      expect(name, 'Morning Ride b fast /b');
    });
  });

  group('recorded duration', () {
    String timed(String first, String last) => _gpx11('''
<metadata><time>2020-01-01T00:00:00Z</time></metadata>
<trk><trkseg>
  <trkpt lat="0.00" lon="10">$first</trkpt>
  <trkpt lat="0.01" lon="10"/>
  <trkpt lat="0.02" lon="10">$last</trkpt>
</trkseg></trk>''');

    test('is null for a planned route with no times', () {
      expect(parseGpx(timed('', '')).recordedDuration, isNull);
    });

    test('is null when only one point has a time', () {
      expect(
        parseGpx(timed('<time>2026-11-01T22:00:00Z</time>', ''))
            .recordedDuration,
        isNull,
      );
    });

    test('is null when the times run backwards or stand still', () {
      expect(
        parseGpx(
          timed(
            '<time>2026-11-01T23:00:00Z</time>',
            '<time>2026-11-01T22:00:00Z</time>',
          ),
        ).recordedDuration,
        isNull,
      );
      expect(
        parseGpx(
          timed(
            '<time>2026-11-01T22:00:00Z</time>',
            '<time>2026-11-01T22:00:00Z</time>',
          ),
        ).recordedDuration,
        isNull,
      );
    });

    test('is null when a time cannot be read', () {
      expect(
        parseGpx(
          timed('<time>yesterday</time>', '<time>2026-11-01T22:00:00Z</time>'),
        ).recordedDuration,
        isNull,
      );
      expect(
        parseGpx(timed('<time>2026-11-01T22:00:00Z</time>', '<time></time>'))
            .recordedDuration,
        isNull,
      );
    });

    test('understands fractions of a second and zone offsets', () {
      expect(
        parseGpx(
          timed(
            '<time> 2026-11-02T06:00:00.250+08:00 </time>',
            '<time>2026-11-01T23:30:00.750Z</time>',
          ),
        ).recordedDuration,
        const Duration(hours: 1, minutes: 30, milliseconds: 500),
      );
    });

    test('treats a time with no zone as UTC', () {
      expect(
        parseGpx(
          timed(
            '<time>2026-03-29T00:30:00</time>',
            '<time>2026-03-29T04:30:00</time>',
          ),
        ).recordedDuration,
        const Duration(hours: 4),
      );
    });
  });

  group('files that cannot be used', () {
    test('malformed XML', () {
      const point = '<trkpt lat="0" lon="10"/><trkpt lat="0.01" lon="10"/>';
      final malformed = {
        'cut off part way': '<gpx><trk><trkseg>$point',
        'cut off inside a tag': '<gpx><trk><trkseg>$point<trkpt lat="0.02',
        'mismatched closing tag':
            '<gpx><trk><trkseg>$point</trk></trkseg></gpx>',
        'stray closing tag':
            '<gpx><trk><trkseg>$point</trkseg></trk></gpx></gpx>',
        'unquoted attribute':
            '<gpx><trk><trkseg>$point<trkpt lat=1 lon=2/></trkseg></trk></gpx>',
        'bare angle bracket':
            '<gpx><trk><trkseg>$point < </trkseg></trk></gpx>',
      };

      for (final MapEntry(key: reason, value: content) in malformed.entries) {
        expect(() => parseGpx(content), _throwsGpxException, reason: reason);
      }
    });

    test('an empty file, or one that is not GPX', () {
      expect(() => parseGpx(''), _throwsGpxException);
      expect(() => parseGpx('  \n\t '), _throwsGpxException);
      expect(() => parseGpx('just some text'), _throwsGpxException);
      expect(
        () => parseGpx('{"type": "FeatureCollection"}'),
        _throwsGpxException,
      );
      expect(() => parseGpx(_gpx11('')), _throwsGpxException);
      expect(
        () => parseGpx(_gpx11('<wpt lat="1" lon="1"/><wpt lat="2" lon="2"/>')),
        _throwsGpxException,
      );
      expect(
        () => parseGpx(_gpx11('<trk><trkseg/></trk>')),
        _throwsGpxException,
      );
    });

    test('a single point', () {
      expect(() => parseGpx(_northboundTrack(1)), _throwsGpxException);
      expect(
        () => parseGpx(_gpx11('<rte><rtept lat="1" lon="1"/></rte>')),
        _throwsGpxException,
      );
      // Two points, but only one of them usable.
      expect(
        () => parseGpx(
          _gpx11(
            '<trk><trkseg><trkpt lat="1" lon="1"/><trkpt lat="95" lon="1"/></trkseg></trk>',
          ),
        ),
        _throwsGpxException,
      );
    });

    test('input over 20 MB of characters is refused before it is parsed', () {
      expect(gpxMaxInputLength, 20 * 1024 * 1024);
      final valid = _northboundTrack(3);

      // Trailing whitespace keeps the document well-formed, so the only
      // thing wrong with the second one is its size.
      final atTheLimit = valid.padRight(gpxMaxInputLength);
      expect(atTheLimit.length, gpxMaxInputLength);
      expect(parseGpx(atTheLimit).pointCount, 3);

      final overTheLimit = valid.padRight(gpxMaxInputLength + 1);
      expect(() => parseGpx(overTheLimit), _throwsGpxException);
    });

    test('the error says what is wrong without quoting the file', () {
      Object? caught;
      try {
        parseGpx('<gpx><trk><trkseg><trkpt lat="14.59951" lon="120.98422">');
      } on GpxException catch (e) {
        caught = e;
      }

      expect(caught, isA<GpxException>());
      final error = caught! as GpxException;
      expect(error.message, isNotEmpty);
      expect(error.toString(), 'GpxException: ${error.message}');
      expect(error.toString(), isNot(contains('14.5')));
      expect(error.toString(), isNot(contains('120.9')));
    });
  });

  test('a 50,000 point track is read quickly and thinned to 600 points', () {
    const count = 50000;
    final started = DateTime.utc(2026, 11, 1, 22);
    final file = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<gpx version="1.1" creator="test" xmlns="http://www.topografix.com/GPX/1/1">\n'
      '<trk><name>Long Day</name><trkseg>\n',
    );
    for (var i = 0; i < count; i++) {
      final lat = (14.5 + i * 0.00002).toStringAsFixed(6);
      final lon = (121.0 + i * 0.00001).toStringAsFixed(6);
      final ele = (100 + 80 * math.sin(i / 900)).toStringAsFixed(1);
      final time = started.add(Duration(seconds: i)).toIso8601String();
      file.write(
        '<trkpt lat="$lat" lon="$lon"><ele>$ele</ele><time>$time</time></trkpt>\n',
      );
    }
    file.write('</trkseg></trk></gpx>\n');
    final content = file.toString();

    final stopwatch = Stopwatch()..start();
    final route = parseGpx(content);
    stopwatch.stop();

    expect(route.pointCount, count);
    // The legs add up to 123.4815 km.
    expect(route.distanceKm, _aboutKm(123.4815));
    expect(route.recordedDuration, const Duration(seconds: count - 1));
    expect(route.startLatitude, 14.5);
    expect(route.startLongitude, 121.0);

    final profile = route.profile!;
    expect(profile.points.length, lessThanOrEqualTo(600));
    expect(profile.points.length, greaterThan(500));
    expect(profile.lengthKm, _aboutKm(123.4815));
    // At full resolution the climbing is 1372 m; thinning to 600 points
    // shaves a little off each summit.
    expect(route.climbM, closeTo(1372, 30));

    // It should take a fraction of a second. The bound is loose so a busy
    // test machine does not fail it, but anything that is not a linear pass
    // over the points would miss it by a long way.
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  group('privacy', () {
    // The product promise is that an imported route cannot give away where
    // the rider lives. Nothing in a GpxRoute carries the track's
    // coordinates; the one position kept is the start, to one decimal place
    // (about 11 km), for the weather lookup. Do not loosen these tests to
    // make room for a "show it on a map" field.
    bool hasOneDecimal(double value) =>
        double.parse(value.toStringAsFixed(1)) == value;

    test('the start position is rounded to one decimal place', () {
      final route = parseGpx(
        _gpx11('''
<trk><trkseg>
  <trkpt lat="14.5547291" lon="121.0244452"><ele>12</ele></trkpt>
  <trkpt lat="14.5651038" lon="121.0368117"><ele>15</ele></trkpt>
</trkseg></trk>'''),
      );

      expect(route.startLatitude, 14.6);
      expect(route.startLongitude, 121.0);
      expect(hasOneDecimal(route.startLatitude!), isTrue);
      expect(hasOneDecimal(route.startLongitude!), isTrue);
    });

    test('rounding holds in every hemisphere', () {
      GpxRoute startingAt(String lat, String lon) => parseGpx(
        _gpx11(
          '<trk><trkseg><trkpt lat="$lat" lon="$lon"/><trkpt lat="1" lon="1"/></trkseg></trk>',
        ),
      );

      final south = startingAt('-33.868820', '151.209296');
      expect(south.startLatitude, -33.9);
      expect(south.startLongitude, 151.2);

      final west = startingAt('40.712776', '-74.005974');
      expect(west.startLatitude, 40.7);
      expect(west.startLongitude, -74.0);

      // Just south-west of 0, 0: plain zero, not "-0.0".
      final origin = startingAt('-0.0312', '-0.0499');
      expect(origin.startLatitude!.toStringAsFixed(1), '0.0');
      expect(origin.startLongitude!.toStringAsFixed(1), '0.0');
      expect(origin.startLatitude!.isNegative, isFalse);
      expect(origin.startLongitude!.isNegative, isFalse);
    });

    test('the profile holds distance and height, never position', () {
      final route = parseGpx(
        _gpx11('''
<trk><trkseg>
  <trkpt lat="14.5547291" lon="121.0244452"><ele>12</ele></trkpt>
  <trkpt lat="14.5651038" lon="121.0368117"><ele>15</ele></trkpt>
</trkseg></trk>'''),
      );

      final stored = route.profile!.toJson();
      expect(stored, hasLength(2));
      expect(stored.every((pair) => pair.length == 2), isTrue);
      expect(stored.first, [0.0, 12.0]);
      expect(stored.last.first, lessThan(2));
      expect(stored.last.last, 15.0);
    });
  });

  group('a crafted file', () {
    test('a name split into many pieces does not stall the import', () {
      // 120,000 CDATA sections in one <name>: with text joined piece by
      // piece this took minutes; it should take well under a second.
      final name = StringBuffer('<name>Long');
      for (var i = 0; i < 120000; i++) {
        name.write('<![CDATA[ abcdef]]>');
      }
      name.write('</name>');
      final file = _northboundTrack(3, name: name.toString());
      expect(file.length, lessThan(gpxMaxInputLength));

      final watch = Stopwatch()..start();
      final route = parseGpx(file);
      watch.stop();
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(route.name, startsWith('Long abcdef abcdef'));
      expect(route.name!.length, lessThanOrEqualTo(80));
      expect(route.distanceKm, _aboutKm(2 * _kmPerDegreeOfLatitude / 100));
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('an elevation split into pieces still reads', () {
      final route = parseGpx(
        _gpx11('''
<trk><trkseg>
  <trkpt lat="14.0" lon="121.0"><ele>1<![CDATA[2]]>0</ele></trkpt>
  <trkpt lat="14.01" lon="121.0"><ele>1<!-- x -->50</ele></trkpt>
</trkseg></trk>'''),
      );
      expect(route.climbM, closeTo(30, 0.001));
    });
  });
}
