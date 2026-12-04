import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/ride/ride_io.dart';
import 'package:fuelcue/ride/ride_session.dart';

import '../support/fakes.dart';

const _banana = 'f00d0000-0000-4000-8000-000000000001';
const _riding = Motion(speedMps: 6, distanceDeltaM: 6, grade: 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late Repository repo;
  late TestClock clock;
  late FakeSensors sensors;
  late FakeOutput output;

  setUp(() async {
    clock = TestClock();
    (db, repo) = await openTestRepository(clock: clock);
    sensors = FakeSensors();
    output = FakeOutput();
  });

  Future<RideSession> start({
    RideSetup? setup,
    RideOptions options = const RideOptions(
      languageCode: 'en',
      foodNames: {_banana: 'banana'},
    ),
    CueOutput? to,
  }) => RideSession.start(
    repo: repo,
    sensors: sensors,
    output: to ?? output,
    options: options,
    setup:
        setup ??
        testSetup(
          packed: const [
            PackedFood(id: _banana, carbsPerPortionG: 23, quantity: 8),
          ],
        ),
    name: 'Tagaytay loop',
    now: clock.call,
    autoTick: false,
  );

  /// Rides from [from] to [to] one second at a time.
  void ride(RideSession s, Duration from, Duration to, {Motion m = _riding}) {
    for (var t = from + const Duration(seconds: 1); t <= to; t += const Duration(seconds: 1)) {
      s.tickAt(t, m);
    }
  }

  test('starting a ride stores it as active with its setup', () async {
    final session = await start();
    final row = await repo.activeRide();
    expect(row, isNotNull);
    expect(row!.id, session.rideId);
    expect(row.status, 'active');
    expect(row.name, 'Tagaytay loop');
    expect(Repository.setupOf(row)!.plannedDuration, const Duration(hours: 3));
    expect(sensors.started, isTrue);
    expect(output.language, 'en');
    expect(session.state.value.gps, isTrue);
  });

  test('a cue is spoken, shown and stored with the same sentence', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 21));
    await session.settled();

    expect(output.presented, isNotEmpty);
    final first = output.presented.first;
    expect(first.cue.kind.isIntake, isTrue);
    expect(first.sentence, session.text.sentence(first.cue));
    expect(first.voice, isTrue);
    expect(first.vibration, isTrue);

    final detail = await repo.rideDetail(session.rideId);
    final stored = detail!.cues.firstWhere((c) => c.engineId == first.cue.id);
    expect(stored.cueText, first.sentence);
    expect(stored.kind, first.cue.kind.wire);
    expect(session.state.value.view.activeCue, isNotNull);
  });

  test('Done from the notification closes the cue and logs the intake', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 21));
    final cue = session.state.value.view.activeCue!;

    output.answers.add((cueId: cue.id, response: CueResponse.done));
    await pumpEventQueue();
    await session.settled();

    expect(session.state.value.view.activeCue?.id, isNot(cue.id));
    expect(output.cleared, greaterThanOrEqualTo(1));
    final detail = await repo.rideDetail(session.rideId);
    final stored = detail!.cues.firstWhere((c) => c.engineId == cue.id);
    expect(stored.status, 'done');
    expect(stored.assumed, isFalse);
    expect(detail.intake, isNotEmpty);
    expect(detail.intake.first.source, IntakeSource.cue.wire);
  });

  test('a tap on an old notification is ignored', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 21));
    final cue = session.state.value.view.activeCue!;

    session.respond(CueResponse.skip, cueId: 'not-this-cue');
    expect(session.state.value.view.activeCue!.id, cue.id);
    await session.settled();
  });

  test('the cue is worded in Tagalog when that is the rider\'s language', () async {
    final session = await start(
      options: const RideOptions(
        languageCode: 'tl',
        foodNames: {_banana: 'saging'},
      ),
    );
    ride(session, Duration.zero, const Duration(minutes: 31));
    await session.settled();
    final english = await () async {
      final other = FakeOutput();
      final s = await start(to: other);
      ride(s, Duration.zero, const Duration(minutes: 31));
      await s.settled();
      return other.presented.map((p) => p.sentence).toList();
    }();
    final tagalog = output.presented.map((p) => p.sentence).toList();
    expect(tagalog.length, english.length);
    expect(tagalog, isNot(english));
    expect(tagalog.any((s) => s.contains('saging')), isTrue);
  });

  test('a ride survives the app being killed and picks up where it was', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 47));
    session.respond(CueResponse.done);
    ride(session, const Duration(minutes: 47), const Duration(minutes: 61));
    await session.settled();
    final before = session.state.value.view;
    final cuesBefore = (await repo.rideDetail(session.rideId))!.cues.length;
    // No detach, no finish: the process just dies here.

    clock.advance(const Duration(minutes: 61, seconds: 20));
    final output2 = FakeOutput();
    final resumed = await RideSession.resume(
      repo: repo,
      sensors: FakeSensors(),
      output: output2,
      options: const RideOptions(languageCode: 'en', foodNames: {_banana: 'banana'}),
      now: clock.call,
      autoTick: false,
    );
    expect(resumed, isNotNull);
    expect(resumed!.rideId, session.rideId);
    final after = resumed.state.value.view;
    // The snapshot is at most 15 seconds behind what the rider last saw.
    expect(
      before.wall - after.wall,
      lessThanOrEqualTo(RideSession.snapshotEvery),
    );
    expect(after.carbsLoggedG, before.carbsLoggedG);
    expect(after.fluidLoggedMl, before.fluidLoggedMl);
    expect(after.activeCue?.id, before.activeCue?.id);
    if (after.activeCue != null) {
      await resumed.settled();
      expect(output2.presented.single.cue.id, after.activeCue!.id);
    }

    // Riding on writes to the same rows; nothing is duplicated.
    ride(
      resumed,
      const Duration(minutes: 61, seconds: 20),
      const Duration(minutes: 62),
    );
    await resumed.settled();
    final detail = (await repo.rideDetail(session.rideId))!;
    expect(detail.cues.map((c) => c.id).toSet().length, detail.cues.length);
    expect(detail.cues.length, greaterThanOrEqualTo(cuesBefore));
    expect(
      detail.cues.map((c) => c.engineId).toSet().length,
      detail.cues.length,
      reason: 'one row per engine cue',
    );
  });

  test('finishing stores the review and frees the phone', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 90));
    sensors.climbed = 212.4;
    final id = await session.finish();

    expect(await repo.activeRide(), isNull);
    final detail = (await repo.rideDetail(id))!;
    expect(detail.ride.status, 'finished');
    expect(detail.ride.endedAt, detail.ride.startedAt.add(const Duration(minutes: 90)));
    expect(detail.ride.movingSeconds, 90 * 60);
    expect(detail.ride.distanceKm, closeTo(32.4, 0.1));
    expect(detail.ride.climbM, 212);
    expect(detail.ride.fuelingScore, inInclusiveRange(0, 100));
    expect(Lesson.fromWire(detail.ride.lesson), isNotNull);
    expect(detail.ride.engineJson, isNull);
    expect(detail.ride.dirty, isTrue);
    expect(sensors.stopped, isTrue);
    expect(session.isClosed, isTrue);

    // Nothing moves after the end.
    final frame = session.state.value;
    session.tickAt(const Duration(minutes: 95), _riding);
    session.respond(CueResponse.done);
    expect(identical(session.state.value, frame), isTrue);
  });

  test('a discarded ride is not kept in the history', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 5));
    final id = await session.finish(discard: true);
    final detail = (await repo.rideDetail(id))!;
    expect(detail.ride.status, 'discarded');
    expect(detail.ride.deletedAt, isNotNull);
    expect(await repo.watchRides().first, isEmpty);
  });

  test('a GPS fix is kept every five seconds, and only on this phone', () async {
    final session = await start();
    ride(
      session,
      Duration.zero,
      const Duration(seconds: 30),
      m: const Motion(
        speedMps: 6,
        distanceDeltaM: 6,
        latitude: 14.1153,
        longitude: 120.9621,
        altitudeM: 610,
      ),
    );
    await session.settled();
    final samples = await db.select(db.rideSamples).get();
    expect(samples.length, 6);
    expect(samples.every((s) => !s.uploaded), isTrue);
    expect(samples.first.lat, 14.1153);
  });

  test('without GPS the ride runs as a timer', () async {
    sensors.available = false;
    final session = await start();
    expect(session.state.value.gps, isFalse);
    ride(session, Duration.zero, const Duration(minutes: 30), m: Motion.none);
    await session.settled();
    final view = session.state.value.view;
    expect(view.rideClock, const Duration(minutes: 30));
    expect(view.distanceKm, closeTo(10, 0.2), reason: 'planned pace, 60 km in 3 h');
    expect(output.presented, isNotEmpty);
    expect(await db.select(db.rideSamples).get(), isEmpty);
  });

  test('a phone that cannot speak does not stop the ride', () async {
    final session = await start(to: FakeOutput(broken: true));
    ride(session, Duration.zero, const Duration(minutes: 25));
    session.respond(CueResponse.done);
    await session.settled();
    final detail = (await repo.rideDetail(session.rideId))!;
    expect(detail.cues, isNotEmpty);
    expect(detail.cues.any((c) => c.status == 'done'), isTrue);
  });

  test('manual logging, refills and symptoms reach the engine and the database', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 10));
    session.logIntake(const ManualIntake(carbsG: 23, foodId: _banana));
    session.logIntake(const ManualIntake(fluidMl: 200, fromBottle: true));
    session.refill();
    session.reportSymptom();
    await session.settled();

    final view = session.state.value.view;
    expect(view.carbsLoggedG, 23);
    expect(view.fluidLoggedMl, 200);
    expect(view.bottleFraction, 1);
    final detail = (await repo.rideDetail(session.rideId))!;
    expect(detail.intake.length, 2);
    expect(detail.intake.map((i) => i.source).toSet(), {IntakeSource.manual.wire});
    expect(detail.intake.firstWhere((i) => i.carbsG > 0).foodId, _banana);
    expect(detail.cues.any((c) => c.kind == CueKind.coolDown.wire), isTrue);
  });

  test('a ride left open is closed at the last moment the app saw', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 40));
    await session.settled();
    clock.advance(const Duration(days: 2));

    final id = await RideSession.endAbandoned(repo);
    expect(id, session.rideId);
    final ride0 = (await repo.rideDetail(id!))!.ride;
    expect(ride0.status, 'finished');
    expect(
      ride0.endedAt!.difference(ride0.startedAt),
      lessThanOrEqualTo(const Duration(minutes: 40)),
    );
    expect(
      ride0.endedAt!.difference(ride0.startedAt),
      greaterThan(const Duration(minutes: 39)),
    );
    expect(await repo.activeRide(), isNull);
    expect(await RideSession.endAbandoned(repo), isNull);
  });

  test('detaching keeps the ride active for later', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 12));
    await session.detach();
    expect(sensors.stopped, isTrue);
    final row = await repo.activeRide();
    expect(row!.status, 'active');
    expect(row.movingSeconds, 12 * 60);
  });
}
