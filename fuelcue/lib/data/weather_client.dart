import 'dart:async';
import 'dart:convert';

import 'package:fuel_engine/fuel_engine.dart';
import 'package:http/http.dart' as http;

/// The forecast could not be fetched or understood.
///
/// [message] is written for the rider. It never contains the request URL or
/// a coordinate, so it is safe to show and to log.
class WeatherException implements Exception {
  WeatherException(this.message);

  final String message;

  @override
  String toString() => 'WeatherException: $message';
}

/// Fetches an hourly forecast from Open-Meteo and turns it into the heat
/// index timeline the fueling engine reads.
///
/// **Privacy.** The only thing sent is a position rounded to one decimal
/// place (about 11 km) and a date range. No account, device or ride
/// identifier goes with it, and the service needs no API key.
class WeatherClient {
  WeatherClient({http.Client? client, Uri? endpoint})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      _endpoint = endpoint ?? defaultEndpoint;

  static final Uri defaultEndpoint = Uri.parse(
    'https://api.open-meteo.com/v1/forecast',
  );

  /// How long one request may take, connection and body together.
  static const Duration requestTimeout = Duration(seconds: 10);

  /// How far before the start the timeline reaches. The planner uses these
  /// hours to tell whether leaving earlier would be cooler.
  static const Duration lookBehind = Duration(hours: 6);

  /// How far past the planned finish the timeline reaches, for a ride that
  /// runs late.
  static const Duration lookAhead = Duration(hours: 1);

  /// The longest ride a forecast can be asked for.
  static const Duration maxRideDuration = Duration(hours: 24);

  /// Timestamps beyond this many seconds either side of 1970 are outside
  /// what [DateTime] can hold.
  static const int _maxEpochSeconds = 8640000000000;

  final http.Client _client;
  final bool _ownsClient;
  final Uri _endpoint;

  /// Rounds a latitude or longitude to one decimal place: about 11 km,
  /// enough to fetch a forecast and not enough to find a home.
  static double roundCoordinate(double value) {
    final rounded = (value * 10).roundToDouble() / 10;
    // Not "-0.0", which is what a point just south of the equator rounds to.
    return rounded == 0 ? 0.0 : rounded;
  }

  /// The heat index for each forecast hour from six hours before [start] to
  /// one hour after `start + duration`, oldest first.
  ///
  /// Each offset is measured from [start], so the hours before it are
  /// negative. The engine reads the timeline as steps ("the latest point at
  /// or before now"), and the hourly point just before the start is what
  /// gives it a reading for the first minutes of the ride.
  ///
  /// Throws [WeatherException], and nothing else. Bad input is rejected
  /// before any request is made.
  Future<List<HeatPoint>> heatForecast({
    required double latitude,
    required double longitude,
    required DateTime start,
    required Duration duration,
  }) async {
    try {
      return await _heatForecast(latitude, longitude, start, duration);
    } on WeatherException {
      rethrow;
    } catch (_) {
      // The promise to callers is one exception type, whatever went wrong.
      // The cause is dropped rather than quoted: an http error's text
      // includes the request URL.
      throw WeatherException('The forecast could not be loaded.');
    }
  }

  /// Closes the underlying http client, unless it was passed in: whoever
  /// supplied a client still owns it.
  void close() {
    if (_ownsClient) _client.close();
  }

  Future<List<HeatPoint>> _heatForecast(
    double latitude,
    double longitude,
    DateTime start,
    Duration duration,
  ) async {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw WeatherException('The forecast needs a valid location.');
    }
    if (duration <= Duration.zero || duration > maxRideDuration) {
      throw WeatherException(
        'The forecast needs a ride length of up to 24 hours.',
      );
    }

    final startUtc = start.toUtc();
    final earliest = -lookBehind;
    final latest = duration + lookAhead;

    final http.Response response;
    try {
      response = await _client
          .get(
            _requestUri(
              latitude,
              longitude,
              startUtc.add(earliest),
              startUtc.add(latest),
            ),
            headers: const {'User-Agent': 'fuelcue-app'},
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw WeatherException('The weather service took too long to answer.');
    } on Exception {
      throw WeatherException('The weather service could not be reached.');
    }
    if (response.statusCode != 200) {
      // The body is not read: the service's error text echoes the request.
      throw WeatherException(
        'The weather service returned an error (${response.statusCode}).',
      );
    }

    final Object? body;
    try {
      // Read as UTF-8 whatever the headers claim, and tolerate stray bytes:
      // the only text in the reply is unit labels such as the degree sign,
      // and a mislabelled one should not cost the rider the forecast.
      body = jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
    } on FormatException {
      throw _unreadable();
    }
    final hourly = body is Map ? body['hourly'] : null;
    if (hourly is! Map) throw _unreadable();
    final times = hourly['time'];
    final temperatures = hourly['temperature_2m'];
    final humidities = hourly['relative_humidity_2m'];
    if (times is! List || temperatures is! List || humidities is! List) {
      throw _unreadable();
    }
    if (times.length != temperatures.length ||
        times.length != humidities.length) {
      throw _unreadable();
    }

    final points = <HeatPoint>[];
    for (var i = 0; i < times.length; i++) {
      final time = times[i];
      if (time is! num || !time.isFinite) throw _unreadable();
      final temperature = temperatures[i];
      final humidity = humidities[i];
      // The service writes null for an hour it has no value for.
      if (temperature is! num || humidity is! num) continue;
      if (!temperature.isFinite || !humidity.isFinite) continue;

      final seconds = time.round();
      if (seconds < -_maxEpochSeconds || seconds > _maxEpochSeconds) continue;
      final offset = DateTime.fromMillisecondsSinceEpoch(
        seconds * Duration.millisecondsPerSecond,
        isUtc: true,
      ).difference(startUtc);
      if (offset < earliest || offset > latest) continue;

      final heatIndexC = Heat.indexC(
        temperatureC: temperature.toDouble(),
        relativeHumidityPct: humidity.toDouble(),
      );
      if (!heatIndexC.isFinite) continue;
      points.add(HeatPoint(offset, (heatIndexC * 10).roundToDouble() / 10));
    }
    if (points.isEmpty) {
      throw WeatherException('There is no forecast for that time yet.');
    }
    points.sort((a, b) => a.offset.compareTo(b.offset));
    return points;
  }

  /// The request for the UTC dates from [from] to [until].
  ///
  /// Any query string or fragment on the endpoint is replaced, so the request
  /// carries exactly these parameters and nothing else.
  Uri _requestUri(
    double latitude,
    double longitude,
    DateTime from,
    DateTime until,
  ) {
    final query = [
      'latitude=${roundCoordinate(latitude).toStringAsFixed(1)}',
      'longitude=${roundCoordinate(longitude).toStringAsFixed(1)}',
      'hourly=temperature_2m,relative_humidity_2m',
      'timeformat=unixtime',
      'timezone=UTC',
      'start_date=${_date(from)}',
      'end_date=${_date(until)}',
    ].join('&');
    return _endpoint.removeFragment().replace(query: query);
  }

  static String _date(DateTime utc) {
    final year = utc.year.toString().padLeft(4, '0');
    final month = utc.month.toString().padLeft(2, '0');
    final day = utc.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static WeatherException _unreadable() =>
      WeatherException('The weather service sent a reply that makes no sense.');
}
