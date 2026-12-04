import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/app/app.dart';
import 'package:fuelcue/app/device.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/gpx_parser.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/data/seed.dart';
import 'package:fuelcue/data/sync/account.dart';
import 'package:fuelcue/data/weather_client.dart';
import 'package:fuelcue/features/onboarding/onboarding_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fuelcue/ride/ride_io.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// Everything a widget test can reach behind the app.
final class Harness {
  Harness(this.db, this.repo, this.container);

  final AppDatabase db;
  final Repository repo;
  final ProviderContainer container;
  final FakeSensors sensors = FakeSensors();
  final FakeOutput output = FakeOutput();
  final FakeKeepAlive keepAlive = FakeKeepAlive();
  final FakeReadiness readiness = FakeReadiness();

  /// Every keep-the-screen-on call the app made, in order.
  final List<bool> screenKeptOn = [];

  /// What the "export my data" button handed to the share sheet.
  Map<String, Object?>? exported;

  /// How many times the app deleted the copies of the rider's data in its
  /// cache.
  int cacheCopiesCleared = 0;

  /// Thrown by the next clean-up of the cached copies, when set.
  Object? cacheCleanError;

  /// When set, the clean-up of the cached copies waits for it, as the
  /// phone's file deletes do, so a test can draw frames in between.
  Completer<void>? holdCacheClean;

  /// What the next GPX import returns. Null means the rider cancelled.
  GpxRoute? gpx;
  Object? gpxError;

  /// Where the phone says it is, for the forecast.
  Place? place = (latitude: 14.5547, longitude: 121.0244);

  /// The coordinates the forecast was asked for, exactly as sent.
  final List<Uri> weatherRequests = [];
  String? weatherBody;
}

/// A profile as onboarding would have created it, agreed to the current
/// consent text unless [consent] says an older one.
Future<void> addProfile(
  Repository repo, {
  String language = 'en',
  int consent = consentVersion,
}) => repo.createProfile(
  weightKg: 68,
  birthYear: 2003,
  experienceLevel: 'beginner',
  language: language,
  consentVersion: consent,
);

/// Starts the whole app over a fresh in-memory database, with the phone's
/// hardware replaced by fakes.
Future<Harness> pumpFuelCue(
  WidgetTester tester, {
  bool withProfile = true,
  String language = 'en',
  int consent = consentVersion,
  Account? account,
  Size size = const Size(412, 915),
  List<Override> overrides = const [],
  Future<void> Function(AppDatabase db)? seed,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // The database does real asynchronous work, which a widget test's fake
  // clock would never let finish: open it, and later close it, outside.
  final assets = builtInFoodsJson();
  final (db, repo) = (await tester.runAsync(() async {
    final db = AppDatabase(NativeDatabase.memory());
    await seedBuiltInFoods(db, assets);
    final repo = Repository(db);
    if (withProfile) {
      await addProfile(repo, language: language, consent: consent);
    }
    // Rows a test needs before the app starts. Written here, outside the
    // test clock: a write once the app is watching would never finish.
    await seed?.call(db);
    return (db, repo);
  }))!;

  late final Harness harness;
  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      accountProvider.overrideWithValue(account),
      rideAutoTickProvider.overrideWithValue(false),
      sensorsFactoryProvider.overrideWithValue(() => harness.sensors),
      cueOutputProvider.overrideWith((ref) => harness.output),
      rideKeepAliveProvider.overrideWith((ref) => harness.keepAlive),
      phoneReadinessProvider.overrideWith((ref) => harness.readiness),
      keepAwakeProvider.overrideWithValue(
        (on) async => harness.screenKeptOn.add(on),
      ),
      placeLookupProvider.overrideWithValue(() async => harness.place),
      gpxPickerProvider.overrideWithValue(() async {
        final error = harness.gpxError;
        if (error != null) throw error;
        return harness.gpx;
      }),
      cachedCopiesCleanerProvider.overrideWithValue(() async {
        await harness.holdCacheClean?.future;
        final error = harness.cacheCleanError;
        if (error != null) throw error;
        harness.cacheCopiesCleared++;
      }),
      exportShareProvider.overrideWithValue(
        (data) async => harness.exported = data,
      ),
      weatherClientProvider.overrideWith(
        (ref) => WeatherClient(
          client: MockClient((request) async {
            harness.weatherRequests.add(request.url);
            final body = harness.weatherBody;
            return body == null
                ? http.Response('', 503)
                : http.Response(body, 200);
          }),
        ),
      ),
      ...overrides,
    ],
  );
  harness = Harness(db, repo, container);
  addTearDown(() async {
    // Take the app down first so nothing is still listening, then close.
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const FuelCueApp()),
  );
  await tester.pumpAndSettle();
  return harness;
}

/// Moves the running ride forward one second at a time.
Future<void> rideFor(
  WidgetTester tester,
  Harness harness,
  Duration time, {
  double kmh = 22,
}) async {
  final session = harness.container.read(rideSessionProvider)!;
  final from = session.state.value.view.wall;
  final speed = kmh / 3.6;
  for (
    var t = from + const Duration(seconds: 1);
    t <= from + time;
    t += const Duration(seconds: 1)
  ) {
    session.tickAt(t, Motion(speedMps: speed, distanceDeltaM: speed, grade: 0));
  }
  await tester.runAsync(session.settled);
  await tester.pump();
}

extension Taps on WidgetTester {
  /// Scrolls to [finder] if needed, taps it, and waits for the result.
  Future<void> tapOn(Finder finder) async {
    await ensureVisible(finder.first);
    await pumpAndSettle();
    await tap(finder.first);
    await pumpAndSettle();
  }

  Future<void> type(Finder finder, String text) async {
    await ensureVisible(finder.first);
    await enterText(finder.first, text);
    await pump();
  }
}

Finder fieldLabelled(String label) => find.widgetWithText(TextFormField, label);
