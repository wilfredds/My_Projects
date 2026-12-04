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

/// How this rider wants cues delivered, as it stood when the ride started.
/// Voice and vibration are read again before every cue, so a change made in
/// Settings mid-ride counts from the next cue on.
final class RideOptions {
  const RideOptions({
    required this.languageCode,
    this.voice = true,
    this.vibration = true,
    this.foods = const {},
  });

  final String languageCode;
  final bool voice;
  final bool vibration;

  /// How to say every food the rider could be told to eat: its short name
  /// and its portion, in the rider's language.
  final Map<String, FoodWords> foods;

  static Future<RideOptions> load(Repository repo) async {
    final profile = await repo.profile();
    final language = profile?.language ?? 'en';
    final foods = await repo.foods();
    return RideOptions(
      languageCode: language,
      voice: await repo.setting(Repository.settingVoice) != 'off',
      vibration: await repo.setting(Repository.settingVibration) != 'off',
      foods: {
        for (final food in foods)
          food.id: FoodWords.of(food, tagalog: language == 'tl'),
      },
    );
  }
}

/// What the ride screen draws: one frame of the ride.
@immutable
final class RideUi {
  const RideUi({
    required this.view,
    required this.gps,
    this.location = LocationAccess.ready,
  });

  final RideView view;

  /// True while GPS is feeding the engine: a usable fix in the last 12 s
  /// (`FixTracker.staleAfter`). False means it runs as a timer: before the
  /// first fix, with no location at all, or after the fixes have stopped
  /// coming.
  final bool gps;

  /// What the phone last said about location, so the screen can say why
  /// [gps] is false (location switched off, approximate only, refused).
  final LocationAccess location;
}

/// The ride's own clock: time since the session began.
///
/// Dart's [Stopwatch] stands still while the phone sleeps, so a ride timed
/// by it alone would lose the slept minutes without noticing.
/// [RideKeepAlive.sinceBoot] keeps counting through sleep, so it is used
/// whenever the phone gives a reading; the stopwatch covers the moments it
/// does not. Either way the clock never runs backwards, and a gap the phone
/// slept through shows up as a gap, which the engine answers with its
/// watchdog cue.
final class SleepAwareClock {
  /// The [RideKeepAlive.sinceBoot] reading at which the ride's clock read
  /// zero.
  Duration? _anchor;
  Duration _last = Duration.zero;

  /// The time since the start, given the stopwatch and, when there is one,
  /// a reading of the phone's own clock.
  Duration read({required Duration stopwatch, Duration? sinceBoot}) {
    var value = stopwatch;
    if (sinceBoot != null) {
      final anchor = _anchor ??= sinceBoot - stopwatch;
      value = sinceBoot - anchor;
    }
    if (value < _last) value = _last;
    return _last = value;
  }
}

/// A ride in progress.
///
/// Owns the engine and connects it to the four things outside it: the
/// phone's movement ([RideSensors]), the rider ([CueOutput] and the screen),
/// what keeps the phone awake ([RideKeepAlive]) and storage ([Repository]).
/// The engine never reads a clock; this class reads it once a second and
/// hands it over.
///
/// Every change is written to the encrypted database as it happens, along
/// with a snapshot of the engine, so a ride survives the app being killed.
final class RideSession {
  RideSession._({
    required this.repo,
    required this.sensors,
    required this.output,
    required this.keepAlive,
    required this.options,
    required this.rideId,
    required this.name,
    required this.startedAt,
    required RideEngine engine,
    required this._base,
    required this._skipped,
    required this._climbBaseM,
  }) : _engine = engine,
       _wall = engine.view.wall,
       _voice = options.voice,
       _vibration = options.vibration,
       text = CueText(
         lookupL10n(Locale(options.languageCode)),
         foods: options.foods,
       ),
       state = ValueNotifier(RideUi(view: engine.view, gps: false));

  final Repository repo;
  final RideSensors sensors;
  final CueOutput output;
  final RideKeepAlive keepAlive;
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

  /// Real time that passed while the ride was put away and is not part of
  /// its clock (see [resumeBridgesAtMost]). The ride's clock read zero at
  /// [startedAt] plus this, which is what turns a moment of the ride into
  /// a real time for storage. Kept in the snapshot under [_skippedKey].
  final Duration _skipped;
  final Stopwatch _stopwatch = Stopwatch();
  final SleepAwareClock _clock = SleepAwareClock();
  final double _climbBaseM;

  Timer? _timer;
  StreamSubscription<CueAnswer>? _answers;
  Future<void> _writes = Future.value();
  Future<void> _io = Future.value();
  Duration _wall;
  Duration _savedAt = Duration.zero;
  Duration _sampledAt = Duration.zero;
  String? _presented;
  String? _catchUpId;
  bool _voice;
  bool _vibration;
  bool _gps = false;
  bool _closed = false;

  /// Engine events not yet known to be in the database, oldest first. A
  /// failed write leaves them here and the next write carries them again
  /// (every row has a fixed id, so writing one twice is harmless).
  final List<EngineEvent> _unsaved = [];

  /// How many events have left [_unsaved] since the ride opened.
  int _stored = 0;

  /// How often the snapshot is written when nothing else has happened.
  static const snapshotEvery = Duration(seconds: 15);

  /// How often a GPS fix is kept for the route.
  static const sampleEvery = Duration(seconds: 5);

  /// The longest gap a resumed ride counts as ridden. A ride picked up a
  /// few minutes after Android killed the app was ridden through the gap;
  /// one picked up the next morning was not, and counting it would book
  /// hours of riding, distance and missed food that never happened.
  static const resumeBridgesAtMost = Duration(minutes: 30);

  /// Where [_skipped] lives in the stored snapshot, beside the engine's own
  /// keys (the engine ignores keys it does not know).
  static const _skippedKey = 'session.skippedUs';

  /// The real time at which the ride's clock read zero.
  DateTime get _origin => startedAt.add(_skipped);

  RideSetup get setup => _engine.setup;
  bool get isClosed => _closed;
  double get climbM => _climbBaseM + sensors.climbM;

  /// Starts a new ride from a plan.
  static Future<RideSession> start({
    required Repository repo,
    required RideSensors sensors,
    required CueOutput output,
    required RideKeepAlive keepAlive,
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
      keepAlive: keepAlive,
      options: options,
      rideId: rideId,
      name: name,
      startedAt: startedAt,
      engine: RideEngine(setup),
      base: Duration.zero,
      skipped: Duration.zero,
      climbBaseM: 0,
    );
    await session._connect();
    session._run(autoTick: autoTick);
    return session;
  }

  /// Picks up the ride that was running when the app was last closed, or
  /// returns null when there is none.
  static Future<RideSession?> resume({
    required Repository repo,
    required RideSensors sensors,
    required CueOutput output,
    required RideKeepAlive keepAlive,
    required RideOptions options,
    Now now = utcNow,
    bool autoTick = true,
  }) async {
    final ride = await repo.activeRide();
    if (ride == null) return null;
    final engine = _restore(ride);
    if (engine == null) return null;
    if (engine.view.finished) {
      // The app died between the last snapshot of an ending ride and the
      // end itself. There is nothing left to coach: finish the job.
      await _closeFinished(repo, ride, engine, _skippedOf(ride));
      return null;
    }
    // The gap is measured from the last moment the app saw the ride, in
    // the same real time its stored moments use. A short one was ridden
    // (the app was killed in a pocket) and counts; a long one does not, and
    // is set aside so that later moments are still stored at their real
    // time and a later short gap is still measured from the last sighting,
    // not from before the long one. The ride's clock never runs backwards,
    // even if the phone's clock was changed in between.
    var skipped = _skippedOf(ride);
    final resumedAt = engine.view.wall;
    final lastSeen = ride.startedAt.add(skipped).add(resumedAt);
    final gap = now().difference(lastSeen);
    var base = resumedAt;
    if (gap > resumeBridgesAtMost) {
      skipped += gap;
    } else if (gap > Duration.zero) {
      base = resumedAt + gap;
    }
    final session = RideSession._(
      repo: repo,
      sensors: sensors,
      output: output,
      keepAlive: keepAlive,
      options: options,
      rideId: ride.id,
      name: ride.name,
      startedAt: ride.startedAt,
      engine: engine,
      base: base,
      skipped: skipped,
      climbBaseM: ride.climbM.toDouble(),
    );
    await session._connect();
    // The ride may have been ended (or replaced) while the phone was
    // getting ready; then this session must not coach or write to it.
    final still = await repo.activeRide();
    if (still?.id != ride.id) {
      await session._abandon();
      return null;
    }
    session._run(autoTick: autoTick);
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
    final skipped = _skippedOf(ride);
    final events = engine.finish();
    final text = CueText(lookupL10n(const Locale('en')));
    await repo.recordRideStep(
      rideId: ride.id,
      startedAt: ride.startedAt.add(skipped),
      events: events,
      wording: text.sentence,
      snapshot: {...engine.toJson(), _skippedKey: skipped.inMicroseconds},
      view: engine.view,
    );
    await _closeFinished(repo, ride, engine, skipped);
    return ride.id;
  }

  static Future<void> _closeFinished(
    Repository repo,
    RideRow ride,
    RideEngine engine,
    Duration skipped,
  ) {
    final summary = engine.summary;
    return repo.finishRide(
      rideId: ride.id,
      summary: summary,
      review: Review.of(summary),
      endedAt: ride.startedAt.add(skipped).add(summary.wall),
      climbM: ride.climbM,
    );
  }

  /// The [_skipped] stored with [ride]'s snapshot; none for a ride saved
  /// before it was kept, or a snapshot that cannot be read.
  static Duration _skippedOf(RideRow ride) {
    final snapshot = ride.engineJson;
    if (snapshot == null) return Duration.zero;
    try {
      final value = (jsonDecode(snapshot) as Map)[_skippedKey];
      return value is num && value > 0
          ? Duration(microseconds: value.toInt())
          : Duration.zero;
    } on Object {
      return Duration.zero;
    }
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

  /// Gets the phone ready: voice, notification answers, GPS, and the
  /// foreground service that keeps all of it running in a pocket.
  Future<void> _connect() async {
    final l10n = text.l10n;
    await output.prepare(
      languageCode: options.languageCode,
      channelName: l10n.cueChannelName,
      channelDescription: l10n.cueChannelDescription,
    );
    _answers = output.responses.listen(_answered);
    // GPS counts as feeding the engine from its first fix, not from the
    // moment the location stream opened.
    final gps = await sensors.start();
    // With GPS or without it: a ride run as a timer needs the processor
    // awake with the screen off just as much.
    await _quietly(
      () => keepAlive.start(
        title: l10n.rideNotificationTitle,
        body: l10n.rideNotificationBody,
        channelName: l10n.rideChannelName,
        channelDescription: l10n.rideChannelDescription,
        location: gps,
      ),
    );
  }

  /// Undoes [_connect] for a session that will never run.
  Future<void> _abandon() async {
    _closed = true;
    await _answers?.cancel();
    await sensors.stop();
    await _quietly(keepAlive.stop);
  }

  /// Starts coaching.
  void _run({required bool autoTick}) {
    _publish();
    // A cue that was on screen when the app died is still the cue, and a
    // card that was open is still open.
    final view = _engine.view;
    final active = view.activeCue;
    if (active != null) _present(active);
    final card = view.catchUp;
    if (card != null) _presentCatchUp(card);
    if (autoTick) {
      _stopwatch.start();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => tickNow());
    }
  }

  /// One beat of the ride's own clock, which the timer runs once a second:
  /// reads the time (see [SleepAwareClock]) and the movement, and ticks.
  @visibleForTesting
  Future<void> tickNow() async {
    Duration? sinceBoot;
    try {
      sinceBoot = await keepAlive.sinceBoot();
    } on Object {
      sinceBoot = null;
    }
    if (_closed) return;
    final elapsed = _clock.read(
      stopwatch: _stopwatch.elapsed,
      sinceBoot: sinceBoot,
    );
    tickAt(_base + elapsed, sensors.take());
  }

  /// Advances the ride to [wall] (time since the start). Called once a
  /// second by the timer; tests call it directly.
  void tickAt(Duration wall, Motion motion) {
    if (_closed || wall <= _wall) return;
    _wall = wall;
    _gps = motion.hasFix;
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

  /// Every line of the card at once: the notification's Done.
  void completeAllCatchUp() {
    if (_closed) return;
    final card = _engine.view.catchUp;
    if (card == null) return;
    _after([
      for (final item in card.items) ..._engine.completeCatchUp(item.kind),
    ]);
  }

  void _answered(CueAnswer answer) {
    final card = _catchUpId;
    if (card != null && answer.cueId == card) {
      if (answer.response == CueResponse.done) completeAllCatchUp();
      return;
    }
    respond(answer.response, cueId: answer.cueId);
  }

  /// Ends the ride and stores its review. Returns the ride's id.
  ///
  /// Whatever happens to the database on the way, the GPS, the foreground
  /// service and the notifications are always let go.
  Future<String> finish({bool discard = false}) async {
    if (_closed) return rideId;
    final events = _engine.finish();
    _after(events, force: true);
    _closed = true;
    _timer?.cancel();
    _stopwatch.stop();
    try {
      await _answers?.cancel();
      await _writes;
      if (_unsaved.isNotEmpty) {
        // The last write failed: one more try before the ride is closed.
        _save(const []);
        await _writes;
      }
      final summary = _engine.summary;
      await repo.finishRide(
        rideId: rideId,
        summary: summary,
        review: Review.of(summary),
        endedAt: _origin.add(summary.wall),
        climbM: climbM.round(),
        discard: discard,
      );
    } finally {
      await _io;
      await _quietly(output.clear);
      await _quietly(output.clearCatchUp);
      await _quietly(sensors.stop);
      await _quietly(keepAlive.stop);
    }
    return rideId;
  }

  static Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error, stack) {
      _ignore(error, stack);
    }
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
    await _quietly(sensors.stop);
    await _quietly(keepAlive.stop);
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
        case CatchUpOpened(:final card):
          _presentCatchUp(card);
        case CatchUpClosed():
          if (_catchUpId != null) {
            _catchUpId = null;
            _io = _io.then((_) => output.clearCatchUp()).catchError(_ignore);
          }
        case IntakeLogged() || BottlesRefilled():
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
    final actions = [
      for (final answer in answersFor(cue))
        (response: answer, label: _label(answer)),
    ];
    _deliver(
      (voice, vibration) => output.present(
        cue,
        title: title,
        sentence: sentence,
        voice: voice,
        vibration: vibration,
        actions: actions,
      ),
    );
  }

  /// The card at a stop goes out on every channel a cue does, so a rider
  /// with the screen off hears what to do while they have hands free.
  void _presentCatchUp(CatchUpCard card) {
    final id = 'catch-up-${_wall.inMilliseconds}';
    _catchUpId = id;
    final l10n = text.l10n;
    final sentence = text.catchUpSentence(card);
    _deliver(
      (voice, vibration) => output.presentCatchUp(
        card,
        id: id,
        title: l10n.catchUpTitle,
        sentence: sentence,
        voice: voice,
        vibration: vibration,
        done: (response: CueResponse.done, label: l10n.catchUpAllDone),
      ),
    );
  }

  String _label(CueResponse answer) => switch (answer) {
    CueResponse.done => text.l10n.actionDone,
    CueResponse.later => text.l10n.actionLater,
    CueResponse.skip => text.l10n.actionSkip,
  };

  /// Queues one delivery, with Voice and Vibration as Settings has them
  /// now: the rider may have changed them since the ride started.
  void _deliver(Future<void> Function(bool voice, bool vibration) send) {
    _io = _io
        .then((_) async {
          await _readChannels();
          await send(_voice, _vibration);
        })
        .catchError(_ignore);
  }

  Future<void> _readChannels() async {
    try {
      _voice = await repo.setting(Repository.settingVoice) != 'off';
      _vibration = await repo.setting(Repository.settingVibration) != 'off';
    } on Object catch (error, stack) {
      // Keep what we had: a cue in the old way beats no cue.
      _ignore(error, stack);
    }
  }

  void _publish() => state.value = RideUi(
    view: _engine.view,
    gps: _gps,
    location: sensors.access,
  );

  void _save(List<EngineEvent> events) {
    _savedAt = _wall;
    // Captured now, written in order: the snapshot must match these events,
    // plus any from earlier writes that failed.
    _unsaved.addAll(events);
    final upTo = _stored + _unsaved.length;
    final snapshot = {
      ..._engine.toJson(),
      _skippedKey: _skipped.inMicroseconds,
    };
    final view = _engine.view;
    final climb = climbM.round();
    _queue(() async {
      final count = upTo - _stored;
      final batch = _unsaved.sublist(0, count);
      await repo.recordRideStep(
        rideId: rideId,
        startedAt: _origin,
        events: batch,
        wording: text.sentence,
        snapshot: snapshot,
        view: view,
        climbM: climb,
      );
      _unsaved.removeRange(0, count);
      _stored += count;
    });
  }

  void _queue(Future<void> Function() write) {
    _writes = _writes.then((_) => write()).catchError(_ignore);
  }

  /// A failed write or a silent speaker must never stop the ride. The next
  /// write carries the same state again, and the events that did not make
  /// it (see [_unsaved]).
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
