import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:fuel_engine/fuel_engine.dart';

import '../data/db/database.dart';
import '../data/repository.dart';
import '../l10n/app_localizations.dart';
import 'cue_text.dart';
import 'ride_io.dart';

/// How this rider wants cues delivered. Read once when the ride starts.
final class RideOptions {
  const RideOptions({
    required this.languageCode,
    this.voice = true,
    this.vibration = true,
    this.foodNames = const {},
  });

  final String languageCode;
  final bool voice;
  final bool vibration;

  /// Short spoken names of every food the rider could be told to eat.
  final Map<String, String> foodNames;

  static Future<RideOptions> load(Repository repo) async {
    final profile = await repo.profile();
    final language = profile?.language ?? 'en';
    final foods = await repo.foods();
    return RideOptions(
      languageCode: language,
      voice: await repo.setting(Repository.settingVoice) != 'off',
      vibration: await repo.setting(Repository.settingVibration) != 'off',
      foodNames: {
        for (final food in foods)
          food.id: CueText.shortName(
            language == 'tl' ? food.nameTl ?? food.name : food.name,
          ),
      },
    );
  }
}

/// What the ride screen draws: one frame of the ride.
@immutable
final class RideUi {
  const RideUi({required this.view, required this.gps});

  final RideView view;

  /// True while GPS is feeding the engine. False means it runs as a timer.
  final bool gps;
}

/// A ride in progress.
///
/// Owns the engine and connects it to the three things outside it: the
/// phone's movement ([RideSensors]), the rider ([CueOutput] and the screen),
/// and storage ([Repository]). The engine never reads a clock; this class
/// reads it once a second and hands it over.
///
/// Every change is written to the encrypted database as it happens, along
/// with a snapshot of the engine, so a ride survives the app being killed.
final class RideSession {
  RideSession._({
    required this.repo,
    required this.sensors,
    required this.output,
    required this.options,
    required this.rideId,
    required this.name,
    required this.startedAt,
    required RideEngine engine,
    required this._base,
    required this._climbBaseM,
  }) : _engine = engine,
       _wall = engine.view.wall,
       text = CueText(
         lookupL10n(Locale(options.languageCode)),
         foodNames: options.foodNames,
       ),
       state = ValueNotifier(RideUi(view: engine.view, gps: false));

  final Repository repo;
  final RideSensors sensors;
  final CueOutput output;
  final RideOptions options;
  final String rideId;
  final String name;
  final DateTime startedAt;

  /// The cue wording in the rider's language, shared with the screen so
  /// what is spoken and what is shown are the same sentence.
  final CueText text;

  /// The latest frame. The ride screen listens to this.
  final ValueNotifier<RideUi> state;

  final RideEngine _engine;
  final Duration _base;
  final Stopwatch _stopwatch = Stopwatch();
  final double _climbBaseM;

  Timer? _timer;
  StreamSubscription<CueAnswer>? _answers;
  Future<void> _writes = Future.value();
  Future<void> _io = Future.value();
  Duration _wall;
  Duration _savedAt = Duration.zero;
  Duration _sampledAt = Duration.zero;
  String? _presented;
  bool _gps = false;
  bool _closed = false;

  /// How often the snapshot is written when nothing else has happened.
  static const snapshotEvery = Duration(seconds: 15);

  /// How often a GPS fix is kept for the route.
  static const sampleEvery = Duration(seconds: 5);

  RideSetup get setup => _engine.setup;
  bool get isClosed => _closed;
  double get climbM => _climbBaseM + sensors.climbM;

  /// Starts a new ride from a plan.
  static Future<RideSession> start({
    required Repository repo,
    required RideSensors sensors,
    required CueOutput output,
    required RideOptions options,
    required RideSetup setup,
    required String name,
    String? planId,
    Now now = utcNow,
    bool autoTick = true,
  }) async {
    final startedAt = now();
    final rideId = await repo.startRide(
      setup: setup,
      name: name,
      startedAt: startedAt,
      planId: planId,
    );
    final session = RideSession._(
      repo: repo,
      sensors: sensors,
      output: output,
      options: options,
      rideId: rideId,
      name: name,
      startedAt: startedAt,
      engine: RideEngine(setup),
      base: Duration.zero,
      climbBaseM: 0,
    );
    await session._open(autoTick: autoTick);
    return session;
  }

  /// Picks up the ride that was running when the app was last closed, or
  /// returns null when there is none.
  static Future<RideSession?> resume({
    required Repository repo,
    required RideSensors sensors,
    required CueOutput output,
    required RideOptions options,
    Now now = utcNow,
    bool autoTick = true,
  }) async {
    final ride = await repo.activeRide();
    if (ride == null) return null;
    final engine = _restore(ride);
    if (engine == null) return null;
    // The ride's clock is real time since the start, but it never runs
    // backwards, even if the phone's clock was changed in between.
    final elapsed = now().difference(ride.startedAt);
    final resumedAt = engine.view.wall;
    final session = RideSession._(
      repo: repo,
      sensors: sensors,
      output: output,
      options: options,
      rideId: ride.id,
      name: ride.name,
      startedAt: ride.startedAt,
      engine: engine,
      base: elapsed > resumedAt ? elapsed : resumedAt,
      climbBaseM: ride.climbM.toDouble(),
    );
    await session._open(autoTick: autoTick);
    return session;
  }

  /// Closes a ride that was left open, without starting the sensors again.
  /// It ends at the last moment the app saw, not at "now": the hours since
  /// were not ridden.
  static Future<String?> endAbandoned(Repository repo) async {
    final ride = await repo.activeRide();
    if (ride == null) return null;
    final engine = _restore(ride);
    if (engine == null) {
      await repo.discardRide(ride.id);
      return null;
    }
    final events = engine.finish();
    final text = CueText(lookupL10n(const Locale('en')));
    await repo.recordRideStep(
      rideId: ride.id,
      startedAt: ride.startedAt,
      events: events,
      wording: text.sentence,
      snapshot: engine.toJson(),
      view: engine.view,
    );
    final summary = engine.summary;
    await repo.finishRide(
      rideId: ride.id,
      summary: summary,
      review: Review.of(summary),
      endedAt: ride.startedAt.add(summary.wall),
      climbM: ride.climbM,
    );
    return ride.id;
  }

  static RideEngine? _restore(RideRow ride) {
    final setup = Repository.setupOf(ride);
    if (setup == null) return null;
    final snapshot = ride.engineJson;
    if (snapshot == null) return RideEngine(setup);
    try {
      return RideEngine.restore(
        setup,
        (jsonDecode(snapshot) as Map).cast<String, Object?>(),
      );
    } on Object {
      // A snapshot that cannot be read is not worth losing the ride over:
      // start the rules again from the saved setup.
      return RideEngine(setup);
    }
  }

  Future<void> _open({required bool autoTick}) async {
    await output.prepare(languageCode: options.languageCode);
    _answers = output.responses.listen(
      (answer) => respond(answer.response, cueId: answer.cueId),
    );
    _gps = await sensors.start(
      notificationTitle: text.l10n.rideNotificationTitle,
      notificationBody: text.l10n.rideNotificationBody,
    );
    _publish();
    // A cue that was on screen when the app died is still the cue.
    final active = _engine.view.activeCue;
    if (active != null) _present(active);
    if (autoTick) {
      _stopwatch.start();
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => tickAt(_base + _stopwatch.elapsed, sensors.take()),
      );
    }
  }

  /// Advances the ride to [wall] (time since the start). Called once a
  /// second by the timer; tests call it directly.
  void tickAt(Duration wall, Motion motion) {
    if (_closed || wall <= _wall) return;
    _wall = wall;
    if (motion.hasFix) _gps = true;
    final events = _engine.tick(
      RideTick(
        wall: wall,
        speedMps: motion.speedMps,
        grade: motion.grade,
        distanceDeltaM: motion.distanceDeltaM,
      ),
    );
    _after(events);

    final lat = motion.latitude;
    final lon = motion.longitude;
    if (lat != null && lon != null && wall - _sampledAt >= sampleEvery) {
      _sampledAt = wall;
      _queue(
        () => repo.addSample(
          rideId: rideId,
          tS: wall.inSeconds,
          lat: lat,
          lon: lon,
          altitudeM: motion.altitudeM,
          speedMps: motion.speedMps,
        ),
      );
    }
  }

  /// The rider answered the cue on screen. [cueId] guards against an old
  /// notification being tapped after its cue has gone.
  void respond(CueResponse response, {String? cueId}) {
    if (_closed) return;
    final active = _engine.view.activeCue;
    if (active == null || (cueId != null && cueId != active.id)) return;
    _after(_engine.respond(active.id, response));
  }

  void logIntake(ManualIntake intake) {
    if (_closed) return;
    _after(_engine.logIntake(intake));
  }

  void refill() {
    if (_closed) return;
    _after(_engine.refillBottles());
  }

  void reportSymptom() {
    if (_closed) return;
    _after(_engine.reportSymptom());
  }

  void completeCatchUp(CatchUpKind kind) {
    if (_closed) return;
    _after(_engine.completeCatchUp(kind));
  }

  /// Ends the ride and stores its review. Returns the ride's id.
  Future<String> finish({bool discard = false}) async {
    if (_closed) return rideId;
    final events = _engine.finish();
    _after(events, force: true);
    _closed = true;
    _timer?.cancel();
    _stopwatch.stop();
    await _answers?.cancel();
    await _writes;
    final summary = _engine.summary;
    await repo.finishRide(
      rideId: rideId,
      summary: summary,
      review: Review.of(summary),
      endedAt: startedAt.add(summary.wall),
      climbM: climbM.round(),
      discard: discard,
    );
    await _io;
    await output.clear();
    await sensors.stop();
    return rideId;
  }

  /// Stops listening without ending the ride, for when the app shuts down.
  /// The ride stays active in the database and can be resumed.
  Future<void> detach() async {
    if (_closed) return;
    _save(const []);
    _closed = true;
    _timer?.cancel();
    _stopwatch.stop();
    await _answers?.cancel();
    await _writes;
    await _io;
    await sensors.stop();
  }

  void _after(List<EngineEvent> events, {bool force = false}) {
    for (final event in events) {
      switch (event) {
        case CueIssued(:final cue):
          _present(cue);
        case CueClosed(:final cue):
          if (_presented == cue.id) {
            _presented = null;
            _io = _io.then((_) => output.clear()).catchError(_ignore);
          }
        case IntakeLogged() ||
            BottlesRefilled() ||
            CatchUpOpened() ||
            CatchUpClosed():
          break;
      }
    }
    _publish();
    if (force || events.isNotEmpty || _wall - _savedAt >= snapshotEvery) {
      _save(events);
    }
  }

  void _present(Cue cue) {
    _presented = cue.id;
    final title = text.title(cue);
    final sentence = text.sentence(cue);
    final l10n = text.l10n;
    _io = _io
        .then(
          (_) => output.present(
            cue,
            title: title,
            sentence: sentence,
            voice: options.voice,
            vibration: options.vibration,
            actionLabels: [l10n.actionDone, l10n.actionLater, l10n.actionSkip],
          ),
        )
        .catchError(_ignore);
  }

  void _publish() => state.value = RideUi(view: _engine.view, gps: _gps);

  void _save(List<EngineEvent> events) {
    _savedAt = _wall;
    // Captured now, written in order: the snapshot must match these events.
    final snapshot = _engine.toJson();
    final view = _engine.view;
    final climb = climbM.round();
    _queue(
      () => repo.recordRideStep(
        rideId: rideId,
        startedAt: startedAt,
        events: events,
        wording: text.sentence,
        snapshot: snapshot,
        view: view,
        climbM: climb,
      ),
    );
  }

  void _queue(Future<void> Function() write) {
    _writes = _writes.then((_) => write()).catchError(_ignore);
  }

  /// A failed write or a silent speaker must never stop the ride. The next
  /// snapshot carries the same state again.
  static void _ignore(Object error, StackTrace stack) {
    assert(() {
      debugPrint('FuelCue ride: $error');
      return true;
    }());
  }

  /// Waits for everything queued so far to reach the database.
  @visibleForTesting
  Future<void> settled() async {
    await _writes;
    await _io;
  }
}
