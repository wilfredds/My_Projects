import 'package:fuel_engine/fuel_engine.dart';

/// A scripted rider for tests: rides the engine forward in fixed steps and
/// writes one line per cue, so a whole ride can be compared against a
/// hand-written transcript.
class Sim {
  Sim(this.setup, {this.step = const Duration(seconds: 30)})
    : engine = RideEngine(setup);

  final RideSetup setup;
  final Duration step;
  RideEngine engine;

  Duration wall = Duration.zero;
  final List<Cue> cues = [];
  final List<EngineEvent> events = [];

  /// One line per cue issued so far.
  List<String> get transcript => [for (final cue in cues) describe(cue)];

  /// Rides for [duration]. [answer] is asked about every cue as it appears;
  /// returning null leaves the cue alone. The default rider taps Done on
  /// everything at once.
  void ride(
    Duration duration, {
    double? kmh = 20,
    double grade = 0,
    CueResponse? Function(Cue cue)? answer,
  }) {
    final until = wall + duration;
    while (wall < until) {
      wall += step;
      tick(kmh: kmh, grade: grade, answer: answer);
    }
  }

  /// One tick at the current [wall] (advance [wall] yourself first to model
  /// a gap).
  void tick({
    double? kmh = 20,
    double grade = 0,
    CueResponse? Function(Cue cue)? answer,
  }) {
    _take(
      engine.tick(
        RideTick(
          wall: wall,
          speedMps: kmh == null ? null : kmh / 3.6,
          grade: grade,
        ),
      ),
      answer,
    );
  }

  void _take(List<EngineEvent> batch, CueResponse? Function(Cue cue)? answer) {
    events.addAll(batch);
    for (final event in batch) {
      if (event is! CueIssued) continue;
      cues.add(event.cue);
      final response = answer == null ? CueResponse.done : answer(event.cue);
      if (response != null) {
        events.addAll(engine.respond(event.cue.id, response));
      }
    }
  }

  /// Records the events of a direct engine call (refill, symptom...).
  void apply(List<EngineEvent> batch) => _take(batch, (_) => null);

  static String clock(Duration d) {
    final minutes = d.inMinutes.toString().padLeft(3, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  static String grams(double g) =>
      g == g.roundToDouble() ? g.round().toString() : g.toStringAsFixed(1);

  static String describe(Cue cue) {
    final b = StringBuffer('${clock(cue.rideClock)} ${cue.kind.wire}');
    if (cue.fluidMl > 0) b.write(' ${cue.fluidMl.round()}ml x${cue.sips}');
    if (cue.carbsG > 0) b.write(' ${grams(cue.carbsG)}g');
    final food = cue.food;
    if (food != null) b.write(' [${food.portions} ${food.foodId}]');
    final why = cue.eatReason;
    if (why != null && why != EatReason.scheduled) b.write(' ${why.name}');
    if (cue.withElectrolytes) b.write(' +electrolytes');
    if (cue.returned) {
      b.write(' returned');
    } else if (cue.presentation > 1) {
      b.write(' again');
    }
    if (cue.bottleEmpty) b.write(' empty');
    if (cue.band != null) b.write(' ${cue.band!.wire}');
    return b.toString();
  }
}

/// A 70 kg rider, untested, on a moderate ride with no forecast. Bottles are
/// not tracked unless a test asks for them, so refill cues do not appear in
/// transcripts that are about something else.
RideSetup setupFor({
  required Duration duration,
  double distanceKm = 0,
  Intensity intensity = Intensity.moderate,
  bool highCarb = false,
  double bottleMl = 0,
  List<HeatPoint> heat = const [],
  List<PackedFood> pantry = const [],
  List<SweatTest> sweatTests = const [],
  RouteProfile? route,
  CueConfirmation confirmation = CueConfirmation.assumeDone,
  double riderKg = 70,
}) {
  final km = distanceKm > 0 ? distanceKm : 20 * duration.inSeconds / 3600;
  return RideSetup(
    carb: Targets.carbs(
      plannedDuration: duration,
      intensity: intensity,
      highCarbEnabled: highCarb,
    ),
    sweat: SweatProfile(sweatTests),
    plannedDuration: duration,
    plannedDistanceKm: km,
    plannedClimbM: 0,
    riderMassKg: riderKg,
    intensity: intensity,
    bottleCapacityMl: bottleMl,
    heat: heat,
    pantry: pantry,
    route: route,
    confirmation: confirmation,
  );
}
