import 'package:drift/drift.dart';
import 'package:ride_doctor/core/database/app_database.dart';
import 'package:ride_doctor/features/weather/domain/forecast.dart';
import 'package:ride_doctor/features/weather/domain/place.dart';
import 'package:ride_doctor/features/weather/domain/place_repository.dart';
import 'package:ride_doctor/features/weather/domain/weather_status.dart';

/// The chosen town and the last forecast, in the encrypted database.
final class DriftWeatherStore implements PlaceRepository, ForecastStore {
  const new(this._db, {required this.clock});

  static const _placeId = 'place';
  static const _forecastId = 'forecast';

  final AppDatabase _db;
  final DateTime Function() clock;

  @override
  Stream<Place?> watchPlace() => _db
      .select(_db.weatherPlaces)
      .watchSingleOrNull()
      .map((row) => row == null ? null : _place(row));

  static Place _place(WeatherPlaceRow row) => Place(
    name: row.name,
    latitude: row.latitude,
    longitude: row.longitude,
    region: row.region,
    countryCode: row.countryCode,
    timezone: row.timezone,
  );

  @override
  Future<void> savePlace(Place place) {
    final now = clock();
    // Rounded again here: whatever the caller did, nothing more precise
    // than about 11 km is stored.
    final companion = WeatherPlacesCompanion(
      updatedAt: Value(now),
      name: Value(place.name),
      latitude: Value(roundCoordinate(place.latitude)),
      longitude: Value(roundCoordinate(place.longitude)),
      region: Value(place.region),
      countryCode: Value(place.countryCode),
      timezone: Value(place.timezone),
    );
    return _db.transaction(() async {
      await _db
          .into(_db.weatherPlaces)
          .insert(
            companion.copyWith(
              id: const Value(_placeId),
              createdAt: Value(now),
            ),
            onConflict: DoUpdate((old) => companion),
          );
      // A forecast for the old town is no use for the new one.
      await _db.delete(_db.forecastCaches).go();
    });
  }

  @override
  Future<void> clearPlace() => _db.transaction(() async {
    await _db.delete(_db.weatherPlaces).go();
    await _db.delete(_db.forecastCaches).go();
  });

  // --- ForecastStore ---------------------------------------------------------

  @override
  Future<SavedForecast?> read() async {
    final row = await _db.select(_db.forecastCaches).getSingleOrNull();
    if (row == null) return null;
    return SavedForecast(
      place: Place(
        name: row.placeName,
        latitude: row.latitude,
        longitude: row.longitude,
      ),
      fetchedAt: row.fetchedAt,
      json: row.json,
    );
  }

  @override
  Future<bool> stillChosen(Place place) async {
    final row = await _db.select(_db.weatherPlaces).getSingleOrNull();
    return row != null &&
        row.latitude == roundCoordinate(place.latitude) &&
        row.longitude == roundCoordinate(place.longitude);
  }

  @override
  Future<bool> write(SavedForecast saved) {
    final now = clock();
    final companion = ForecastCachesCompanion(
      updatedAt: Value(now),
      placeName: Value(saved.place.name),
      latitude: Value(roundCoordinate(saved.place.latitude)),
      longitude: Value(roundCoordinate(saved.place.longitude)),
      fetchedAt: Value(saved.fetchedAt),
      json: Value(saved.json),
    );
    // One transaction: the town cannot be removed between the check and
    // the write, which would leave its name and coordinates behind.
    return _db.transaction(() async {
      if (!await stillChosen(saved.place)) return false;
      await _db
          .into(_db.forecastCaches)
          .insert(
            companion.copyWith(
              id: const Value(_forecastId),
              createdAt: Value(now),
            ),
            onConflict: DoUpdate((old) => companion),
          );
      return true;
    });
  }

  @override
  Future<void> clear() => _db.delete(_db.forecastCaches).go();
}
