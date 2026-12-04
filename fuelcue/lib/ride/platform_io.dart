import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:geolocator/geolocator.dart';
import 'package:vibration/vibration.dart';

import 'fix_tracker.dart';
import 'ride_io.dart';

/// The phone's GPS, kept alive by a foreground service so the ride keeps
/// running with the screen off and the phone in a pocket.
///
/// Nothing in here can be checked without a real device: it is the thin
/// layer between the plugins and [RideSensors], and it holds no rules.
/// Every rule about fixes lives in [FixTracker], which is tested.
final class PhoneSensors implements RideSensors {
  StreamSubscription<Position>? _positions;
  final FixTracker _track = FixTracker();

  /// When fixes arrived, on a clock the rider cannot set: the phone's
  /// wall clock and the satellites' can disagree by any amount.
  final Stopwatch _clock = Stopwatch()..start();

  @override
  Future<bool> start({
    required String notificationTitle,
    required String notificationBody,
  }) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return false;
      }

      final LocationSettings settings;
      if (defaultTargetPlatform == TargetPlatform.android) {
        settings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 1),
          foregroundNotificationConfig: ForegroundNotificationConfig(
            notificationTitle: notificationTitle,
            notificationText: notificationBody,
            notificationChannelName: 'Ride in progress',
            enableWakeLock: true,
            setOngoing: true,
          ),
        );
      } else {
        settings = const LocationSettings(accuracy: LocationAccuracy.high);
      }

      await _positions?.cancel();
      _positions = Geolocator.getPositionStream(locationSettings: settings)
          .listen(_onPosition, onError: (Object _) {});
      return true;
    } on Object {
      // No location plugin, no play services, a refused prompt: in every
      // case the ride still works as a timer.
      return false;
    }
  }

  void _onPosition(Position position) =>
      _track.add(fixOf(position), receivedAt: _clock.elapsed);

  /// The plugin fills a value the phone did not measure with 0.0 and says
  /// so only in its `has...` flags. Those become nulls here.
  @visibleForTesting
  static GpsFix fixOf(Position position) => (
    latitude: position.latitude,
    longitude: position.longitude,
    accuracyM: position.hasAccuracy ? position.accuracy : null,
    speedMps: position.hasSpeed ? position.speed : null,
    altitudeM: position.hasAltitude ? position.altitude : null,
    time: position.timestamp,
  );

  @override
  Motion take() => _track.take(now: _clock.elapsed);

  @override
  double get climbM => _track.climbM;

  @override
  Future<void> stop() async {
    await _positions?.cancel();
    _positions = null;
  }
}

/// The name the notification's background isolate uses to reach the app.
const _answerPort = 'fuelcue.cue.answers';

/// Runs when the rider taps Done, Later or Skip on the notification.
///
/// Android delivers this in a separate isolate, which shares no memory with
/// the app. It can only pass the tap along by name; if the app is not
/// running there is no ride to answer, and the tap is dropped.
@pragma('vm:entry-point')
void fuelCueNotificationTapped(NotificationResponse response) {
  final action = response.actionId;
  final cueId = response.payload;
  if (action == null || cueId == null) return;
  IsolateNameServer.lookupPortByName(_answerPort)?.send([cueId, action]);
}

/// Voice, vibration and a notification with three buttons.
///
/// [BLUEPRINT] "Voice first, then vibration, then the screen."
final class PhoneOutput implements CueOutput {
  final FlutterTts _tts = FlutterTts();
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final StreamController<CueAnswer> _answers = StreamController.broadcast();
  ReceivePort? _port;
  bool _ready = false;
  bool _canVibrate = false;
  bool _canSpeak = false;

  static const _notificationId = 4201;
  static const _catchUpNotificationId = 4202;
  static const _channelId = 'fuelcue.cues';

  @override
  Stream<CueAnswer> get responses => _answers.stream;

  @override
  Future<void> prepare({required String languageCode}) async {
    if (!_ready) {
      _ready = true;
      await _guard(_setUpNotifications);
      await _guard(() async {
        _canVibrate = await Vibration.hasVibrator();
      });
    }
    await _guard(() async {
      // Tagalog voices are not on every phone. English is the fallback:
      // a cue in the wrong accent is better than a silent one.
      final wanted = languageCode == 'tl' ? 'fil-PH' : 'en-US';
      final available = await _tts.isLanguageAvailable(wanted);
      await _tts.setLanguage(available == true ? wanted : 'en-US');
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1);
      await _tts.awaitSpeakCompletion(false);
      if (defaultTargetPlatform == TargetPlatform.android) {
        // Speak over music the way navigation apps do, then hand it back.
        await _tts.setAudioAttributesForNavigation();
      }
      _canSpeak = true;
    });
  }

  Future<void> _setUpNotifications() async {
    _port?.close();
    IsolateNameServer.removePortNameMapping(_answerPort);
    final port = ReceivePort();
    _port = port;
    IsolateNameServer.registerPortWithName(port.sendPort, _answerPort);
    port.listen((message) {
      if (message is List && message.length == 2) {
        _deliver(message[0] as String?, message[1] as String?);
      }
    });

    await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _deliver(response.payload, response.actionId),
      onDidReceiveBackgroundNotificationResponse: fuelCueNotificationTapped,
    );
    await _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  void _deliver(String? cueId, String? action) {
    if (cueId == null || action == null) return;
    // Buttons are named after their answer (see [_button]), never numbered.
    final response = CueResponse.values.asNameMap()[action];
    if (response != null && !_answers.isClosed) {
      _answers.add((cueId: cueId, response: response));
    }
  }

  @override
  Future<void> present(
    Cue cue, {
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required List<CueAction> actions,
  }) => _deliverMessage(
    notificationId: _notificationId,
    payload: cue.id,
    pattern: vibrationPattern(cue),
    title: title,
    sentence: sentence,
    voice: voice,
    vibration: vibration,
    actions: actions,
  );

  @override
  Future<void> presentCatchUp(
    CatchUpCard card, {
    required String id,
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required CueAction done,
  }) => _deliverMessage(
    notificationId: _catchUpNotificationId,
    payload: id,
    pattern: catchUpVibrationPattern(card),
    title: title,
    sentence: sentence,
    voice: voice,
    vibration: vibration,
    actions: [done],
  );

  Future<void> _deliverMessage({
    required int notificationId,
    required String payload,
    required List<int> pattern,
    required String title,
    required String sentence,
    required bool voice,
    required bool vibration,
    required List<CueAction> actions,
  }) async {
    if (vibration && _canVibrate) {
      await _guard(() => Vibration.vibrate(pattern: pattern));
    }
    if (voice && _canSpeak) {
      await _guard(() async {
        await _tts.stop();
        await _tts.speak(sentence);
      });
    }
    await _guard(
      () => _notifications.show(
        id: notificationId,
        title: title,
        body: sentence,
        payload: payload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            'Ride cues',
            channelDescription: 'When to eat, drink and cool down.',
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.public,
            styleInformation: BigTextStyleInformation(sentence),
            // The app speaks and vibrates itself, in its own patterns.
            playSound: false,
            enableVibration: false,
            autoCancel: false,
            actions: [for (final action in actions) _button(action)],
          ),
        ),
      ),
    );
  }

  /// The button's id is its answer's name, which [_deliver] maps back.
  static AndroidNotificationAction _button(CueAction action) =>
      AndroidNotificationAction(action.response.name, action.label);

  @override
  Future<void> clear() async {
    await _guard(() => _tts.stop());
    await _guard(() => _notifications.cancel(id: _notificationId));
    if (_canVibrate) await _guard(Vibration.cancel);
  }

  @override
  Future<void> clearCatchUp() =>
      _guard(() => _notifications.cancel(id: _catchUpNotificationId));

  @override
  Future<void> dispose() async {
    await clear();
    await clearCatchUp();
    _port?.close();
    _port = null;
    IsolateNameServer.removePortNameMapping(_answerPort);
    await _answers.close();
  }

  /// One channel failing (no TTS engine, notifications refused, no motor)
  /// must not silence the others.
  static Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      assert(() {
        debugPrint('FuelCue output: $error');
        return true;
      }());
    }
  }
}
