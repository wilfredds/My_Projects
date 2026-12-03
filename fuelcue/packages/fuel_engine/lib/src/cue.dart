import 'heat.dart';

/// What a cue is telling the rider to do. The engine never produces
/// wording: the app turns a [Cue] into text in the rider's language.
enum CueKind {
  /// The heat band has risen to Danger or above. Slow down, find shade.
  heatWarning('heat_warning'),

  /// The rider reported cramps or dizziness. Stop and cool down.
  coolDown('cool_down'),

  /// A routine shade stop in hot conditions.
  shadeStop('shade_stop'),

  /// The bottles are nearly empty (or empty).
  refill('refill'),

  /// Sip check.
  drink('drink'),

  /// Eat a portion.
  eat('eat'),

  /// A drink and an eating cue that fell due together.
  drinkAndEat('drink_and_eat'),

  /// Two eating cues in a row were not done.
  missedMeals('missed_meals'),

  /// Long ride: do not force plain water.
  plainWater('plain_water'),

  /// The phone suspended the app for a while.
  watchdog('watchdog');

  const CueKind(this.wire);

  /// Stable name for storage and sync.
  final String wire;

  static CueKind fromWire(String value) =>
      CueKind.values.firstWhere((k) => k.wire == value);

  bool get hasDrink => this == drink || this == drinkAndEat;
  bool get hasEat => this == eat || this == drinkAndEat;

  /// Whether Done means "I took this in". Everything else is a notice.
  bool get isIntake => hasDrink || hasEat;
}

/// [BLUEPRINT] "Priority is heat warning, then drink, then eat, then
/// information."
enum CuePriority { heat, drink, eat, info }

enum CueStatus { pending, done, later, skipped, missed }

enum CueResponse { done, later, skip }

/// Why an eating cue fired when it did.
enum EatReason { scheduled, first, climbAhead, tankLow }

/// The open product decision from the blueprint: does a cue count as done
/// only when tapped, or is it assumed done unless skipped?
enum CueConfirmation {
  /// Untouched cues count as done after a short wait. Safer on the bike,
  /// and the only mode that works with the phone in a pocket.
  assumeDone('assume_done'),

  /// Only a tap counts. More accurate, more fiddly.
  tapRequired('tap_required');

  const CueConfirmation(this.wire);
  final String wire;

  static CueConfirmation fromWire(String? value) => values.firstWhere(
    (c) => c.wire == value,
    orElse: () => CueConfirmation.assumeDone,
  );
}

/// Something the rider packed, as the engine sees it: an id to hand back,
/// what one portion contains, and how many portions there are.
final class PackedFood {
  const PackedFood({
    required this.id,
    required this.carbsPerPortionG,
    required this.quantity,
    this.sodiumPerPortionMg = 0,
    this.fluidPerPortionMl = 0,
    this.isDrink = false,
  });

  final String id;
  final double carbsPerPortionG;
  final double sodiumPerPortionMg;
  final double fluidPerPortionMl;
  final double quantity;
  final bool isDrink;

  Map<String, Object?> toJson() => {
    'id': id,
    'c': carbsPerPortionG,
    'na': sodiumPerPortionMg,
    'f': fluidPerPortionMl,
    'q': quantity,
    'd': isDrink,
  };

  static PackedFood fromJson(Map<String, Object?> json) => PackedFood(
    id: json['id']! as String,
    carbsPerPortionG: (json['c']! as num).toDouble(),
    sodiumPerPortionMg: (json['na']! as num).toDouble(),
    fluidPerPortionMl: (json['f']! as num).toDouble(),
    quantity: (json['q']! as num).toDouble(),
    isDrink: json['d']! as bool,
  );
}

/// "Half a banana": a packed food and how much of it.
final class FoodSuggestion {
  const FoodSuggestion({
    required this.foodId,
    required this.portions,
    required this.carbsG,
    required this.sodiumMg,
  });

  final String foodId;

  /// In halves: 0.5, 1, 1.5...
  final double portions;
  final double carbsG;
  final double sodiumMg;

  Map<String, Object?> toJson() => {
    'id': foodId,
    'p': portions,
    'c': carbsG,
    'na': sodiumMg,
  };

  static FoodSuggestion fromJson(Map<String, Object?> json) => FoodSuggestion(
    foodId: json['id']! as String,
    portions: (json['p']! as num).toDouble(),
    carbsG: (json['c']! as num).toDouble(),
    sodiumMg: (json['na']! as num).toDouble(),
  );
}

/// One instruction for the rider. Pure data.
final class Cue {
  const Cue({
    required this.id,
    required this.slotId,
    required this.presentation,
    required this.kind,
    required this.priority,
    required this.rideClock,
    required this.wall,
    this.urgent = false,
    this.returned = false,
    this.fluidMl = 0,
    this.sips = 0,
    this.carbsG = 0,
    this.food,
    this.eatReason,
    this.withElectrolytes = false,
    this.remainingKm,
    this.bottleEmpty = false,
    this.band,
  });

  /// Unique within the ride. Deterministic: "c1", "c2", ...
  final String id;

  /// The id of the first cue that gave this instruction. A cue that comes
  /// back after Later or Skip keeps its slot, so the review can tell "one
  /// instruction shown twice" from "two instructions".
  final String slotId;

  /// 1 the first time, 2 when it comes back, and so on.
  final int presentation;

  final CueKind kind;
  final CuePriority priority;

  /// Urgent cues ignore the descent hold and the nag floor.
  final bool urgent;

  /// True when this is a skipped cue coming back for its one return.
  final bool returned;

  /// Ride clock (moving time) and wall time (since the start) at issue.
  final Duration rideClock;
  final Duration wall;

  final double fluidMl;
  final int sips;
  final double carbsG;
  final FoodSuggestion? food;
  final EatReason? eatReason;

  /// "Add electrolytes to your next bottle" rides along with a drink cue.
  final bool withElectrolytes;

  /// For [CueKind.refill]: planned distance still to ride.
  final double? remainingKm;

  /// For [CueKind.refill]: the bottles are empty, not just low.
  final bool bottleEmpty;

  /// For heat cues: the band that triggered it.
  final HeatBand? band;

  Map<String, Object?> toJson() => {
    'id': id,
    'slot': slotId,
    'n': presentation,
    'kind': kind.wire,
    'prio': priority.name,
    'urgent': urgent,
    'returned': returned,
    'ride': rideClock.inMicroseconds,
    'wall': wall.inMicroseconds,
    'fluid': fluidMl,
    'sips': sips,
    'carbs': carbsG,
    'food': food?.toJson(),
    'why': eatReason?.name,
    'elec': withElectrolytes,
    'km': remainingKm,
    'empty': bottleEmpty,
    'band': band?.wire,
  };

  static Cue fromJson(Map<String, Object?> json) => Cue(
    id: json['id']! as String,
    slotId: json['slot']! as String,
    presentation: (json['n']! as num).toInt(),
    kind: CueKind.fromWire(json['kind']! as String),
    priority: CuePriority.values.byName(json['prio']! as String),
    urgent: json['urgent']! as bool,
    returned: json['returned']! as bool,
    rideClock: Duration(microseconds: (json['ride']! as num).toInt()),
    wall: Duration(microseconds: (json['wall']! as num).toInt()),
    fluidMl: (json['fluid']! as num).toDouble(),
    sips: (json['sips']! as num).toInt(),
    carbsG: (json['carbs']! as num).toDouble(),
    food: json['food'] == null
        ? null
        : FoodSuggestion.fromJson(
            (json['food']! as Map).cast<String, Object?>(),
          ),
    eatReason: json['why'] == null
        ? null
        : EatReason.values.byName(json['why']! as String),
    withElectrolytes: json['elec']! as bool,
    remainingKm: (json['km'] as num?)?.toDouble(),
    bottleEmpty: json['empty']! as bool,
    band: HeatBand.fromWire(json['band'] as String?),
  );
}

/// A cue and how it ended.
final class CueRecord {
  CueRecord(this.cue, {this.status = CueStatus.pending, this.assumed = false});

  final Cue cue;
  CueStatus status;

  /// True when "done" was assumed rather than tapped.
  bool assumed;

  Map<String, Object?> toJson() => {
    'cue': cue.toJson(),
    'status': status.name,
    'assumed': assumed,
  };

  static CueRecord fromJson(Map<String, Object?> json) => CueRecord(
    Cue.fromJson((json['cue']! as Map).cast<String, Object?>()),
    status: CueStatus.values.byName(json['status']! as String),
    assumed: json['assumed']! as bool,
  );
}

enum IntakeSource {
  cue('cue'),
  manual('manual'),
  catchUp('catch_up');

  const IntakeSource(this.wire);
  final String wire;
}

/// Something the rider ate or drank.
final class IntakeRecord {
  const IntakeRecord({
    required this.wall,
    required this.rideClock,
    required this.source,
    this.carbsG = 0,
    this.fluidMl = 0,
    this.sodiumMg = 0,
    this.foodId,
    this.cueId,
  });

  final Duration wall;
  final Duration rideClock;
  final IntakeSource source;
  final double carbsG;
  final double fluidMl;
  final double sodiumMg;
  final String? foodId;
  final String? cueId;

  Map<String, Object?> toJson() => {
    'wall': wall.inMicroseconds,
    'ride': rideClock.inMicroseconds,
    'src': source.name,
    'c': carbsG,
    'f': fluidMl,
    'na': sodiumMg,
    'food': foodId,
    'cue': cueId,
  };

  static IntakeRecord fromJson(Map<String, Object?> json) => IntakeRecord(
    wall: Duration(microseconds: (json['wall']! as num).toInt()),
    rideClock: Duration(microseconds: (json['ride']! as num).toInt()),
    source: IntakeSource.values.byName(json['src']! as String),
    carbsG: (json['c']! as num).toDouble(),
    fluidMl: (json['f']! as num).toDouble(),
    sodiumMg: (json['na']! as num).toDouble(),
    foodId: json['food'] as String?,
    cueId: json['cue'] as String?,
  );
}

enum CatchUpKind { refill, drink, eat, electrolytes, coolDown }

/// One line of the card shown at a stop.
final class CatchUpItem {
  const CatchUpItem(
    this.kind, {
    this.fluidMl = 0,
    this.sips = 0,
    this.carbsG = 0,
    this.food,
  });

  final CatchUpKind kind;
  final double fluidMl;
  final int sips;
  final double carbsG;
  final FoodSuggestion? food;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'f': fluidMl,
    'sips': sips,
    'c': carbsG,
    'food': food?.toJson(),
  };

  static CatchUpItem fromJson(Map<String, Object?> json) => CatchUpItem(
    CatchUpKind.values.byName(json['kind']! as String),
    fluidMl: (json['f']! as num).toDouble(),
    sips: (json['sips']! as num).toInt(),
    carbsG: (json['c']! as num).toDouble(),
    food: json['food'] == null
        ? null
        : FoodSuggestion.fromJson(
            (json['food']! as Map).cast<String, Object?>(),
          ),
  );
}

/// [BLUEPRINT] "After 30 seconds stationary, a catch-up card shows what to
/// do at this stop: refill, eat, cool down."
final class CatchUpCard {
  const CatchUpCard(this.items);

  final List<CatchUpItem> items;
}

/// What the engine reports back from a tick or a rider action. The app
/// persists these and renders them; it never recomputes them.
sealed class EngineEvent {
  const EngineEvent();
}

final class CueIssued extends EngineEvent {
  const CueIssued(this.cue);
  final Cue cue;
}

final class CueClosed extends EngineEvent {
  const CueClosed(this.cue, this.status, {required this.assumed});
  final Cue cue;
  final CueStatus status;
  final bool assumed;
}

final class IntakeLogged extends EngineEvent {
  const IntakeLogged(this.record);
  final IntakeRecord record;
}

final class BottlesRefilled extends EngineEvent {
  const BottlesRefilled();
}

final class CatchUpOpened extends EngineEvent {
  const CatchUpOpened(this.card);
  final CatchUpCard card;
}

final class CatchUpClosed extends EngineEvent {
  const CatchUpClosed();
}
