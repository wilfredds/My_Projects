import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:geolocator/geolocator.dart';
import 'package:vibration/vibration.dart';

import 'fix_tracker.dart';
import 'ride_io.dart';

/// The app's own line to its Android side: `MainActivity.kt` and
/// `RideService.kt`.
abstract final class AppHost {
  static const channel = MethodChannel('app.fuelcue/ride');

  static final StreamController<void> _activityGone =
      StreamController.broadcast();

  /// Fires when Android has destroyed the app's window (the rider swiped
  /// FuelCue out of Recents) while the app itself, and the ride, carry on.
  static Stream<void> get activityGone {
    channel.setMethodCallHandler(_handle);
    return _activityGone.stream;
  }

  static Future<Object?> _handle(MethodCall call) async {
    if (call.method == 'activityGone') _activityGone.add(null);
    return null;
  }

  /// Sends the app to the background the way Home does, without closing
  /// it. Returns false when it could not.
  static Future<bool> moveTaskToBack() async {
    try {
      return await channel.invokeMethod<bool>('moveTaskToBack') ?? false;
    } on Object {
      return false;
    }
  }
}

/// The ride's foreground service (`RideService.kt`): the ongoing
/// notification, and the processor kept awake, for every ride, with GPS or
/// without it.
///
/// Android only, and never run here: there is no Android SDK in this
/// environment. See README, "What is and is not verified".
final class PhoneKeepAlive implements RideKeepAlive {
  /// Set once the phone has said it has no such clock, so a phone without
  /// the Android side is not asked again every second.
  bool _noClock = false;

  static bool get _android => defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> start({
    required String title,
    required String body,
    required String channelName,
    required String channelDescription,
    required bool location,
  }) async {
    if (!_android) return;
    try {
      await AppHost.channel.invokeMethod<bool>('startRide', {
        'title': title,
        'body': body,
        'channelName': channelName,
        'channelDescription': channelDescription,
        'location': location,
      });
    } on Object catch (error) {
      _log(error);
    }
  }

  @override
  Future<void> stop() async {
    if (!_android) return;
    try {
      await AppHost.channel.invokeMethod<void>('stopRide');
    } on Object catch (error) {
      _log(error);
    }
  }

  @override
  Future<Duration?> sinceBoot() async {
    if (_noClock || !_android) return null;
    try {
      final ms = await AppHost.channel.invokeMethod<int>('sinceBoot');
      return ms == null ? null : Duration(milliseconds: ms);
    } on MissingPluginException {
      _noClock = true;
      return null;
    } on Object {
      return null;
    }
  }

  static void _log(Object error) {
    assert(() {
      debugPrint('FuelCue keep-alive: $error');
      return true;
    }());
  }
}

/// The pre-ride check's questions, put to the phone: geolocator for
/// location, flutter_local_notifications for notifications, and the app's
/// own channel (`MainActivity.kt`) for battery optimisation and charge.
///
/// Android only, and never run on a phone here: there is no Android SDK in
/// this environment. See README, "What is and is not verified".
final class PhoneChecks implements PhoneReadiness {
  static bool get _android => defaultTargetPlatform == TargetPlatform.android;

  AndroidFlutterLocalNotificationsPlugin? get _notifications =>
      FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  @override
  Future<LocationAccess> location() => PhoneSensors.locationAccess();

  @override
  Future<LocationAccess> askLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.off;
      }
      // Asks for precise and approximate together. With approximate
      // already allowed, Android 12+ offers the switch to precise.
      return await PhoneSensors.accessOf(await Geolocator.requestPermission());
    } on Object {
      return location();
    }
  }

  @override
  Future<bool> notificationsAllowed() async {
    try {
      return await _notifications?.areNotificationsEnabled() ?? true;
    } on Object {
      return true;
    }
  }

  @override
  Future<bool> askNotifications() async {
    try {
      return await _notifications?.requestNotificationsPermission() ??
          await notificationsAllowed();
    } on Object {
      return notificationsAllowed();
    }
  }

  @override
  Future<bool> batteryUnrestricted() async {
    if (!_android) return true;
    try {
      return await AppHost.channel.invokeMethod<bool>('batteryUnrestricted') ??
          true;
    } on Object {
      return true;
    }
  }

  @override
  Future<int?> batteryLevel() async {
    if (!_android) return null;
    try {
      final level = await AppHost.channel.invokeMethod<int>('batteryLevel');
      return level != null && level >= 0 && level <= 100 ? level : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> openAppSettings() => _quietly(Geolocator.openAppSettings);

  @override
  Future<void> openLocationSettings() =>
      _quietly(Geolocator.openLocationSettings);

  @override
  Future<void> openNotificationSettings() =>
      _quietly(() async => _notifications?.openAppNotificationSettings());

  @override
  Future<void> openBatterySettings() => _quietly(
    () => AppHost.channel.invokeMethod<bool>('openBatterySettings'),
  );

  static Future<void> _quietly(Future<Object?> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      assert(() {
        debugPrint('FuelCue checks: $error');
        return true;
      }());
    }
  }
}

/// The phone's GPS.
///
/// It runs inside the app, not in a service of geolocator's own: the
/// ride's foreground service ([PhoneKeepAlive], of type location when GPS
/// is on) is what lets it carry on with the screen off. geolocator's own
/// foreground mode is not used on purpose: its service, notification and
/// wake lock outlived the ride whenever a second Flutter engine (the one
/// the notification buttons start) was attached to the plugin.
///
/// Nothing in here can be checked without a real device: it is the thin
/// layer between the plugins and [RideSensors], and it holds no rules.
/// Every rule about fixes lives in [FixTracker], which is tested.
final class PhoneSensors implements RideSensors {
  PhoneSensors({Stream<void>? activityGone})
    : _activityGone = activityGone ?? AppHost.activityGone;

  final Stream<void> _activityGone;
  StreamSubscription<Position>? _positions;
  StreamSubscription<void>? _gone;
  final FixTracker _track = FixTracker();

  /// When fixes arrived, on a clock the rider cannot set: the phone's
  /// wall clock and the satellites' can disagree by any amount.
  final Stopwatch _clock = Stopwatch()..start();

  /// How often the phone is asked for a fix. [BLUEPRINT] "lower GPS
  /// sampling" for battery: a fix every 3 s instead of every second. That
  /// is still four fixes in every [FixTracker.staleAfter] window, so one
  /// lost fix never reads as "GPS lost", and at 25 km/h it is a fix every
  /// 21 m, well inside the 150 m the slope is measured over. There is no
  /// distance filter on purpose: a rider stopped at a light would get no
  /// fixes at all, GPS would read as lost, and auto-pause would never see
  /// the stop.
  static const gpsInterval = Duration(seconds: 3);

  LocationAccess _access = LocationAccess.unavailable;
  bool _switchedOff = false;
  bool _lookingAgain = false;

  @override
  LocationAccess get access => _switchedOff ? LocationAccess.off : _access;

  @override
  Future<bool> start() async {
    try {
      // Only looks: asking, with an explanation, is the pre-ride check's
      // job. A prompt popping up at the start of a ride, or when a killed
      // ride is resumed in a pocket, would be the wrong moment.
      _access = await locationAccess();
      if (!_access.allowed) return false;

      await _listen();
      // geolocator stops its location updates when the app's window is
      // destroyed (StreamHandlerImpl.setActivity(null)), even though the
      // app and the ride carry on: ask for them again.
      _gone ??= _activityGone.listen((_) => _listenAgain());
      // With "approximate" only, every fix is too vague to use and GPS
      // stays off; [access] says why. The service is still a location one,
      // so precise fixes come through if the rider allows them mid-ride.
      return true;
    } on Object {
      // No location plugin, no play services: the ride works as a timer.
      return false;
    }
  }

  /// Location as the phone has it now, without asking.
  static Future<LocationAccess> locationAccess() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.off;
      }
      return await accessOf(await Geolocator.checkPermission());
    } on Object {
      return LocationAccess.unavailable;
    }
  }

  /// [permission] in the app's terms, with the precision looked up when
  /// location is allowed.
  static Future<LocationAccess> accessOf(LocationPermission permission) async {
    switch (permission) {
      case LocationPermission.denied:
        return LocationAccess.notAsked;
      case LocationPermission.deniedForever:
        return LocationAccess.blocked;
      case LocationPermission.unableToDetermine:
        return LocationAccess.unavailable;
      case LocationPermission.whileInUse || LocationPermission.always:
        try {
          return await Geolocator.getLocationAccuracy() ==
                  LocationAccuracyStatus.reduced
              ? LocationAccess.approximate
              : LocationAccess.ready;
        } on Object {
          return LocationAccess.ready;
        }
    }
  }

  static LocationSettings get _settings =>
      defaultTargetPlatform == TargetPlatform.android
      ? AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
          intervalDuration: gpsInterval,
        )
      : const LocationSettings(accuracy: LocationAccuracy.high);

  Future<void> _listen() async {
    await _positions?.cancel();
    _positions = Geolocator.getPositionStream(
      locationSettings: _settings,
    ).listen(_onPosition, onError: onGpsError);
  }

  Future<void> _listenAgain() async {
    if (_positions == null) return;
    try {
      await _listen();
    } on Object {
      // The ride carries on as a timer.
    }
  }

  /// The location stream's errors: the rider switched location off
  /// mid-ride, or took the permission away. GPS then reads as lost once
  /// the last fix is stale ([FixTracker.staleAfter]); this only says why.
  /// The stream itself stays open, and fixes come back by themselves when
  /// location is switched on again.
  @visibleForTesting
  void onGpsError(Object error) {
    if (error is LocationServiceDisabledException) {
      _switchedOff = true;
    } else if (error is PermissionDeniedException) {
      _access = LocationAccess.blocked;
    }
  }

  void _onPosition(Position position) {
    // A position, even a vague one, means location is on again.
    _switchedOff = false;
    // And whatever else was wrong (approximate only, refused) may have
    // been put right mid-ride: look again, so a later loss of GPS is not
    // blamed on something that no longer holds.
    if (_access != LocationAccess.ready && !_lookingAgain) {
      _lookingAgain = true;
      unawaited(
        locationAccess().then((now) {
          if (now != LocationAccess.unavailable) _access = now;
          _lookingAgain = false;
        }),
      );
    }
    _track.add(fixOf(position), receivedAt: _clock.elapsed);
  }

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
    await _gone?.cancel();
    _gone = null;
    final positions = _positions;
    _positions = null;
    await positions?.cancel();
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
  PhoneOutput({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final StreamController<CueAnswer> _answers = StreamController.broadcast();
  ReceivePort? _port;
  bool _ready = false;
  bool _canVibrate = false;
  bool _canSpeak = false;
  String _channelName = '';
  String _channelDescription = '';

  static const _notificationId = 4201;
  static const _catchUpNotificationId = 4202;
  static const _channelId = 'fuelcue.cues';

  @override
  Stream<CueAnswer> get responses => _answers.stream;

  @override
  Future<void> prepare({
    required String languageCode,
    required String channelName,
    required String channelDescription,
  }) async {
    _channelName = channelName;
    _channelDescription = channelDescription;
    if (!_ready) {
      _ready = true;
      await _guard(_setUpNotifications);
      await _guard(() async {
        _canVibrate = await Vibration.hasVibrator();
      });
    }
    // Created once, renamed whenever the rider's language changes: this is
    // the name they see in the phone's notification settings.
    await _guard(
      () async => _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            AndroidNotificationChannel(
              _channelId,
              channelName,
              description: channelDescription,
              importance: Importance.high,
              playSound: false,
              enableVibration: false,
            ),
          ),
    );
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
        // Speak as navigation does. Ducking the music under the cue comes
        // from the focus request in [_deliverMessage].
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
    port.listen(onButtonTapped);

    await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: onNotificationOpened,
      onDidReceiveBackgroundNotificationResponse: fuelCueNotificationTapped,
    );
    // No permission prompt here: the pre-ride check asks, with a reason,
    // before the ride ([PhoneChecks.askNotifications]). A prompt as the
    // ride starts, or when a killed ride resumes, would come at the wrong
    // moment, and one refused there was never explained.
  }

  /// A Done, Later or Skip tap, passed on by [fuelCueNotificationTapped].
  /// Those taps arrive only through the plugin's ActionBroadcastReceiver,
  /// which the manifest keeps unexported: no other app can send one.
  @visibleForTesting
  void onButtonTapped(Object? message) {
    if (message is List && message.length == 2) {
      final cueId = message[0];
      final action = message[1];
      if (cueId is String && action is String) _deliver(cueId, action);
    }
  }

  /// The rider opened the app from a notification. That is all it does:
  /// it answers nothing. This path starts at MainActivity, which every app
  /// on the phone can reach, and the plugin copies the action and payload
  /// straight from whatever intent arrived, so an answer here could be
  /// forged. The buttons never come this way (see [onButtonTapped]).
  @visibleForTesting
  void onNotificationOpened(NotificationResponse response) {}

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
        // Asks Android for transient focus that lets other sound duck: the
        // music drops under the cue and comes back when it ends.
        await _tts.speak(sentence, focus: true);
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
            _channelName,
            channelDescription: _channelDescription,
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
