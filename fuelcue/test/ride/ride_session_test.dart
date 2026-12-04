import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/ride/cue_text.dart';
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
  late FakeKeepAlive keepAlive;

  setUp(() async {
    clock = TestClock();
    (db, repo) = await openTestRepository(clock: clock);
    sensors = FakeSensors();
    output = FakeOutput();
    keepAlive = FakeKeepAlive();
  });

  Future<RideSession> start({
    RideSetup? setup,
    RideOptions options = const RideOptions(
      languageCode: 'en',
      foods: {_banana: FoodWords('banana', '1 medium')},
    ),
    CueOutput? to,
  }) => RideSession.start(
    repo: repo,
    sensors: sensors,
    output: to ?? output,
    keepAlive: keepAlive,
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
    // The location stream is open, but there is no fix yet: until there is,
    // the engine is a timer and the screen must say so.
    expect(session.state.value.gps, isFalse);
    session.tickAt(const Duration(seconds: 1), _riding);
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
        foods: {_banana: FoodWords('saging', '1 katamtaman')},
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
      keepAlive: keepAlive,
      options: const RideOptions(languageCode: 'en', foods: {_banana: FoodWords('banana', '1 medium')}),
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

  group('GPS status', () {
    test('the screen says GPS is off whenever the engine is guessing', () async {
      final session = await start();
      // Location is on, but no fix has come yet (or none ever will, as with
      // "approximate location" only).
      ride(session, Duration.zero, const Duration(minutes: 1), m: Motion.none);
      expect(session.state.value.gps, isFalse);

      ride(session, const Duration(minutes: 1), const Duration(minutes: 2));
      expect(session.state.value.gps, isTrue);

      // Lost again mid-ride (a tunnel, tree cover).
      ride(
        session,
        const Duration(minutes: 2),
        const Duration(minutes: 3),
        m: Motion.none,
      );
      expect(session.state.value.gps, isFalse);
      await session.settled();
    });

    test('the screen is told why GPS is off', () async {
      final session = await start();
      ride(session, Duration.zero, const Duration(minutes: 1));
      expect(session.state.value.gps, isTrue);
      expect(session.state.value.location, LocationAccess.ready);

      // The rider switches location off mid-ride: the fixes stop, and the
      // phone has said why.
      sensors.access = LocationAccess.off;
      ride(
        session,
        const Duration(minutes: 1),
        const Duration(minutes: 2),
        m: Motion.none,
      );
      expect(session.state.value.gps, isFalse);
      expect(session.state.value.location, LocationAccess.off);
      await session.settled();
    });
  });

  group('notification buttons match the screen', () {
    test('an eating or drinking cue offers Done, Later and Skip', () async {
      final session = await start();
      ride(session, Duration.zero, const Duration(minutes: 21));
      await session.settled();
      final first = output.presented.first;
      expect(first.cue.kind.isIntake, isTrue);
      expect(first.answers, [
        CueResponse.done,
        CueResponse.later,
        CueResponse.skip,
      ]);
      expect(first.actions.map((a) => a.label), ['Done', 'Later', 'Skip']);
    });

    test('a cue that came back cannot be put off again', () async {
      final session = await start();
      ride(session, Duration.zero, const Duration(minutes: 21));
      final cue = session.state.value.view.activeCue!;
      session.respond(CueResponse.skip, cueId: cue.id);
      ride(session, const Duration(minutes: 21), const Duration(minutes: 45));
      await session.settled();
      final back = output.presented.firstWhere((p) => p.cue.returned);
      expect(back.answers, [CueResponse.done, CueResponse.skip]);
    });

    test('a heat or cool-down notice can only be acknowledged', () async {
      final session = await start();
      ride(session, Duration.zero, const Duration(minutes: 3));
      session.reportSymptom();
      await session.settled();
      final notice = output.presented.last;
      expect(notice.cue.kind, CueKind.coolDown);
      expect(notice.answers, [CueResponse.done]);
    });
  });

  test('Voice and Vibration switched off mid-ride count from the next cue', () async {
    final session = await start();
    ride(session, Duration.zero, const Duration(minutes: 21));
    await session.settled();
    expect(output.presented.last.voice, isTrue);
    expect(output.presented.last.vibration, isTrue);
    final before = output.presented.length;

    await repo.setSetting(Repository.settingVoice, 'off');
    await repo.setSetting(Repository.settingVibration, 'off');
    ride(session, const Duration(minutes: 21), const Duration(minutes: 50));
    await session.settled();
    expect(output.presented.length, greaterThan(before));
    for (final later in output.presented.skip(before)) {
      expect(later.voice, isFalse);
      expect(later.vibration, isFalse);
    }

    await repo.setSetting(Repository.settingVoice, 'on');
    ride(session, const Duration(minutes: 50), const Duration(minutes: 80));
    await session.settled();
    expect(output.presented.last.voice, isTrue);
    expect(output.presented.last.vibration, isFalse);
  });

  group('the catch-up card at a stop', () {
    const stopped = Motion(speedMps: 0, distanceDeltaM: 0, grade: 0);

    RideSetup ignored() => testSetup(
      confirmation: CueConfirmation.tapRequired,
      packed: const [
        PackedFood(id: _banana, carbsPerPortionG: 23, quantity: 8),
      ],
    );

    test('is spoken, vibrated and posted, and Done there does it all', () async {
      final session = await start(setup: ignored());
      // The rider lets every cue go by, then stops for a minute.
      ride(session, Duration.zero, const Duration(minutes: 40), m: _riding);
      ride(
        session,
        const Duration(minutes: 40),
        const Duration(minutes: 41),
        m: stopped,
      );
      await session.settled();

      final card = session.state.value.view.catchUp!;
      final told = output.catchUps.single;
      expect(told.card.items.map((i) => i.kind), card.items.map((i) => i.kind));
      expect(told.voice, isTrue);
      expect(told.vibration, isTrue);
      expect(told.title, 'While you are stopped');
      expect(told.sentence, session.text.catchUpSentence(card));
      expect(told.sentence, startsWith('While you are stopped: '));
      for (final item in card.items) {
        expect(told.sentence, contains(session.text.catchUp(item)));
      }
      expect(told.done.response, CueResponse.done);
      expect(told.done.label, 'All done');

      // Done on the notification completes every line of the card.
      output.answers.add((cueId: told.id, response: CueResponse.done));
      await pumpEventQueue();
      await session.settled();
      expect(session.state.value.view.catchUp, isNull);
      expect(output.catchUpsCleared, 1);
      final detail = (await repo.rideDetail(session.rideId))!;
      expect(
        detail.intake.where((i) => i.source == IntakeSource.catchUp.wire),
        isNotEmpty,
      );
    });

    test('is said in Tagalog to a Tagalog rider', () async {
      final session = await start(
        setup: ignored(),
        options: const RideOptions(
          languageCode: 'tl',
          foods: {_banana: FoodWords('saging', '1 katamtaman')},
        ),
      );
      ride(session, Duration.zero, const Duration(minutes: 40));
      ride(
        session,
        const Duration(minutes: 40),
        const Duration(minutes: 41),
        m: stopped,
      );
      await session.settled();
      final told = output.catchUps.single;
      expect(told.title, 'Habang nakahinto ka');
      expect(told.sentence, startsWith('Habang nakahinto ka: '));
      expect(told.done.label, 'Tapos na lahat');
    });

    test('goes away when the rider rolls on', () async {
      final session = await start(setup: ignored());
      ride(session, Duration.zero, const Duration(minutes: 40));
      ride(
        session,
        const Duration(minutes: 40),
        const Duration(minutes: 41),
        m: stopped,
      );
      ride(session, const Duration(minutes: 41), const Duration(minutes: 42));
      await session.settled();
      expect(output.catchUps, hasLength(1));
      expect(output.catchUpsCleared, 1);
      // An old tap on its notification does nothing now.
      output.answers.add(
        (cueId: output.catchUps.single.id, response: CueResponse.done),
      );
      await pumpEventQueue();
      await session.settled();
      expect(session.state.value.view.carbsLoggedG, 0);
    });
  });

  group('resuming', () {
    Future<RideSession?> resumeAt(Duration later, {required bool autoTick}) {
      clock.advance(later);
      return RideSession.resume(
        repo: repo,
        sensors: sensors,
        output: FakeOutput(),
        keepAlive: keepAlive,
        options: const RideOptions(languageCode: 'en'),
        now: clock.call,
        autoTick: autoTick,
      );
    }

    test('a ride picked up hours later does not book the hours as riding', () async {
      final session = await start();
      ride(session, Duration.zero, const Duration(minutes: 40));
      await session.settled();
      final before = session.state.value.view;
      // The app is killed and the ride is picked up next morning.
      sensors.next = _riding;
      final resumed = await resumeAt(
        const Duration(hours: 14),
        autoTick: true,
      );
      addTearDown(() => resumed?.detach());
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      final after = resumed!.state.value.view;
      expect(after.wall - before.wall, lessThan(const Duration(seconds: 5)));
      expect(after.rideClock - before.rideClock, lessThan(const Duration(seconds: 5)));
      expect(after.distanceKm - before.distanceKm, lessThan(0.05));
      await resumed.settled();
      final row = (await repo.activeRide())!;
      expect(row.movingSeconds, lessThan(41 * 60));
    });

    test('a ride picked up minutes later counts the gap as ridden', () async {
      final session = await start();
      ride(session, Duration.zero, const Duration(minutes: 40));
      await session.settled();
      sensors.next = _riding;
      final resumed = await resumeAt(
        const Duration(minutes: 50),
        autoTick: true,
      );
      addTearDown(() => resumed?.detach());
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(
        resumed!.state.value.view.rideClock,
        greaterThanOrEqualTo(const Duration(minutes: 50)),
      );
    });

    /// Rides like [ride], with the phone's clock moving along.
    void rideLive(RideSession s, Duration from, Duration to) {
      ride(s, from, to);
      clock.advance(to - from);
    }

    test('after a ride is picked up the next morning, a short kill is still '
        'counted as ridden and every time stored is a real time', () async {
      final started = clock.now;
      final session = await start();
      rideLive(session, Duration.zero, const Duration(minutes: 40));
      await session.settled();
      await session.detach();

      // Left overnight, picked up in the morning: the night is not ridden.
      sensors.next = _riding;
      final morning = (await resumeAt(
        const Duration(hours: 14),
        autoTick: false,
      ))!;
      expect(morning.state.value.view.wall, const Duration(minutes: 40));
      rideLive(
        morning,
        const Duration(minutes: 40),
        const Duration(minutes: 50),
      );
      morning.logIntake(const ManualIntake(fluidMl: 200));
      await morning.settled();
      final loggedAt = clock.now;
      await morning.detach();

      // An hour later Android kills the app in a pocket for three minutes:
      // those were ridden.
      final again = (await resumeAt(
        const Duration(minutes: 3),
        autoTick: false,
      ))!;
      addTearDown(again.detach);
      await again.tickNow();
      expect(again.state.value.view.wall, const Duration(minutes: 53));
      expect(
        again.state.value.view.rideClock,
        greaterThanOrEqualTo(const Duration(minutes: 52)),
      );
      await again.settled();
      final endedAt = clock.now;
      await again.finish();

      final detail = (await repo.rideDetail(session.rideId))!;
      expect(detail.ride.startedAt, started);
      // The drink was logged in the morning, and is stored in the morning.
      final drink = detail.intake.singleWhere(
        (i) => i.source == IntakeSource.manual.wire,
      );
      expect(drink.at, loggedAt);
      // The ride ended when it was ended, not fourteen hours earlier.
      expect(detail.ride.endedAt, endedAt);
    });

    test('a ride left open overnight and then ended ends where the app last '
        'saw it', () async {
      final session = await start();
      rideLive(session, Duration.zero, const Duration(minutes: 40));
      await session.settled();
      await session.detach();
      sensors.next = _riding;
      final morning = (await resumeAt(
        const Duration(hours: 14),
        autoTick: false,
      ))!;
      rideLive(
        morning,
        const Duration(minutes: 40),
        const Duration(minutes: 50),
      );
      await morning.settled();
      final lastSeen = clock.now;
      await morning.detach();

      clock.advance(const Duration(hours: 5));
      expect(await RideSession.endAbandoned(repo), session.rideId);
      final row = (await repo.rideDetail(session.rideId))!.ride;
      expect(row.endedAt, lastSeen);
      expect(row.movingSeconds, lessThanOrEqualTo(50 * 60));
    });

    test('a ride whose end was cut short is finished, not coached', () async {
      final session = await start();
      ride(session, Duration.zero, const Duration(minutes: 30));
      await session.settled();
      // The phone dies between the final snapshot and the end of the ride:
      // stand-in, the database refuses to mark it finished.
      await db.customStatement(
        'CREATE TRIGGER killed BEFORE UPDATE OF status ON rides '
        "WHEN NEW.status = 'finished' BEGIN SELECT RAISE(ABORT, 'killed'); END",
      );
      await expectLater(session.finish(), throwsA(anything));
      // Even then, the GPS and the notification were let go.
      expect(sensors.stopped, isTrue);
      expect(output.cleared, greaterThanOrEqualTo(1));
      final stuck = (await repo.activeRide())!;
      expect(stuck.status, 'active');
      await db.customStatement('DROP TRIGGER killed');

      final again = FakeSensors();
      final resumed = await RideSession.resume(
        repo: repo,
        sensors: again,
        output: FakeOutput(),
        keepAlive: keepAlive,
        options: const RideOptions(languageCode: 'en'),
        now: clock.call,
        autoTick: false,
      );
      expect(resumed, isNull);
      expect(again.started, isFalse);
      expect(await repo.activeRide(), isNull);
      final row = (await repo.rideDetail(session.rideId))!.ride;
      expect(row.status, 'finished');
      expect(row.movingSeconds, 30 * 60);
    });
  });

  test('a failed write is carried by the next one: no cue row is lost', () async {
    final session = await start();
    // The first cue's row cannot be written, once.
    await db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON cues '
      "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
    );
    ride(session, Duration.zero, const Duration(minutes: 21));
    await session.settled();
    expect(output.presented, isNotEmpty);
    expect((await repo.rideDetail(session.rideId))!.cues, isEmpty);
    await db.customStatement('DROP TRIGGER full');

    ride(session, const Duration(minutes: 21), const Duration(minutes: 90));
    session.logIntake(const ManualIntake(fluidMl: 200));
    await session.settled();
    await session.finish();

    final detail = (await repo.rideDetail(session.rideId))!;
    final presented = output.presented.map((p) => p.cue.id).toSet();
    expect(detail.cues.map((c) => c.engineId).toSet(), presented);
    for (final row in detail.cues) {
      expect(row.status, isNot('pending'), reason: '${row.engineId} closed');
    }
    expect(detail.intake.where((i) => i.source == IntakeSource.manual.wire), hasLength(1));
  });
  group('keeping the ride alive in a pocket', () {
    test(
      'a GPS ride runs the foreground service as a location service',
      () async {
        final session = await start();
        expect(keepAlive.starts, hasLength(1));
        final started = keepAlive.starts.single;
        expect(started.location, isTrue);
        expect(started.title, 'FuelCue is coaching your ride');
        expect(started.body, 'Cues will come by voice and vibration.');
        expect(started.channelName, 'Ride in progress');
        expect(keepAlive.running, isTrue);

        await session.finish();
        expect(keepAlive.running, isFalse);
      },
    );

    test(
      'with location refused the ride still gets the service, as a timer',
      () async {
        sensors.available = false;
        final session = await start();
        expect(sensors.started, isTrue);
        expect(keepAlive.starts.single.location, isFalse);
        expect(keepAlive.running, isTrue);

        await session.finish(discard: true);
        expect(keepAlive.running, isFalse);
      },
    );

    test(
      'detaching lets the service go, and resuming starts it again',
      () async {
        final session = await start();
        ride(session, Duration.zero, const Duration(minutes: 2));
        await session.detach();
        expect(keepAlive.running, isFalse);

        final resumed = await RideSession.resume(
          repo: repo,
          sensors: FakeSensors(),
          output: FakeOutput(),
          keepAlive: keepAlive,
          options: const RideOptions(languageCode: 'en'),
          now: clock.call,
          autoTick: false,
        );
        expect(resumed, isNotNull);
        expect(keepAlive.starts, hasLength(2));
        expect(keepAlive.running, isTrue);
        await resumed!.finish();
        expect(keepAlive.running, isFalse);
      },
    );

    test('a Tagalog rider sees Tagalog names in the phone\'s notification settings', () async {
      await start(options: const RideOptions(languageCode: 'tl'));
      expect(output.channelName, 'Mga paalala sa ride');
      expect(
        output.channelDescription,
        'Kung kailan kakain, iinom at magpapalamig.',
      );
      final started = keepAlive.starts.single;
      expect(started.channelName, 'Ride na tumatakbo');
      expect(started.title, 'Kino-coach ng FuelCue ang ride mo');
    });

    test('an English rider sees English ones', () async {
      await start();
      expect(output.channelName, 'Ride cues');
      expect(output.channelDescription, 'When to eat, drink and cool down.');
    });

    test(
      'minutes the phone slept through are counted, and the watchdog speaks',
      () async {
        final session = await start();
        keepAlive.bootClock = const Duration(hours: 7);
        await session.tickNow();
        keepAlive.bootClock = const Duration(hours: 7, seconds: 1);
        await session.tickNow();
        expect(session.state.value.view.wall, const Duration(seconds: 1));

        // The processor was asleep for five minutes: the stopwatch, which
        // stops with it, saw nothing; the phone's own clock saw it all.
        keepAlive.bootClock = const Duration(hours: 7, minutes: 5, seconds: 1);
        await session.tickNow();
        await session.settled();
        expect(
          session.state.value.view.wall,
          const Duration(minutes: 5, seconds: 1),
        );
        expect(
          output.presented.map((p) => p.cue.kind),
          contains(CueKind.watchdog),
        );
        await session.finish();
      },
    );
  });

  group('SleepAwareClock', () {
    test('follows the phone\'s clock from where the stopwatch was', () {
      final clock = SleepAwareClock();
      expect(
        clock.read(
          stopwatch: const Duration(seconds: 3),
          sinceBoot: const Duration(hours: 2),
        ),
        const Duration(seconds: 3),
      );
      expect(
        clock.read(
          stopwatch: const Duration(seconds: 4),
          sinceBoot: const Duration(hours: 2, minutes: 10),
        ),
        const Duration(minutes: 10, seconds: 3),
      );
    });

    test('uses the stopwatch when the phone has no clock to give', () {
      final clock = SleepAwareClock();
      expect(
        clock.read(stopwatch: const Duration(seconds: 9)),
        const Duration(seconds: 9),
      );
      expect(
        clock.read(stopwatch: const Duration(seconds: 10)),
        const Duration(seconds: 10),
      );
    });

    test('never runs backwards when the two disagree', () {
      final clock = SleepAwareClock();
      clock.read(stopwatch: Duration.zero, sinceBoot: const Duration(hours: 1));
      expect(
        clock.read(
          stopwatch: const Duration(seconds: 2),
          sinceBoot: const Duration(hours: 1, minutes: 5),
        ),
        const Duration(minutes: 5),
      );
      // The phone's clock could not be read this second; the stopwatch is
      // behind, because it slept.
      expect(
        clock.read(stopwatch: const Duration(seconds: 3)),
        const Duration(minutes: 5),
      );
    });
  });
}
