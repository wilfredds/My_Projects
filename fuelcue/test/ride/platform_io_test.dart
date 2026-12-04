import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/ride/platform_io.dart';
import 'package:fuelcue/ride/ride_io.dart';
import 'package:geolocator/geolocator.dart';

/// The real plugins, with their Android side replaced by recorders. What
/// Android then does with the calls (ducking, the foreground service, the
/// location client) can only be checked on a phone.

/// Speech that remembers whether each sentence asked for audio focus.
/// (flutter_tts only sends the focus flag on Android, and these tests run
/// on the build machine, so the call is caught before the channel.)
final class _RecordingTts extends FlutterTts {
  final List<({String text, bool focus})> spoken = [];

  @override
  Future<dynamic> speak(String text, {bool focus = false}) async {
    spoken.add((text: text, focus: focus));
    return 1;
  }
}

const _cue = Cue(
  id: 'c7',
  slotId: 's1',
  presentation: 1,
  kind: CueKind.drink,
  priority: CuePriority.drink,
  rideClock: Duration(minutes: 21),
  wall: Duration(minutes: 21),
  fluidMl: 150,
  sips: 5,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void mock(String channel, Future<Object?>? Function(MethodCall) handler) {
    messenger.setMockMethodCallHandler(MethodChannel(channel), handler);
    addTearDown(
      () => messenger.setMockMethodCallHandler(MethodChannel(channel), null),
    );
  }

  group('PhoneOutput', () {
    test(
      'a spoken cue asks for audio focus, so music ducks under it',
      () async {
        // Every other speech call succeeds: a phone with a working voice.
        mock('flutter_tts', (call) async => 1);
        final tts = _RecordingTts();
        final output = PhoneOutput(tts: tts);
        await output.prepare(
          languageCode: 'en',
          channelName: 'Ride cues',
          channelDescription: 'When to eat, drink and cool down.',
        );
        await output.present(
          _cue,
          title: 'Drink',
          sentence: 'Drink 150 mL now, about 5 big sips.',
          voice: true,
          vibration: false,
          actions: const [(response: CueResponse.done, label: 'Done')],
        );
        expect(tts.spoken, [
          (text: 'Drink 150 mL now, about 5 big sips.', focus: true),
        ]);
      },
    );

    test('a forged "open the app" intent answers nothing', () async {
      final output = PhoneOutput(tts: _RecordingTts());
      final answers = <CueAnswer>[];
      final sub = output.responses.listen(answers.add);
      addTearDown(sub.cancel);

      // What another app gets by starting MainActivity with
      // SELECT_NOTIFICATION and the extras actionId=skip, payload=c7: the
      // plugin hands it over as if the rider had tapped Skip.
      output.onNotificationOpened(
        const NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotificationAction,
          actionId: 'skip',
          payload: 'c7',
        ),
      );
      await pumpEventQueue();
      expect(answers, isEmpty);

      // The real buttons come through the unexported receiver.
      output.onButtonTapped(['c7', 'skip']);
      await pumpEventQueue();
      expect(answers, [(cueId: 'c7', response: CueResponse.skip)]);
    });

    test('nonsense from the buttons\' port is ignored', () async {
      final output = PhoneOutput(tts: _RecordingTts());
      final answers = <CueAnswer>[];
      final sub = output.responses.listen(answers.add);
      addTearDown(sub.cancel);
      output.onButtonTapped(['c7', 'explode']);
      output.onButtonTapped([7, 'done']);
      output.onButtonTapped('done');
      await pumpEventQueue();
      expect(answers, isEmpty);
    });
  });

  group('PhoneKeepAlive', () {
    test('starts and stops the ride service with the rider\'s words', () async {
      final calls = <MethodCall>[];
      mock('app.fuelcue/ride', (call) async {
        calls.add(call);
        return call.method == 'sinceBoot' ? 90061000 : true;
      });
      final keepAlive = PhoneKeepAlive();
      await keepAlive.start(
        title: 'Kino-coach ng FuelCue ang ride mo',
        body: 'Darating ang mga paalala sa boses at vibration.',
        channelName: 'Ride na tumatakbo',
        channelDescription:
            'Lumalabas habang kino-coach ng FuelCue ang ride mo.',
        location: false,
      );
      expect(
        await keepAlive.sinceBoot(),
        const Duration(milliseconds: 90061000),
      );
      await keepAlive.stop();

      expect(calls.map((c) => c.method), [
        'startRide',
        'sinceBoot',
        'stopRide',
      ]);
      expect(calls.first.arguments, {
        'title': 'Kino-coach ng FuelCue ang ride mo',
        'body': 'Darating ang mga paalala sa boses at vibration.',
        'channelName': 'Ride na tumatakbo',
        'channelDescription':
            'Lumalabas habang kino-coach ng FuelCue ang ride mo.',
        'location': false,
      });
    });

    test('without the Android side it does nothing and never throws', () async {
      final keepAlive = PhoneKeepAlive();
      await keepAlive.start(
        title: 't',
        body: 'b',
        channelName: 'c',
        channelDescription: 'd',
        location: true,
      );
      expect(await keepAlive.sinceBoot(), isNull);
      await keepAlive.stop();
    });
  });

  group('PhoneSensors', () {
    late List<MethodCall> stream;
    late List<String> asked;
    late bool serviceOn;
    late int permission;
    late int accuracy;

    setUp(() {
      stream = [];
      asked = [];
      serviceOn = true;
      permission = 2; // LocationPermission.whileInUse
      accuracy = 1; // LocationAccuracyStatus.precise
      mock('flutter.baseflow.com/geolocator', (call) async {
        asked.add(call.method);
        return switch (call.method) {
          'isLocationServiceEnabled' => serviceOn,
          'checkPermission' || 'requestPermission' => permission,
          'getLocationAccuracy' => accuracy,
          _ => null,
        };
      });
      mock('flutter.baseflow.com/geolocator_updates', (call) async {
        stream.add(call);
        return null;
      });
    });

    test('GPS asks for a fix every 3 s, precise, with no distance filter', () async {
      final sensors = PhoneSensors(activityGone: const Stream.empty());
      await sensors.start();
      await pumpEventQueue();
      final settings = (stream.single.arguments as Map).cast<String, Object?>();
      // [BLUEPRINT] "lower GPS sampling": a third of the fixes it used to
      // ask for, still four in every 12 s staleness window.
      expect(settings['timeInterval'], 3000);
      expect(PhoneSensors.gpsInterval, const Duration(seconds: 3));
      // Precise fixes: anything vaguer than 40 m is dropped anyway.
      expect(settings['accuracy'], LocationAccuracy.high.index);
      // A distance filter would starve a stopped rider of fixes, and
      // auto-pause would never see the stop.
      expect(settings['distanceFilter'], 0);
      await sensors.stop();
    });

    test('starting a ride never pops up the location prompt', () async {
      permission = 0; // denied, and the phone would still ask
      final sensors = PhoneSensors(activityGone: const Stream.empty());
      expect(await sensors.start(), isFalse);
      expect(asked, isNot(contains('requestPermission')));
      expect(sensors.access, LocationAccess.notAsked);
      expect(stream, isEmpty);

      // deniedForever. Android's checkPermission never sends it (only the
      // prompt's answer can; the pre-ride check remembers that), but iOS
      // does, and it must not lead to a prompt either.
      permission = 1;
      final blocked = PhoneSensors(activityGone: const Stream.empty());
      expect(await blocked.start(), isFalse);
      expect(blocked.access, LocationAccess.blocked);
      expect(asked, isNot(contains('requestPermission')));
    });

    test('with location switched off there is no GPS, and it says why', () async {
      serviceOn = false;
      final sensors = PhoneSensors(activityGone: const Stream.empty());
      expect(await sensors.start(), isFalse);
      expect(sensors.access, LocationAccess.off);
      expect(stream, isEmpty);
    });

    test('approximate location only: it listens, and says why GPS is off', () async {
      accuracy = 0; // LocationAccuracyStatus.reduced
      final sensors = PhoneSensors(activityGone: const Stream.empty());
      expect(await sensors.start(), isTrue);
      expect(sensors.access, LocationAccess.approximate);
      await pumpEventQueue();
      expect(stream.map((c) => c.method), ['listen']);
      await sensors.stop();
    });

    test('location switched off mid-ride is noticed, and so is its return', () async {
      final sensors = PhoneSensors(activityGone: const Stream.empty());
      await sensors.start();
      await pumpEventQueue();
      expect(sensors.access, LocationAccess.ready);

      Future<void> send(ByteData message) => messenger.handlePlatformMessage(
        'flutter.baseflow.com/geolocator_updates',
        message,
        (_) {},
      );
      const codec = StandardMethodCodec();
      // What geolocator's Android side sends when the rider switches
      // location off in the quick settings.
      await send(
        codec.encodeErrorEnvelope(
          code: 'LOCATION_SERVICES_DISABLED',
          message: 'Location services are disabled.',
        ),
      );
      await pumpEventQueue();
      expect(sensors.access, LocationAccess.off);
      expect(sensors.take().hasFix, isFalse);

      // Switched on again: the same stream carries on.
      await send(
        codec.encodeSuccessEnvelope({
          'latitude': 14.1,
          'longitude': 121.0,
          'timestamp': DateTime.utc(2026, 5, 10, 22).millisecondsSinceEpoch,
          'accuracy': 5.0,
          'speed': 7.0,
          'altitude': 600.0,
        }),
      );
      await pumpEventQueue();
      expect(sensors.access, LocationAccess.ready);
      expect(sensors.take().hasFix, isTrue);
      await sensors.stop();
    });

    test('a reason that no longer holds is dropped when fixes arrive', () async {
      accuracy = 0; // approximate only at the start
      final sensors = PhoneSensors(activityGone: const Stream.empty());
      await sensors.start();
      await pumpEventQueue();
      expect(sensors.access, LocationAccess.approximate);

      // Mid-ride the rider allows precise location: the next fix brings a
      // fresh look, so a later GPS loss is not blamed on approximate.
      accuracy = 1;
      await messenger.handlePlatformMessage(
        'flutter.baseflow.com/geolocator_updates',
        const StandardMethodCodec().encodeSuccessEnvelope({
          'latitude': 14.1,
          'longitude': 121.0,
          'timestamp': DateTime.utc(2026, 5, 10, 22).millisecondsSinceEpoch,
          'accuracy': 5.0,
          'speed': 7.0,
          'altitude': 600.0,
        }),
        (_) {},
      );
      await pumpEventQueue();
      expect(sensors.access, LocationAccess.ready);
      await sensors.stop();
    });

    test('GPS runs without geolocator\'s own foreground service', () async {
      final sensors = PhoneSensors(activityGone: const Stream.empty());
      expect(await sensors.start(), isTrue);
      await pumpEventQueue();
      expect(stream.map((c) => c.method), ['listen']);
      final settings = (stream.single.arguments as Map).cast<String, Object?>();
      // Its service, notification and wake lock were what outlived the
      // ride. The app's own RideService keeps GPS alive instead.
      expect(settings['foregroundNotificationConfig'], isNull);
      await sensors.stop();
    });

    test('GPS is asked for again when Android destroys the window', () async {
      final gone = StreamController<void>.broadcast();
      addTearDown(gone.close);
      final sensors = PhoneSensors(activityGone: gone.stream);
      await sensors.start();
      await pumpEventQueue();
      expect(stream.map((c) => c.method), ['listen']);

      // geolocator stopped its updates when the window went; the ride and
      // its foreground service did not.
      gone.add(null);
      await pumpEventQueue();
      expect(stream.map((c) => c.method), ['listen', 'cancel', 'listen']);

      // Once the ride is over, a closed window starts nothing.
      await sensors.stop();
      await pumpEventQueue();
      gone.add(null);
      await pumpEventQueue();
      expect(stream.map((c) => c.method), [
        'listen',
        'cancel',
        'listen',
        'cancel',
      ]);
    });

    test('the app hears when its window is gone', () async {
      final heard = <void>[];
      final sub = AppHost.activityGone.listen(heard.add);
      addTearDown(sub.cancel);
      await messenger.handlePlatformMessage(
        'app.fuelcue/ride',
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('activityGone'),
        ),
        (_) {},
      );
      await pumpEventQueue();
      expect(heard, hasLength(1));
    });
  });

  group('PhoneChecks', () {
    test('battery optimisation and charge come from the app\'s own channel', () async {
      final calls = <String>[];
      mock('app.fuelcue/ride', (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'batteryUnrestricted' => false,
          'batteryLevel' => 42,
          'openBatterySettings' => true,
          _ => null,
        };
      });
      final checks = PhoneChecks();
      expect(await checks.batteryUnrestricted(), isFalse);
      expect(await checks.batteryLevel(), 42);
      await checks.openBatterySettings();
      expect(calls, [
        'batteryUnrestricted',
        'batteryLevel',
        'openBatterySettings',
      ]);
    });

    test('a phone that cannot say is never nagged about battery', () async {
      final checks = PhoneChecks();
      expect(await checks.batteryUnrestricted(), isTrue);
      expect(await checks.batteryLevel(), isNull);
      await checks.openBatterySettings();
    });

    test('asking for location shows the prompt and reads the answer', () async {
      final asked = <String>[];
      mock('flutter.baseflow.com/geolocator', (call) async {
        asked.add(call.method);
        return switch (call.method) {
          'isLocationServiceEnabled' => true,
          'checkPermission' => 0,
          'requestPermission' => 2,
          'getLocationAccuracy' => 1,
          _ => true,
        };
      });
      final checks = PhoneChecks();
      expect(await checks.location(), LocationAccess.notAsked);
      expect(asked, isNot(contains('requestPermission')));
      expect(await checks.askLocation(), LocationAccess.ready);
      expect(asked, contains('requestPermission'));
      await checks.openAppSettings();
      await checks.openLocationSettings();
      expect(asked, containsAll(['openAppSettings', 'openLocationSettings']));
    });

    test('notifications are checked, asked for and opened through the plugin', () async {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      final calls = <String>[];
      mock('dexterous.com/flutter/local_notifications', (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'areNotificationsEnabled' => false,
          'requestNotificationsPermission' => true,
          _ => true,
        };
      });
      final checks = PhoneChecks();
      expect(await checks.notificationsAllowed(), isFalse);
      expect(await checks.askNotifications(), isTrue);
      await checks.openNotificationSettings();
      expect(calls, [
        'areNotificationsEnabled',
        'requestNotificationsPermission',
        'openAppNotificationSettings',
      ]);
    });
  });

  test('getting ready for a ride never pops up the notification prompt', () async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final calls = <String>[];
    mock('dexterous.com/flutter/local_notifications', (call) async {
      calls.add(call.method);
      return true;
    });
    mock('flutter_tts', (call) async => 1);
    final output = PhoneOutput(tts: _RecordingTts());
    await output.prepare(
      languageCode: 'en',
      channelName: 'Ride cues',
      channelDescription: 'When to eat, drink and cool down.',
    );
    // The pre-ride check asks, with a reason, before the ride.
    expect(calls, isNot(contains('requestNotificationsPermission')));
    expect(calls, contains('createNotificationChannel'));
    await output.dispose();
  });
}
