import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:uuid/uuid.dart';

import 'db/database.dart';
import 'server_rules.dart';

export 'server_rules.dart' show cleanText, hasRefusedCharacters, roundTo;

typedef Now = DateTime Function();

DateTime utcNow() => DateTime.now().toUtc();

/// How far the rider's clock is ahead of UTC at the moment [utc].
typedef UtcOffset = Duration Function(DateTime utc);

/// The phone's own time zone, daylight saving included.
Duration phoneUtcOffset(DateTime utc) => utc.toLocal().timeZoneOffset;

/// The limits the app validates against before anything is saved.
///
/// Each one is either the same number as the server's CHECK constraint for
/// that column (supabase/migrations/0001_init.sql, mirrored in
/// [ServerRules]) or a stricter one chosen for the rider, so a value the app
/// accepts is always a value the server accepts.
/// `test/data/server_rules_test.dart` pairs every limit with its CHECK and
/// fails if one drifts.
abstract final class Limits {
  static const weightKgMin = 30.0;
  static const weightKgMax = 250.0;

  /// Body weight is stored to 0.01 kg (numeric(5,2)).
  static const weightDecimals = 2;
  static const birthYearMin = 1900;
  static const maxHeartRateMin = 100;
  static const maxHeartRateMax = 230;

  /// The longest ride that can be planned. Rides themselves are recorded up
  /// to [rideDistanceKmMax]. 600 km also fits the longest plannable time
  /// ([durationMinMax], 12 hours).
  static const planDistanceKmMax = 600.0;
  static const rideDistanceKmMax = 1000.0;

  /// A plan's distance is stored to 0.01 km (numeric(6,2)).
  static const distanceDecimals = 2;
  static const climbMMax = 15000;
  static const durationMinMin = 15;
  static const durationMinMax = 720;
  static const bottlesMax = 6;
  static const bottleMlMin = 250;
  static const bottleMlMax = 1500;

  /// How many of one food the planner's stepper can pack.
  static const packedQuantityMax = 20.0;
  static const foodCarbsMax = 200.0;

  /// Carbohydrate is stored to 0.1 g (numeric(5,1)).
  static const carbsDecimals = 1;
  static const foodSodiumMax = 5000;
  static const foodFluidMax = 2000;
  static const foodNameMax = 60;
  static const portionLabelMax = 40;
  static const planNameMax = 80;

  /// Text that never leaves the phone (a ride's name).
  static const textMax = 80;
  static const sweatDurationMinMin = 30;
  static const sweatDurationMinMax = 360;
  static const sweatFluidMlMax = 5000;
  static const sweatUrineMlMax = 3000;
  static const heatIndexMin = 10.0;
  static const heatIndexMax = 60.0;

  /// A heat index is stored to 0.1 °C (numeric(4,1)).
  static const heatDecimals = 1;

  /// The minimum age to use the app. A decision for the owner to confirm
  /// with whoever reviews the privacy notice.
  static const minimumAge = 18;
}

/// A food chosen in the planner, with how many the rider is bringing.
final class PackedItem {
  const PackedItem(this.food, this.quantity);
  final FoodRow food;
  final double quantity;
}

/// What the planner screen collects before the engine sees it.
final class PlanDraft {
  const PlanDraft({
    required this.name,
    required this.distanceKm,
    required this.climbM,
    required this.duration,
    required this.startTime,
    required this.intensity,
    required this.bottles,
    required this.bottleMl,
    this.packed = const [],
    this.heat = const [],
    this.route,
    this.weatherLat,
    this.weatherLon,
    this.id,
  });

  final String? id;
  final String name;
  final double distanceKm;
  final int climbM;
  final Duration duration;
  final DateTime startTime;
  final Intensity intensity;
  final int bottles;
  final int bottleMl;
  final List<PackedItem> packed;
  final List<HeatPoint> heat;
  final RouteProfile? route;
  final double? weatherLat;
  final double? weatherLon;
}

/// A finished ride with everything the review screen shows.
final class RideDetail {
  const RideDetail(this.ride, this.cues, this.intake);
  final RideRow ride;
  final List<CueRow> cues;
  final List<IntakeLogRow> intake;
}

/// All reads and writes of the rider's data. Screens and controllers go
/// through here; nothing else touches the database.
final class Repository {
  Repository(
    this.db, {
    this._now = utcNow,
    this._utcOffset = phoneUtcOffset,
    this._uuid = const Uuid(),
  });

  final AppDatabase db;
  final Now _now;
  final UtcOffset _utcOffset;
  final Uuid _uuid;

  String newId() => _uuid.v4();

  // ---------------------------------------------------------------------------
  // Device settings (never synced)
  // ---------------------------------------------------------------------------

  static const settingVoice = 'cue.voice';
  static const settingVibration = 'cue.vibration';

  /// Off unless the rider turns it on: voice and vibration are how cues
  /// arrive, and a screen held on is the biggest drain on the battery.
  static const settingKeepScreenOn = 'ride.keep_screen_on';

  /// 'on' once the pre-ride check has shown its battery-optimisation
  /// explanation. It is shown once; Settings keeps a way back to it.
  static const settingBatteryPromptSeen = 'ride.battery_prompt_seen';

  /// 'on' once the location prompt has answered "refused for good". Android
  /// only says so when asked, never when the app merely looks, so the
  /// pre-ride check remembers it and offers the phone's Settings instead of
  /// a prompt that would not show. 'off' again once location is allowed.
  static const settingLocationRefused = 'ride.location_refused';

  static const settingLastSync = 'sync.last_ok';

  Future<String?> setting(String key) async {
    final row = await (db.select(
      db.settings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) => db
      .into(db.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Stream<Map<String, String>> watchSettings() => db
      .select(db.settings)
      .watch()
      .map((rows) => {for (final r in rows) r.key: r.value});

  // ---------------------------------------------------------------------------
  // Profile
  // ---------------------------------------------------------------------------

  Stream<ProfileRow?> watchProfile() => (db.select(
    db.profiles,
  )..where((p) => p.deletedAt.isNull())).watchSingleOrNull();

  Future<ProfileRow?> profile() => (db.select(
    db.profiles,
  )..where((p) => p.deletedAt.isNull())).getSingleOrNull();

  /// The `updated_at` of a profile no one has edited since onboarding.
  ///
  /// Older than any real edit, so the newest-edit-wins sync treats it as
  /// such: on a new phone, the profile restored from the rider's account
  /// replaces onboarding's answers instead of being overwritten by them, and
  /// on a first backup, with nothing in the account yet, it goes up as it is.
  /// The first real edit (the profile screen, a weigh-in) stamps the time.
  static final untouchedProfile = DateTime.utc(1970);

  /// Creates the profile at the end of onboarding. Recording consent here,
  /// with its version and time, is what lets the rider's agreement be shown
  /// later. See [untouchedProfile] for its `updated_at`.
  Future<void> createProfile({
    required double weightKg,
    required int birthYear,
    required String experienceLevel,
    required String language,
    required int consentVersion,
  }) async {
    final now = _now();
    weightKg = roundTo(weightKg, Limits.weightDecimals);
    await db
        .into(db.profiles)
        .insertOnConflictUpdate(
          ProfilesCompanion.insert(
            weightKg: weightKg,
            birthYear: birthYear,
            experienceLevel: Value(experienceLevel),
            language: Value(language),
            consentVersion: Value(consentVersion),
            consentedAt: Value(now),
            updatedAt: untouchedProfile,
          ),
        );
    await logWeight(now, weightKg);
  }

  /// Records that the rider has just agreed to consent text [version].
  Future<void> renewConsent(int version) => updateProfile(
    ProfilesCompanion(
      consentVersion: Value(version),
      consentedAt: Value(_now()),
    ),
  );

  Future<void> updateProfile(ProfilesCompanion changes) =>
      (db.update(db.profiles)..where((p) => p.id.equals(Profiles.me))).write(
        changes.copyWith(updatedAt: Value(_now()), dirty: const Value(true)),
      );

  // ---------------------------------------------------------------------------
  // Weight
  // ---------------------------------------------------------------------------

  /// The rider's calendar day at [moment] (now when null), written as
  /// midnight UTC on that date: the form [WeightEntry.day] uses, and the
  /// `asOf` [WeightTrend.average] expects. A weigh-in belongs to the day on
  /// the rider's clock, so at 06:00 in Manila (22:00 UTC the day before)
  /// this is already the new day.
  DateTime localDay([DateTime? moment]) {
    final utc = (moment ?? _now()).toUtc();
    final local = utc.add(_utcOffset(utc));
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// The stored key of the rider's calendar day at [day].
  String dayKey(DateTime day) {
    final local = localDay(day);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  /// Today's weigh-in. On the rider's clock, like every weight.
  Future<void> logWeightToday(double kg) => logWeight(_now(), kg);

  /// The seven-day average weight, as of the rider's today.
  double? weightAverage(Iterable<WeightEntry> entries) =>
      WeightTrend.average(entries, localDay());

  Future<void> logWeight(DateTime day, double kg) async {
    final now = _now();
    // Stored as the server stores it (0.01 kg), so the two copies agree.
    kg = roundTo(kg, Limits.weightDecimals);
    await db
        .into(db.weightLogs)
        .insertOnConflictUpdate(
          WeightLogsCompanion.insert(
            loggedOn: dayKey(day),
            weightKg: kg,
            updatedAt: now,
            deletedAt: const Value(null),
            dirty: const Value(true),
          ),
        );
    final profile = await this.profile();
    if (profile != null && profile.weightKg != kg) {
      await updateProfile(ProfilesCompanion(weightKg: Value(kg)));
    }
  }

  Stream<List<WeightEntry>> watchWeights() =>
      (db.select(db.weightLogs)
            ..where((w) => w.deletedAt.isNull())
            ..orderBy([(w) => OrderingTerm.desc(w.loggedOn)])
            ..limit(60))
          .watch()
          .map(
            (rows) => [
              for (final r in rows)
                WeightEntry(
                  DateTime.parse('${r.loggedOn}T00:00:00Z'),
                  r.weightKg,
                ),
            ],
          );

  // ---------------------------------------------------------------------------
  // Sweat tests
  // ---------------------------------------------------------------------------

  Stream<List<SweatTestRow>> watchSweatTests() =>
      (db.select(db.sweatTests)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.testedAt)]))
          .watch();

  /// The rider's tests in the engine's form, oldest first.
  Future<List<SweatTest>> sweatTests() async {
    final rows =
        await (db.select(db.sweatTests)
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.testedAt)]))
            .get();
    return [for (final r in rows) sweatTestOf(r)];
  }

  /// A stored test in the engine's form.
  static SweatTest sweatTestOf(SweatTestRow r) => SweatTest(
    weightBeforeKg: r.weightBeforeKg,
    weightAfterKg: r.weightAfterKg,
    fluidDrunkMl: r.fluidDrunkMl.toDouble(),
    urineMl: r.urineMl.toDouble(),
    duration: Duration(minutes: r.durationMin),
    heatIndexC: r.heatIndexC,
  );

  /// Saves a sweat test. Only a usable one may be saved: a weighing slip
  /// must never become a drinking target.
  ///
  /// The inputs are first rounded to what the server keeps (weights to
  /// 0.01 kg, millilitres and minutes to whole numbers), and the rate is
  /// worked out from those. The server checks that the stored rate agrees
  /// with the stored inputs to 0.01 L/h; a rate from the unrounded weights
  /// can be 0.02 L/h off on a 30-minute test, and would be refused.
  Future<void> addSweatTest(SweatTest typed) async {
    final test = SweatTest(
      weightBeforeKg: roundTo(typed.weightBeforeKg, Limits.weightDecimals),
      weightAfterKg: roundTo(typed.weightAfterKg, Limits.weightDecimals),
      fluidDrunkMl: typed.fluidDrunkMl.roundToDouble(),
      urineMl: typed.urineMl.roundToDouble(),
      duration: Duration(minutes: typed.duration.inMinutes),
      heatIndexC: typed.heatIndexC == null
          ? null
          : roundTo(typed.heatIndexC!, Limits.heatDecimals),
    );
    if (!test.isUsable) {
      throw ArgumentError('This sweat test is not plausible enough to save.');
    }
    final now = _now();
    await db
        .into(db.sweatTests)
        .insert(
          SweatTestsCompanion.insert(
            id: newId(),
            testedAt: now,
            weightBeforeKg: test.weightBeforeKg,
            weightAfterKg: test.weightAfterKg,
            fluidDrunkMl: test.fluidDrunkMl.round(),
            urineMl: Value(test.urineMl.round()),
            durationMin: test.duration.inMinutes,
            heatIndexC: Value(test.heatIndexC),
            sweatRateLPerH: roundTo(test.rateLPerH, 2),
            updatedAt: now,
          ),
        );
  }

  Future<void> deleteSweatTest(String id) =>
      (db.update(db.sweatTests)..where((t) => t.id.equals(id))).write(
        SweatTestsCompanion(
          deletedAt: Value(_now()),
          updatedAt: Value(_now()),
          dirty: const Value(true),
        ),
      );

  // ---------------------------------------------------------------------------
  // Baon library
  // ---------------------------------------------------------------------------

  Stream<List<FoodRow>> watchFoods() =>
      (db.select(db.foods)
            ..where((f) => f.deletedAt.isNull())
            ..orderBy([
              (f) => OrderingTerm.asc(f.builtIn),
              (f) => OrderingTerm.asc(f.isDrink),
              (f) => OrderingTerm.asc(f.name),
            ]))
          .watch();

  Future<List<FoodRow>> foods() =>
      (db.select(db.foods)..where((f) => f.deletedAt.isNull())).get();

  Future<void> saveFood({
    String? id,
    required String name,
    required String portionLabel,
    required double carbsG,
    required int sodiumMg,
    required int fluidMl,
    required bool isDrink,
  }) async {
    final now = _now();
    final companion = FoodsCompanion(
      name: Value(cleanText(name, max: Limits.foodNameMax)),
      portionLabel: Value(cleanText(portionLabel, max: Limits.portionLabelMax)),
      carbsG: Value(
        roundTo(carbsG.clamp(0, Limits.foodCarbsMax), Limits.carbsDecimals),
      ),
      sodiumMg: Value(sodiumMg.clamp(0, Limits.foodSodiumMax)),
      fluidMl: Value(fluidMl.clamp(0, Limits.foodFluidMax)),
      isDrink: Value(isDrink),
      updatedAt: Value(now),
      dirty: const Value(true),
    );
    if (id == null) {
      await db
          .into(db.foods)
          .insert(
            companion.copyWith(id: Value(newId()), builtIn: const Value(false)),
          );
    } else {
      // Built-in foods are read-only: the filter makes that a fact, not a
      // convention the screens have to remember.
      await (db.update(db.foods)
            ..where((f) => f.id.equals(id) & f.builtIn.equals(false)))
          .write(companion);
    }
  }

  Future<void> deleteFood(String id) =>
      (db.update(
        db.foods,
      )..where((f) => f.id.equals(id) & f.builtIn.equals(false))).write(
        FoodsCompanion(
          deletedAt: Value(_now()),
          updatedAt: Value(_now()),
          dirty: const Value(true),
        ),
      );

  // ---------------------------------------------------------------------------
  // Plans
  // ---------------------------------------------------------------------------

  /// Built-in Baon foods the brief suggests when the rider has not packed
  /// enough, best first: a banana, then suman. Ids from
  /// assets/baon/builtin_foods.json, which never change.
  static const suggestedFoodIds = [
    'f00d0000-0000-4000-8000-000000000001', // banana
    'f00d0000-0000-4000-8000-000000000003', // suman
  ];

  /// Everything the engine needs to plan [draft] for this rider.
  Future<PlanInput> planInput(PlanDraft draft) async {
    final profile = await this.profile();
    final everyday = {
      for (final food in await foods())
        if (suggestedFoodIds.contains(food.id)) food.id: food,
    };
    return PlanInput(
      riderMassKg: profile?.weightKg ?? 70,
      distanceKm: draft.distanceKm,
      climbM: draft.climbM.toDouble(),
      plannedDuration: draft.duration,
      intensity: draft.intensity,
      bottles: draft.bottles,
      bottleMl: draft.bottleMl.toDouble(),
      highCarbEnabled: profile?.highCarbEnabled ?? false,
      packed: [
        for (final item in draft.packed)
          if (item.quantity > 0)
            PackedFood(
              id: item.food.id,
              carbsPerPortionG: item.food.carbsG,
              quantity: item.quantity,
              sodiumPerPortionMg: item.food.sodiumMg.toDouble(),
              fluidPerPortionMl: item.food.fluidMl.toDouble(),
              isDrink: item.food.isDrink,
            ),
      ],
      sweatTests: await sweatTests(),
      heat: draft.heat,
      route: draft.route,
      confirmation: CueConfirmation.fromWire(profile?.cueConfirmation),
      defaultFoods: [
        for (final id in suggestedFoodIds)
          if (everyday[id] case final food?)
            PackedFood(
              id: food.id,
              carbsPerPortionG: food.carbsG,
              quantity: 0,
              sodiumPerPortionMg: food.sodiumMg.toDouble(),
              fluidPerPortionMl: food.fluidMl.toDouble(),
              isDrink: food.isDrink,
            ),
      ],
    );
  }

  Future<String> savePlan(PlanDraft draft, RideBrief brief) async {
    final now = _now();
    final id = draft.id ?? newId();
    await db.transaction(() async {
      await db
          .into(db.ridePlans)
          .insertOnConflictUpdate(
            RidePlansCompanion.insert(
              id: id,
              name: cleanText(draft.name, max: Limits.planNameMax),
              distanceKm: roundTo(
                draft.distanceKm.clamp(0.01, Limits.planDistanceKmMax),
                Limits.distanceDecimals,
              ),
              climbM: draft.climbM,
              plannedDurationMin: draft.duration.inMinutes,
              startTime: draft.startTime.toUtc(),
              intensity: draft.intensity.wire,
              bottles: draft.bottles,
              bottleMl: draft.bottleMl,
              heatIndexC: Value(brief.heatKnown ? brief.peakHeatIndexC : null),
              heatBand: Value(brief.heatKnown ? brief.peakBand.wire : null),
              carbTargetGPerH: brief.carb.gramsPerHour,
              fluidTargetMlPerH: brief.fluid.mlPerHour,
              weatherLat: Value(draft.weatherLat),
              weatherLon: Value(draft.weatherLon),
              heatForecast: Value(
                draft.heat.isEmpty
                    ? null
                    : jsonEncode([for (final p in draft.heat) p.toJson()]),
              ),
              routeProfile: Value(
                draft.route == null ? null : jsonEncode(draft.route!.toJson()),
              ),
              updatedAt: now,
              deletedAt: const Value(null),
              dirty: const Value(true),
            ),
          );
      // Replace the packing list: soft-delete what was there, add what is.
      await (db.update(
        db.planItems,
      )..where((i) => i.planId.equals(id) & i.deletedAt.isNull())).write(
        PlanItemsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          dirty: const Value(true),
        ),
      );
      for (final item in draft.packed) {
        if (item.quantity <= 0) continue;
        await db
            .into(db.planItems)
            .insert(
              PlanItemsCompanion.insert(
                id: newId(),
                planId: id,
                foodId: item.food.id,
                quantity: item.quantity,
                updatedAt: now,
              ),
            );
      }
    });
    return id;
  }

  Stream<List<RidePlanRow>> watchPlans() =>
      (db.select(db.ridePlans)
            ..where((p) => p.deletedAt.isNull())
            ..orderBy([(p) => OrderingTerm.desc(p.updatedAt)])
            ..limit(20))
          .watch();

  /// Loads a saved plan back into the form the planner edits.
  Future<PlanDraft?> planDraft(String id) async {
    final plan = await (db.select(
      db.ridePlans,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
    if (plan == null) return null;
    final items = await (db.select(
      db.planItems,
    )..where((i) => i.planId.equals(id) & i.deletedAt.isNull())).get();
    final foodById = {for (final f in await foods()) f.id: f};
    return PlanDraft(
      id: plan.id,
      name: plan.name,
      distanceKm: plan.distanceKm,
      climbM: plan.climbM,
      duration: Duration(minutes: plan.plannedDurationMin),
      startTime: plan.startTime,
      intensity: Intensity.fromWire(plan.intensity),
      bottles: plan.bottles,
      bottleMl: plan.bottleMl,
      packed: [
        for (final item in items)
          if (foodById[item.foodId] != null)
            PackedItem(foodById[item.foodId]!, item.quantity),
      ],
      heat: _decodeHeat(plan.heatForecast),
      route: _decodeRoute(plan.routeProfile),
      weatherLat: plan.weatherLat,
      weatherLon: plan.weatherLon,
    );
  }

  Future<void> deletePlan(String id) =>
      (db.update(db.ridePlans)..where((p) => p.id.equals(id))).write(
        RidePlansCompanion(
          deletedAt: Value(_now()),
          updatedAt: Value(_now()),
          dirty: const Value(true),
        ),
      );

  static List<HeatPoint> _decodeHeat(String? json) {
    if (json == null) return const [];
    try {
      return [
        for (final e in jsonDecode(json) as List)
          HeatPoint.fromJson((e as Map).cast<String, Object?>()),
      ];
    } on Object {
      return const [];
    }
  }

  static RouteProfile? _decodeRoute(String? json) {
    if (json == null) return null;
    try {
      return RouteProfile.fromJson(jsonDecode(json));
    } on Object {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Rides
  // ---------------------------------------------------------------------------

  Future<String> startRide({
    required RideSetup setup,
    required String name,
    required DateTime startedAt,
    String? planId,
  }) async {
    final id = newId();
    await db
        .into(db.rides)
        .insert(
          RidesCompanion.insert(
            id: id,
            planId: Value(planId),
            startedAt: startedAt.toUtc(),
            name: Value(cleanText(name, max: Limits.textMax)),
            setupJson: Value(jsonEncode(setup.toJson())),
            carbGPerH: Value(setup.carb.gramsPerHour),
            updatedAt: _now(),
          ),
        );
    return id;
  }

  /// The ride that was in progress when the app last ran, if any.
  Future<RideRow?> activeRide() =>
      (db.select(db.rides)
            ..where((r) => r.status.equals('active') & r.deletedAt.isNull())
            ..orderBy([(r) => OrderingTerm.desc(r.startedAt)])
            ..limit(1))
          .getSingleOrNull();

  Stream<RideRow?> watchActiveRide() =>
      (db.select(db.rides)
            ..where((r) => r.status.equals('active') & r.deletedAt.isNull())
            ..orderBy([(r) => OrderingTerm.desc(r.startedAt)])
            ..limit(1))
          .watchSingleOrNull();

  static RideSetup? setupOf(RideRow ride) {
    final json = ride.setupJson;
    if (json == null) return null;
    try {
      return RideSetup.fromJson(
        (jsonDecode(json) as Map).cast<String, Object?>(),
      );
    } on Object {
      return null;
    }
  }

  /// A stable row id for one of a ride's cues. The engine numbers its cues
  /// the same way every time, so a ride restored from a snapshot writes to
  /// the same rows instead of duplicating them.
  String cueRowId(String rideId, String engineCueId) =>
      _uuid.v5(rideId, 'cue:$engineCueId');

  String _intakeRowId(String rideId, IntakeRecord r) => _uuid.v5(
    rideId,
    'intake:${r.wall.inMicroseconds}:${r.source.wire}:${r.carbsG}:'
    '${r.fluidMl}:${r.cueId ?? ''}',
  );

  /// Writes what one engine step produced, and the snapshot that goes with
  /// it, in one transaction: either the phone remembers all of it or none.
  ///
  /// [startedAt] is the real time at which the ride's clock read zero: the
  /// ride's start, moved on by any long gap the ride set aside when it was
  /// resumed (`RideSession.resumeBridgesAtMost`).
  Future<void> recordRideStep({
    required String rideId,
    required DateTime startedAt,
    required List<EngineEvent> events,
    required String Function(Cue cue) wording,
    required Map<String, Object?> snapshot,
    required RideView view,
    int? climbM,
  }) => db.transaction(() async {
    // A ride that has been finished or discarded is history: a late write
    // from a session that should not be running must not reopen it.
    final status =
        await (db.selectOnly(db.rides)
              ..addColumns([db.rides.status])
              ..where(db.rides.id.equals(rideId)))
            .map((row) => row.read(db.rides.status))
            .getSingleOrNull();
    if (status != 'active') return;
    final now = _now();
    for (final event in events) {
      switch (event) {
        case CueIssued(:final cue):
          await db
              .into(db.cues)
              .insertOnConflictUpdate(
                CuesCompanion.insert(
                  id: cueRowId(rideId, cue.id),
                  rideId: rideId,
                  rideClockS: cue.rideClock.inSeconds,
                  issuedAt: startedAt.add(cue.wall).toUtc(),
                  kind: cue.kind.wire,
                  priority: cue.priority.name,
                  cueText: wording(cue),
                  carbsG: Value(cue.carbsG),
                  fluidMl: Value(cue.fluidMl.round()),
                  engineId: Value(cue.id),
                  updatedAt: now,
                ),
              );
        case CueClosed(:final cue, :final status, :final assumed):
          await (db.update(
            db.cues,
          )..where((c) => c.id.equals(cueRowId(rideId, cue.id)))).write(
            CuesCompanion(
              status: Value(status.name),
              assumed: Value(assumed),
              updatedAt: Value(now),
              dirty: const Value(true),
            ),
          );
        case IntakeLogged(:final record):
          await db
              .into(db.intakeLogs)
              .insertOnConflictUpdate(
                IntakeLogsCompanion.insert(
                  id: _intakeRowId(rideId, record),
                  rideId: rideId,
                  at: startedAt.add(record.wall).toUtc(),
                  rideClockS: record.rideClock.inSeconds,
                  foodId: Value(record.foodId),
                  carbsG: Value(record.carbsG),
                  fluidMl: Value(record.fluidMl.round()),
                  sodiumMg: Value(record.sodiumMg.round()),
                  source: record.source.wire,
                  updatedAt: now,
                ),
              );
        case BottlesRefilled() || CatchUpOpened() || CatchUpClosed():
          break;
      }
    }
    await (db.update(db.rides)..where((r) => r.id.equals(rideId))).write(
      RidesCompanion(
        engineJson: Value(jsonEncode(snapshot)),
        movingSeconds: Value(view.rideClock.inSeconds),
        distanceKm: Value(double.parse(view.distanceKm.toStringAsFixed(2))),
        carbsG: Value(view.carbsLoggedG),
        fluidMl: Value(view.fluidLoggedMl),
        climbM: climbM == null ? const Value.absent() : Value(climbM),
        updatedAt: Value(now),
      ),
    );
  });

  /// One GPS fix. Local only unless the rider turns on route backup.
  Future<void> addSample({
    required String rideId,
    required int tS,
    required double lat,
    required double lon,
    double? altitudeM,
    double? speedMps,
  }) => db
      .into(db.rideSamples)
      .insert(
        RideSamplesCompanion.insert(
          rideId: rideId,
          tS: tS,
          lat: lat,
          lon: lon,
          altitudeM: Value(altitudeM),
          speedMps: Value(speedMps),
        ),
        mode: InsertMode.insertOrIgnore,
      );

  /// Closes a ride and stores its review.
  Future<void> finishRide({
    required String rideId,
    required RideSummary summary,
    required RideReview review,
    required DateTime endedAt,
    required int climbM,
    bool discard = false,
  }) => (db.update(db.rides)..where((r) => r.id.equals(rideId))).write(
    RidesCompanion(
      status: Value(discard ? 'discarded' : 'finished'),
      deletedAt: Value(discard ? _now() : null),
      endedAt: Value(endedAt.toUtc()),
      movingSeconds: Value(summary.rideClock.inSeconds),
      distanceKm: Value(double.parse(summary.distanceKm.toStringAsFixed(2))),
      climbM: Value(climbM),
      energyKcalLow: Value(summary.energy.lowKcal),
      energyKcalHigh: Value(summary.energy.highKcal),
      carbTargetG: Value(summary.carbTargetG.round()),
      fluidTargetMl: Value(summary.fluidTargetMl.round()),
      fuelingScore: Value(review.score),
      heatBand: Value(summary.peakBand.wire),
      lesson: Value(review.lesson.wire),
      // Kept as the server keeps them (0.1 g, 0.1 mL), so a synced ride
      // reads the same on every phone.
      carbsG: Value(roundTo(summary.carbsG, 1)),
      fluidMl: Value(roundTo(summary.fluidMl, 1)),
      carbGPerH: Value(summary.carbGramsPerHour),
      fullyFueled: Value(review.fullyFueled),
      // The snapshot has done its job. Dropping it keeps the row small.
      engineJson: const Value(null),
      updatedAt: Value(_now()),
      dirty: const Value(true),
    ),
  );

  /// Throws away a ride that cannot be read back (no saved setup).
  Future<void> discardRide(String rideId) =>
      (db.update(db.rides)..where((r) => r.id.equals(rideId))).write(
        RidesCompanion(
          status: const Value('discarded'),
          deletedAt: Value(_now()),
          engineJson: const Value(null),
          updatedAt: Value(_now()),
          dirty: const Value(true),
        ),
      );

  /// The two questions asked after every ride.
  Future<void> answerReview(
    String rideId, {
    bool? ranOutOfEnergy,
    bool? stomachTrouble,
  }) => (db.update(db.rides)..where((r) => r.id.equals(rideId))).write(
    RidesCompanion(
      ranOutOfEnergy: ranOutOfEnergy == null
          ? const Value.absent()
          : Value(ranOutOfEnergy),
      stomachTrouble: stomachTrouble == null
          ? const Value.absent()
          : Value(stomachTrouble),
      updatedAt: Value(_now()),
      dirty: const Value(true),
    ),
  );

  Stream<List<RideRow>> watchRides() =>
      (db.select(db.rides)
            ..where((r) => r.status.equals('finished') & r.deletedAt.isNull())
            ..orderBy([(r) => OrderingTerm.desc(r.startedAt)]))
          .watch();

  Future<RideDetail?> rideDetail(String id) async {
    final ride = await (db.select(
      db.rides,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    if (ride == null) return null;
    final cues =
        await (db.select(db.cues)
              ..where((c) => c.rideId.equals(id) & c.deletedAt.isNull())
              ..orderBy([(c) => OrderingTerm.asc(c.rideClockS)]))
            .get();
    final intake =
        await (db.select(db.intakeLogs)
              ..where((i) => i.rideId.equals(id) & i.deletedAt.isNull())
              ..orderBy([(i) => OrderingTerm.asc(i.rideClockS)]))
            .get();
    return RideDetail(ride, cues, intake);
  }

  /// Finished rides in the engine's form, newest first, for the streak, the
  /// under-fueling flag and the 90 g/h unlock.
  static List<PastRide> pastRides(List<RideRow> newestFirst) => [
    for (final r in newestFirst)
      PastRide(
        carbGramsPerHour: r.carbGPerH,
        carbShare: r.carbTargetG <= 0 ? 1 : r.carbsG / r.carbTargetG,
        fullyFueled: r.fullyFueled,
        stomachTrouble: r.stomachTrouble,
      ),
  ];

  // ---------------------------------------------------------------------------
  // The rider's rights: export and delete
  // ---------------------------------------------------------------------------

  /// Everything FuelCue holds about the rider, as one JSON document.
  /// Internal bookkeeping (sync flags, engine snapshots) is left out; the
  /// GPS track is included, because it is theirs.
  Future<Map<String, Object?>> exportAll() async {
    const hidden = {'dirty', 'synced_at', 'engine_json', 'setup_json'};
    Future<List<Map<String, Object?>>> dump(
      String table, {
      String? where,
    }) async {
      final rows = await db
          .customSelect(
            'SELECT * FROM $table${where == null ? '' : ' WHERE $where'}',
          )
          .get();
      return [
        for (final row in rows)
          {
            for (final e in row.data.entries)
              if (!hidden.contains(e.key)) e.key: e.value,
          },
      ];
    }

    return {
      'format': 'fuelcue-export',
      'version': 1,
      'exported_at': _now().toIso8601String(),
      'profile': await dump('profiles'),
      'sweat_tests': await dump('sweat_tests'),
      'weight_logs': await dump('weight_logs'),
      'foods': await dump('foods', where: 'built_in = 0'),
      'ride_plans': await dump('ride_plans'),
      'plan_items': await dump('plan_items'),
      'rides': await dump('rides'),
      'cues': await dump('cues'),
      'intake_logs': await dump('intake_logs'),
      'ride_samples': await dump('ride_samples'),
    };
  }

  /// Removes everything the rider entered from this phone, and every setting.
  /// The built-in food library stays.
  Future<void> wipe() => db.wipe();
}
