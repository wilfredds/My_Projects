import 'package:http/http.dart' as http;
import 'package:ride_doctor/core/app/environment.dart';
import 'package:ride_doctor/core/database/database_providers.dart';
import 'package:ride_doctor/core/network/json_http.dart';
import 'package:ride_doctor/features/onboarding/data/onboarding_providers.dart';
import 'package:ride_doctor/features/onboarding/domain/consent.dart';
import 'package:ride_doctor/features/weather/data/drift_weather_store.dart';
import 'package:ride_doctor/features/weather/data/open_meteo.dart';
import 'package:ride_doctor/features/weather/data/weather_service.dart';
import 'package:ride_doctor/features/weather/domain/forecast.dart';
import 'package:ride_doctor/features/weather/domain/place.dart';
import 'package:ride_doctor/features/weather/domain/weather_status.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'weather_providers.g.dart';

/// The HTTP client. Tests override it with a MockClient, so no test ever
/// reaches the network.
@Riverpod(keepAlive: true)
http.Client httpClient(Ref ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
}

@Riverpod(keepAlive: true)
OpenMeteoClient openMeteoClient(Ref ref) => OpenMeteoClient(
  JsonHttp(ref.watch(httpClientProvider)),
  clock: ref.watch(clockProvider),
);

@Riverpod(keepAlive: true)
Future<DriftWeatherStore> weatherStore(Ref ref) async => DriftWeatherStore(
  await ref.watch(appDatabaseProvider.future),
  clock: ref.watch(clockProvider),
);

@Riverpod(keepAlive: true)
Future<WeatherService> weatherService(Ref ref) async => WeatherService(
  client: ref.watch(openMeteoClientProvider),
  store: await ref.watch(weatherStoreProvider.future),
  clock: ref.watch(clockProvider),
);

/// Whether the rider currently allows the town to be used for weather.
@Riverpod(keepAlive: true)
bool locationAllowed(Ref ref) =>
    ref.watch(currentConsentsProvider).value?[ConsentKind.location] ?? false;

/// The chosen town, but only while the location consent stands. Withdrawing
/// the consent deletes the town and its forecast (docs/PRIVACY.md).
@Riverpod(keepAlive: true)
Stream<Place?> weatherPlace(Ref ref) async* {
  final store = await ref.watch(weatherStoreProvider.future);
  final consents = ref.watch(currentConsentsProvider);
  if (!consents.hasValue) return;
  if (!(consents.value![ConsentKind.location] ?? false)) {
    await store.clearPlace();
    yield null;
    return;
  }
  yield* store.watchPlace();
}

/// The weather for the chosen town (`weatherStatusProvider`): null without a
/// town. [refresh] fetches again, still within the service's limits.
@Riverpod(keepAlive: true)
class WeatherStatusNotifier extends _$WeatherStatusNotifier {
  @override
  Future<WeatherStatus?> build() async {
    final place = await ref.watch(weatherPlaceProvider.future);
    if (place == null) return null;
    final service = await ref.watch(weatherServiceProvider.future);
    // Show what is saved straight away, then fetch if it is not fresh.
    final saved = await service.savedFor(place);
    if (saved is WeatherReady && saved.freshness == ForecastFreshness.fresh) {
      return saved;
    }
    return await service.forecastFor(place);
  }

  /// [force] asks the service again even when the saved forecast is under
  /// an hour old (the rider tapped Refresh). Without it - coming back to
  /// the app - a fresh forecast costs no request; it is only looked at
  /// again, so "fresh" can turn to "not up to date" while the app is open.
  Future<void> refresh({bool force = true}) async {
    final place = await ref.read(weatherPlaceProvider.future);
    if (place == null) return;
    final service = await ref.read(weatherServiceProvider.future);
    final status = await service.forecastFor(place, force: force);
    // The rider may have removed the town while the answer was on its way.
    // The database is asked, not the provider: after "Delete everything"
    // nothing may be listening to the provider to keep it current.
    final store = await ref.read(weatherStoreProvider.future);
    if (!await store.stillChosen(place)) return;
    state = AsyncData(status);
  }
}
