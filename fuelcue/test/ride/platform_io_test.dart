import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/ride/platform_io.dart';
import 'package:fuelcue/ride/ride_io.dart';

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

    setUp(() {
      stream = [];
      mock(
        'flutter.baseflow.com/geolocator',
        (call) async => switch (call.method) {
          'isLocationServiceEnabled' => true,
          'checkPermission' => 2, // whileInUse
          _ => null,
        },
      );
      mock('flutter.baseflow.com/geolocator_updates', (call) async {
        stream.add(call);
        return null;
      });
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
}
