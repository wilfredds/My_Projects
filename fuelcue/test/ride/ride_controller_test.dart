import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/ride/ride_io.dart';
import 'package:fuelcue/ride/ride_session.dart';

import '../support/fakes.dart';

const _riding = Motion(speedMps: 6, distanceDeltaM: 6, grade: 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late Repository repo;
  late ProviderContainer container;
  late List<FakeSensors> made;

  setUp(() async {
    (db, repo) = await openTestRepository();
    made = [];
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        rideAutoTickProvider.overrideWithValue(false),
        sensorsFactoryProvider.overrideWithValue(() {
          final sensors = FakeSensors();
          made.add(sensors);
          return sensors;
        }),
        cueOutputProvider.overrideWith((ref) => FakeOutput()),
        rideKeepAliveProvider.overrideWithValue(FakeKeepAlive()),
      ],
    );
    addTearDown(container.dispose);
  });

  /// A ride left open by an earlier run of the app.
  Future<String> leftOpen() async {
    final session = await RideSession.start(
      repo: repo,
      sensors: FakeSensors(),
      output: FakeOutput(),
      keepAlive: FakeKeepAlive(),
      options: const RideOptions(languageCode: 'en'),
      setup: testSetup(),
      name: 'Left open',
      autoTick: false,
    );
    for (var s = 1; s <= 600; s++) {
      session.tickAt(Duration(seconds: s), _riding);
    }
    await session.detach();
    return session.rideId;
  }

  RideSessionController controller() =>
      container.read(rideSessionProvider.notifier);

  test('a double tap on Resume opens one session, not two', () async {
    final id = await leftOpen();
    final c = controller();
    final both = await Future.wait([c.resume(), c.resume()]);
    expect(both[0], isNotNull);
    expect(identical(both[0], both[1]), isTrue);
    expect(both[0]!.rideId, id);
    expect(made, hasLength(1), reason: 'one GPS subscription');
    expect(container.read(rideSessionProvider), same(both[0]));
    await c.finish();
    expect(both[0]!.isClosed, isTrue);
  });

  test('a double tap on Start opens one ride', () async {
    final c = controller();
    final both = await Future.wait([
      c.start(setup: testSetup(), name: 'One'),
      c.start(setup: testSetup(), name: 'One'),
    ]);
    expect(identical(both[0], both[1]), isTrue);
    expect(made, hasLength(1));
    final rides = await db.select(db.rides).get();
    expect(rides, hasLength(1));
    await c.finish();
  });

  test(
    'End tapped while Resume is getting ready ends that ride for good',
    () async {
      final id = await leftOpen();
      final c = controller();
      final (resumed, ended) = await (c.resume(), c.endAbandoned()).wait;
      expect(ended, id);
      expect(resumed!.isClosed, isTrue, reason: 'nothing left coaching');
      expect(container.read(rideSessionProvider), isNull);

      final finished = (await repo.rideDetail(id))!.ride;
      expect(finished.status, 'finished');
      expect(finished.engineJson, isNull);

      // Whatever the closed session is fed now, the finished ride stays put.
      for (var s = 601; s <= 3000; s++) {
        resumed.tickAt(Duration(seconds: s), _riding);
      }
      await resumed.settled();
      final after = (await repo.rideDetail(id))!.ride;
      expect(after.status, 'finished');
      expect(after.movingSeconds, finished.movingSeconds);
      expect(after.engineJson, isNull);
    },
  );

  test('End on Home can throw away a ride left open', () async {
    final id = await leftOpen();
    expect(await controller().endAbandoned(discard: true), isNull);
    final row = (await repo.rideDetail(id))!.ride;
    expect(row.status, 'discarded');
    expect(row.deletedAt, isNotNull);
    expect(await repo.activeRide(), isNull);
    expect(made, isEmpty, reason: 'the sensors never start');
  });

  test('End on Home can throw away the ride that is running', () async {
    final c = controller();
    final session = await c.start(setup: testSetup(), name: 'Running');
    expect(await c.endAbandoned(discard: true), session.rideId);
    expect(session.isClosed, isTrue);
    expect(container.read(rideSessionProvider), isNull);
    final row = (await repo.rideDetail(session.rideId))!.ride;
    expect(row.status, 'discarded');
  });

  test('a late write never reopens a finished ride', () async {
    final id = await leftOpen();
    final before = (await repo.rideDetail(id))!.ride;
    await controller().endAbandoned();
    final finished = (await repo.rideDetail(id))!.ride;

    // A stray session that was still running writes one more step.
    await repo.recordRideStep(
      rideId: id,
      startedAt: finished.startedAt,
      events: const [],
      wording: (_) => '',
      snapshot: const {'stray': true},
      view: RideEngine(testSetup()).view,
    );
    final after = (await repo.rideDetail(id))!.ride;
    expect(after.status, 'finished');
    expect(after.engineJson, isNull);
    expect(after.movingSeconds, finished.movingSeconds);
    expect(before.status, 'active');
  });
}
