import 'package:flutter_test/flutter_test.dart';
import 'package:ride_doctor/core/database/app_database.dart';
import 'package:ride_doctor/features/weather/data/drift_weather_store.dart';
import 'package:ride_doctor/features/weather/domain/place.dart';
import 'package:ride_doctor/features/weather/domain/weather_status.dart';

import '../../helpers/test_database.dart';

const imus = Place(
  name: 'Imus',
  latitude: 14.43,
  longitude: 120.94,
  region: 'Calabarzon',
  countryCode: 'PH',
  timezone: 'Asia/Manila',
);

void main() {
  late AppDatabase database;
  late DriftWeatherStore store;

  setUp(() {
    database = newTestDatabase();
    store = DriftWeatherStore(database, clock: FakeClock().call);
  });

  tearDown(() => database.close());

  test('a town is stored rounded to 0.1 degree', () async {
    expect(await store.watchPlace().first, isNull);
    await store.savePlace(imus);
    final stored = (await store.watchPlace().first)!;
    expect(stored.latitude, 14.4);
    expect(stored.longitude, 120.9);
    expect(stored.label, 'Imus, Calabarzon, PH');
    expect(stored.timezone, 'Asia/Manila');
  });

  test('a forecast round-trips; a new town or clearing removes it', () async {
    await store.savePlace(imus);
    final saved = SavedForecast(
      place: imus,
      fetchedAt: DateTime.utc(2026, 11, 30, 5),
      json: '{"latitude": 14.4}',
    );
    await store.write(saved);
    final read = (await store.read())!;
    expect(read.json, '{"latitude": 14.4}');
    expect(read.fetchedAt, DateTime.utc(2026, 11, 30, 5));
    expect(read.place.latitude, 14.4);

    await store.savePlace(
      const Place(name: 'Baguio', latitude: 16.4, longitude: 120.6),
    );
    expect(await store.read(), isNull);

    await store.write(saved);
    await store.clearPlace();
    expect(await store.read(), isNull);
    expect(await store.watchPlace().first, isNull);
  });

  test('a forecast is kept only for the town still chosen', () async {
    SavedForecast forecastFor(Place place) => SavedForecast(
      place: place,
      fetchedAt: DateTime(2026, 11, 28, 5),
      json: '{}',
    );
    // No town (never chosen, removed, consent withdrawn, everything
    // deleted): an answer still on its way must not bring it back.
    expect(await store.stillChosen(imus), isFalse);
    expect(await store.write(forecastFor(imus)), isFalse);
    expect(await store.read(), isNull);
    expect(await database.select(database.forecastCaches).get(), isEmpty);

    await store.savePlace(imus);
    expect(await store.stillChosen(imus), isTrue);
    expect(await store.write(forecastFor(imus)), isTrue);

    // The rider chose another town meanwhile.
    const manila = Place(name: 'Manila', latitude: 14.6, longitude: 121);
    expect(await store.stillChosen(manila), isFalse);
    expect(await store.write(forecastFor(manila)), isFalse);
    expect((await store.read())!.place.name, 'Imus');

    await store.clearPlace();
    expect(await store.write(forecastFor(imus)), isFalse);
    expect(await store.read(), isNull);
  });

  test('clear removes only the forecast', () async {
    await store.savePlace(imus);
    await store.write(
      SavedForecast(place: imus, fetchedAt: DateTime.utc(2026), json: '{}'),
    );
    await store.clear();
    expect(await store.read(), isNull);
    expect(await store.watchPlace().first, isNotNull);
  });
}
