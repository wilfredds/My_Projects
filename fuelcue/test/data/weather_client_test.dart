import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/data/weather_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

int _epoch(DateTime time) => time.toUtc().millisecondsSinceEpoch ~/ 1000;

double _round1(double value) => (value * 10).roundToDouble() / 10;

/// What the client should make of one forecast hour.
double _heat(num temperatureC, num humidityPct) => _round1(
  Heat.indexC(
    temperatureC: temperatureC.toDouble(),
    relativeHumidityPct: humidityPct.toDouble(),
  ),
);

/// A reply in Open-Meteo's shape, with the extra fields it really sends.
String _reply({
  required List<Object?> time,
  required List<Object?> temperature,
  required List<Object?> humidity,
}) => jsonEncode({
  'latitude': 14.625,
  'longitude': 121.0,
  'utc_offset_seconds': 0,
  'timezone': 'GMT',
  'hourly_units': {
    'time': 'unixtime',
    'temperature_2m': '°C',
    'relative_humidity_2m': '%',
  },
  'hourly': {
    'time': time,
    'temperature_2m': temperature,
    'relative_humidity_2m': humidity,
  },
});

/// Forty-eight forecast hours from midnight UTC on 4 December 2026.
final DateTime _firstHour = DateTime.utc(2026, 12, 4);
final List<int> _hours = [
  for (var h = 0; h < 48; h++) _epoch(_firstHour.add(Duration(hours: h))),
];
final List<double> _temperatures = [
  for (var h = 0; h < 48; h++) 24 + (h % 24) * 0.5,
];
final List<int> _humidities = [for (var h = 0; h < 48; h++) 55 + (h % 9) * 5];

String _twoDayReply() =>
    _reply(time: _hours, temperature: _temperatures, humidity: _humidities);

/// A ride from 22:30 UTC on the 4th (06:30 the next morning in Manila).
final DateTime _start = DateTime.utc(2026, 12, 4, 22, 30);
const Duration _threeHours = Duration(hours: 3);

/// [body] the way the service sends it: UTF-8, and labelled as such.
http.Response _json(String body, {int status = 200}) => http.Response.bytes(
  utf8.encode(body),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

/// A client whose server always answers with [body].
WeatherClient _answering(String body, {int status = 200}) =>
    WeatherClient(client: MockClient((_) async => _json(body, status: status)));

Future<List<HeatPoint>> _fetch(
  WeatherClient client, {
  double latitude = 14.5995,
  double longitude = 120.9842,
  DateTime? start,
  Duration duration = _threeHours,
}) => client.heatForecast(
  latitude: latitude,
  longitude: longitude,
  start: start ?? _start,
  duration: duration,
);

/// The failure, after checking it is a [WeatherException] with a message
/// that is safe to show: no address, no position.
Future<WeatherException> _failure(Future<List<HeatPoint>> request) async {
  Object? caught;
  try {
    await request;
  } catch (error) {
    caught = error;
  }
  expect(caught, isA<WeatherException>());
  final failure = caught! as WeatherException;
  expect(failure.message, isNotEmpty);
  for (final leak in [
    'http',
    'open-meteo',
    'latitude',
    '14.',
    '120.',
    '121.',
  ]) {
    expect(failure.message, isNot(contains(leak)));
    expect(failure.toString(), isNot(contains(leak)));
  }
  return failure;
}

class _CloseTrackingClient extends http.BaseClient {
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      throw UnimplementedError();

  @override
  void close() => closed = true;
}

void main() {
  group('the request', () {
    Future<http.Request> requestFor({
      double latitude = 14.5995,
      double longitude = 120.9842,
      DateTime? start,
      Duration duration = _threeHours,
      Uri? endpoint,
    }) async {
      final requests = <http.Request>[];
      final client = WeatherClient(
        endpoint: endpoint,
        client: MockClient((request) async {
          requests.add(request);
          return _json(_twoDayReply());
        }),
      );
      // Some of these ask about other days, where the canned reply has no
      // hours; only the request matters here.
      try {
        await _fetch(
          client,
          latitude: latitude,
          longitude: longitude,
          start: start,
          duration: duration,
        );
      } on WeatherException {
        // Expected for the other days.
      }
      expect(requests, hasLength(1));
      return requests.single;
    }

    test(
      'goes to Open-Meteo with coordinates rounded to one decimal',
      () async {
        final request = await requestFor();

        expect(request.method, 'GET');
        expect(request.url.scheme, 'https');
        expect(request.url.host, 'api.open-meteo.com');
        expect(request.url.path, '/v1/forecast');
        expect(request.url.hasFragment, isFalse);
        // Exactly these parameters and no others.
        expect(request.url.queryParameters, {
          'latitude': '14.6',
          'longitude': '121.0',
          'hourly': 'temperature_2m,relative_humidity_2m',
          'timeformat': 'unixtime',
          'timezone': 'UTC',
          'start_date': '2026-12-04',
          'end_date': '2026-12-05',
        });
        expect(
          request.url.query,
          'latitude=14.6&longitude=121.0'
          '&hourly=temperature_2m,relative_humidity_2m'
          '&timeformat=unixtime&timezone=UTC'
          '&start_date=2026-12-04&end_date=2026-12-05',
        );
      },
    );

    test('never carries the precise position', () async {
      final request = await requestFor(
        latitude: 14.5547291,
        longitude: 121.0244452,
      );

      expect(request.url.queryParameters['latitude'], '14.6');
      expect(request.url.queryParameters['longitude'], '121.0');
      final everythingSent =
          '${request.url} ${request.headers} ${request.body}';
      expect(everythingSent, isNot(contains('14.55')));
      expect(everythingSent, isNot(contains('121.02')));
    });

    test(
      'sends a User-Agent and nothing else that identifies anyone',
      () async {
        final request = await requestFor();

        expect(request.headers, {'User-Agent': 'fuelcue-app'});
        expect(request.body, isEmpty);
      },
    );

    test('formats every coordinate with exactly one decimal', () async {
      Future<(String?, String?)> sent(double latitude, double longitude) async {
        final request = await requestFor(
          latitude: latitude,
          longitude: longitude,
        );
        final query = request.url.queryParameters;
        return (query['latitude'], query['longitude']);
      }

      expect(await sent(7, 125), ('7.0', '125.0'));
      expect(await sent(-33.86882, 151.209296), ('-33.9', '151.2'));
      expect(await sent(40.712776, -74.005974), ('40.7', '-74.0'));
      expect(await sent(89.96, -179.96), ('90.0', '-180.0'));
      expect(await sent(-90, 180), ('-90.0', '180.0'));
      // Just south-west of 0, 0: plain zero, not "-0.0".
      expect(await sent(-0.04, -0.049), ('0.0', '0.0'));
    });

    test(
      'asks for the UTC dates from six hours before to one hour after',
      () async {
        Future<(String?, String?)> dates(
          DateTime start,
          Duration duration,
        ) async {
          final request = await requestFor(start: start, duration: duration);
          final query = request.url.queryParameters;
          return (query['start_date'], query['end_date']);
        }

        // Entirely inside one UTC day.
        expect(await dates(DateTime.utc(2026, 12, 4, 10), _threeHours), (
          '2026-12-04',
          '2026-12-04',
        ));
        // Six hours before 03:00 is the previous day.
        expect(await dates(DateTime.utc(2026, 12, 5, 3), _threeHours), (
          '2026-12-04',
          '2026-12-05',
        ));
        // 06:00 exactly: the window opens at midnight, still the same day.
        expect(await dates(DateTime.utc(2026, 12, 5, 6), _threeHours), (
          '2026-12-05',
          '2026-12-05',
        ));
        // A 24 hour ride across new year: 20:00 plus 24 plus 1.
        expect(
          await dates(
            DateTime.utc(2026, 12, 31, 20),
            const Duration(hours: 24),
          ),
          ('2026-12-31', '2027-01-01'),
        );
        // Single-digit months and days are padded.
        expect(await dates(DateTime.utc(2027, 3, 7, 9), _threeHours), (
          '2027-03-07',
          '2027-03-07',
        ));
      },
    );

    test('is the same whatever time zone the start is given in', () async {
      final utc = await requestFor(start: _start);
      final local = await requestFor(start: _start.toLocal());

      expect(local.url, utc.url);
    });

    test(
      'can be pointed at another endpoint, whose own query is dropped',
      () async {
        final request = await requestFor(
          endpoint: Uri.parse('https://weather.example/v9/hourly?device=abc#x'),
        );

        expect(request.url.host, 'weather.example');
        expect(request.url.path, '/v9/hourly');
        expect(request.url.hasFragment, isFalse);
        expect(request.url.queryParameters.keys, [
          'latitude',
          'longitude',
          'hourly',
          'timeformat',
          'timezone',
          'start_date',
          'end_date',
        ]);
      },
    );
  });

  group('roundCoordinate', () {
    test('rounds to one decimal place', () {
      expect(WeatherClient.roundCoordinate(14.5995), 14.6);
      expect(WeatherClient.roundCoordinate(120.9842), 121.0);
      expect(WeatherClient.roundCoordinate(14.64), 14.6);
      expect(WeatherClient.roundCoordinate(-33.86882), -33.9);
      expect(WeatherClient.roundCoordinate(-74.005974), -74.0);
      expect(WeatherClient.roundCoordinate(7), 7.0);
    });

    test('never gives negative zero', () {
      final rounded = WeatherClient.roundCoordinate(-0.04);
      expect(rounded, 0.0);
      expect(rounded.isNegative, isFalse);
    });
  });

  group('the timeline', () {
    test('has one heat index point per forecast hour in the window', () async {
      final points = await _fetch(_answering(_twoDayReply()));

      // 22:30 start, three hours: the window runs from 16:30 to 02:30, so
      // the hours 17:00 to 02:00 (hour 26 of the reply) are in it.
      const hoursKept = [17, 18, 19, 20, 21, 22, 23, 24, 25, 26];
      expect(points.map((p) => p.offset), [
        for (final h in hoursKept) Duration(minutes: h * 60 - (22 * 60 + 30)),
      ]);
      expect(points.map((p) => p.heatIndexC), [
        for (final h in hoursKept) _heat(_temperatures[h], _humidities[h]),
      ]);

      expect(points.first.offset, const Duration(hours: -5, minutes: -30));
      expect(points.last.offset, const Duration(hours: 3, minutes: 30));
    });

    test('heat index values are rounded to one decimal place', () async {
      final points = await _fetch(_answering(_twoDayReply()));

      for (final point in points) {
        expect(point.heatIndexC, _round1(point.heatIndexC));
      }
      // 22:00 UTC: 35.0 C at 75% humidity, far enough up the scale that the
      // raw value has more than one decimal to lose.
      final raw = Heat.indexC(temperatureC: 35.0, relativeHumidityPct: 75);
      expect(raw, isNot(_round1(raw)));
      expect(_temperatures[22], 35.0);
      expect(_humidities[22], 75);
      final before = points.singleWhere(
        (p) => p.offset == const Duration(minutes: -30),
      );
      expect(before.heatIndexC, _round1(raw));
    });

    test('has a point before the start for the engine to step from', () async {
      final points = await _fetch(_answering(_twoDayReply()));

      final atOrBefore = points.where((p) => p.offset <= Duration.zero);
      expect(atOrBefore, isNotEmpty);
      expect(atOrBefore.last.offset, const Duration(minutes: -30));
      // The engine's "latest point at or before now" at the moment of
      // starting is the 22:00 reading, not the first point of the list.
      expect(
        Heat.indexAt(points, Duration.zero),
        _heat(_temperatures[22], _humidities[22]),
      );
    });

    test('a forecast hour exactly at the start has offset zero', () async {
      final points = await _fetch(
        _answering(_twoDayReply()),
        start: DateTime.utc(2026, 12, 4, 22),
      );

      expect(points.map((p) => p.offset), contains(Duration.zero));
    });

    test('both ends of the window are included', () async {
      final points = await _fetch(
        _answering(_twoDayReply()),
        start: DateTime.utc(2026, 12, 4, 22),
      );

      // 16:00 is exactly six hours before; 02:00 is exactly one hour after
      // the three hour ride ends.
      expect(points.first.offset, const Duration(hours: -6));
      expect(points.last.offset, const Duration(hours: 4));
      expect(points, hasLength(11));
    });

    test('hours outside the window are dropped', () async {
      final points = await _fetch(_answering(_twoDayReply()));

      expect(points, hasLength(10));
      for (final point in points) {
        expect(point.offset, greaterThanOrEqualTo(const Duration(hours: -6)));
        expect(point.offset, lessThanOrEqualTo(const Duration(hours: 4)));
      }
    });

    test('hours with a missing value are skipped', () async {
      final temperatures = List<Object?>.of(_temperatures);
      final humidities = List<Object?>.of(_humidities);
      temperatures[18] = null;
      humidities[20] = null;
      temperatures[23] = null;
      humidities[23] = null;
      // Not a number at all, which is no more use than null.
      temperatures[25] = '36.5';

      final points = await _fetch(
        _answering(
          _reply(time: _hours, temperature: temperatures, humidity: humidities),
        ),
      );

      const hoursKept = [17, 19, 21, 22, 24, 26];
      expect(points.map((p) => p.offset), [
        for (final h in hoursKept) Duration(minutes: h * 60 - (22 * 60 + 30)),
      ]);
      expect(points.map((p) => p.heatIndexC), [
        for (final h in hoursKept) _heat(_temperatures[h], _humidities[h]),
      ]);
    });

    test('is sorted by offset even when the reply is not', () async {
      final points = await _fetch(
        _answering(
          _reply(
            time: _hours.reversed.toList(),
            temperature: _temperatures.reversed.toList(),
            humidity: _humidities.reversed.toList(),
          ),
        ),
      );
      final expected = await _fetch(_answering(_twoDayReply()));

      expect(points.map((p) => p.offset), expected.map((p) => p.offset));
      expect(
        points.map((p) => p.heatIndexC),
        expected.map((p) => p.heatIndexC),
      );
    });

    test('is the same whatever time zone the start is given in', () async {
      final points = await _fetch(
        _answering(_twoDayReply()),
        start: _start.toLocal(),
      );
      final expected = await _fetch(_answering(_twoDayReply()));

      expect(points.map((p) => p.offset), expected.map((p) => p.offset));
    });

    test('a reply in the wrong character set is still read', () async {
      // The reply carries a degree sign in its units. Sent as Latin-1, which
      // is what http.Response makes of a string by default, that byte is not
      // valid UTF-8; the numbers around it are untouched and still wanted.
      final latin1Reply = WeatherClient(
        client: MockClient((_) async => http.Response(_twoDayReply(), 200)),
      );

      final points = await _fetch(latin1Reply);
      final expected = await _fetch(_answering(_twoDayReply()));

      expect(points.map((p) => p.offset), expected.map((p) => p.offset));
      expect(
        points.map((p) => p.heatIndexC),
        expected.map((p) => p.heatIndexC),
      );
    });

    test('whole numbers in the reply are read as well as decimals', () async {
      final points = await _fetch(
        _answering(
          _reply(
            time: [_epoch(DateTime.utc(2026, 12, 4, 22))],
            temperature: [31],
            humidity: [70],
          ),
        ),
      );

      expect(points.single.offset, const Duration(minutes: -30));
      expect(points.single.heatIndexC, _heat(31, 70));
    });
  });

  group('failures are a WeatherException', () {
    test('a server error', () async {
      final failure = await _failure(
        _fetch(_answering('Internal Server Error', status: 500)),
      );
      expect(failure.message, contains('500'));
    });

    test('a refusal, without repeating what the server said', () async {
      final failure = await _failure(
        _fetch(
          _answering(
            '{"error":true,"reason":"Latitude must be in range of -90 to 90. Given: 14.6."}',
            status: 400,
          ),
        ),
      );
      expect(failure.message, isNot(contains('Given')));
    });

    test('any status other than 200, even with a usable body', () async {
      await _failure(_fetch(_answering(_twoDayReply(), status: 203)));
    });

    test('a reply that is not JSON', () async {
      await _failure(_fetch(_answering('<html>Bad gateway</html>')));
      await _failure(_fetch(_answering('')));
      await _failure(_fetch(_answering('{"hourly": {"time": [1, 2')));
    });

    test('a reply of bytes that are not text', () async {
      final client = WeatherClient(
        client: MockClient(
          (_) async => http.Response.bytes([0x7B, 0xFF, 0xFE, 0x7D], 200),
        ),
      );

      await _failure(_fetch(client));
    });

    test('JSON of the wrong shape', () async {
      await _failure(_fetch(_answering('[]')));
      await _failure(_fetch(_answering('null')));
      await _failure(_fetch(_answering('{}')));
      await _failure(_fetch(_answering('{"hourly": []}')));
      await _failure(_fetch(_answering('{"hourly": {}}')));
      await _failure(
        _fetch(
          _answering(
            jsonEncode({
              'hourly': {'time': _hours, 'temperature_2m': _temperatures},
            }),
          ),
        ),
      );
      await _failure(
        _fetch(
          _answering(
            jsonEncode({
              'hourly': {
                'time': _hours,
                'temperature_2m': _temperatures,
                'relative_humidity_2m': 'n/a',
              },
            }),
          ),
        ),
      );
    });

    test('arrays of different lengths', () async {
      await _failure(
        _fetch(
          _answering(
            _reply(
              time: _hours,
              temperature: _temperatures.sublist(1),
              humidity: _humidities,
            ),
          ),
        ),
      );
      await _failure(
        _fetch(
          _answering(
            _reply(
              time: _hours,
              temperature: _temperatures,
              humidity: [..._humidities, 60],
            ),
          ),
        ),
      );
      await _failure(
        _fetch(
          _answering(
            _reply(
              time: _hours.sublist(2),
              temperature: _temperatures,
              humidity: _humidities,
            ),
          ),
        ),
      );
    });

    test('a time that is not a number', () async {
      await _failure(
        _fetch(
          _answering(
            _reply(
              time: ['2026-12-04T22:00', '2026-12-04T23:00'],
              temperature: [30, 31],
              humidity: [70, 70],
            ),
          ),
        ),
      );
    });

    test('empty hourly data', () async {
      await _failure(
        _fetch(_answering(_reply(time: [], temperature: [], humidity: []))),
      );
    });

    test('a forecast with no values in it', () async {
      await _failure(
        _fetch(
          _answering(
            _reply(
              time: _hours,
              temperature: List<Object?>.filled(48, null),
              humidity: List<Object?>.filled(48, null),
            ),
          ),
        ),
      );
    });

    test('a forecast that misses the ride altogether', () async {
      await _failure(
        _fetch(_answering(_twoDayReply()), start: DateTime.utc(2026, 12, 20)),
      );
    });

    test('a client that throws', () async {
      final refused = WeatherClient(
        client: MockClient(
          (request) async =>
              throw http.ClientException('Connection refused', request.url),
        ),
      );
      final failure = await _failure(_fetch(refused));
      expect(failure.message, isNot(contains('Connection refused')));

      // Not even an Error escapes as anything else.
      final broken = WeatherClient(
        client: MockClient((_) async => throw StateError('client is closed')),
      );
      await _failure(_fetch(broken));

      final synchronous = WeatherClient(client: _CloseTrackingClient());
      await _failure(_fetch(synchronous));
    });

    testWidgets('a server that does not answer within ten seconds', (
      tester,
    ) async {
      // testWidgets runs on a fake clock, so the ten seconds pass at once.
      final never = Completer<http.Response>();
      final client = WeatherClient(client: MockClient((_) => never.future));

      Object? outcome;
      unawaited(
        _fetch(client).then<void>(
          (points) => outcome = points,
          onError: (Object error) => outcome = error,
        ),
      );

      await tester.pump(const Duration(seconds: 9));
      expect(outcome, isNull);

      await tester.pump(const Duration(seconds: 2));
      expect(outcome, isA<WeatherException>());
      expect((outcome! as WeatherException).message, isNot(contains('http')));
    });
  });

  group('bad input is refused before any request is made', () {
    late int calls;
    late WeatherClient client;

    setUp(() {
      calls = 0;
      client = WeatherClient(
        client: MockClient((_) async {
          calls++;
          return _json(_twoDayReply());
        }),
      );
    });

    test('a position that is not a number', () async {
      await _failure(_fetch(client, latitude: double.nan));
      await _failure(_fetch(client, longitude: double.nan));
      await _failure(_fetch(client, latitude: double.infinity));
      await _failure(_fetch(client, longitude: double.negativeInfinity));
      expect(calls, 0);
    });

    test('a position that is off the globe', () async {
      await _failure(_fetch(client, latitude: 90.01));
      await _failure(_fetch(client, latitude: -91));
      await _failure(_fetch(client, longitude: 180.01));
      await _failure(_fetch(client, longitude: -181));
      expect(calls, 0);
    });

    test('a ride with no length, or a negative one', () async {
      await _failure(_fetch(client, duration: Duration.zero));
      await _failure(_fetch(client, duration: const Duration(minutes: -30)));
      expect(calls, 0);
    });

    test('a ride longer than 24 hours', () async {
      await _failure(
        _fetch(client, duration: const Duration(hours: 24, seconds: 1)),
      );
      expect(calls, 0);
    });

    test('the limits themselves are fine', () async {
      await _fetch(client, latitude: 14.6, duration: const Duration(hours: 24));
      await _fetch(client, duration: const Duration(minutes: 1));
      expect(calls, 2);

      // The poles and the antimeridian are on the globe; the canned reply
      // does not care where it is asked about.
      await _fetch(client, latitude: 90, longitude: 180);
      await _fetch(client, latitude: -90, longitude: -180);
      expect(calls, 4);
    });
  });

  group('close', () {
    test('leaves a client that was passed in open', () {
      final shared = _CloseTrackingClient();

      WeatherClient(client: shared).close();

      expect(shared.closed, isFalse);
    });

    test('closes the client it made for itself', () async {
      final client = WeatherClient();

      client.close();

      // A closed http client refuses new requests before touching the
      // network, which is the only way to see from outside that it was
      // closed. Still a WeatherException.
      await _failure(_fetch(client));
    });
  });
}
