import 'package:ride_doctor/core/app/environment.dart';
import 'package:ride_doctor/core/database/database_providers.dart';
import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/onboarding/data/onboarding_providers.dart';
import 'package:ride_doctor/features/plan/data/drift_plan_repository.dart';
import 'package:ride_doctor/features/plan/domain/plan_builder.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/features/plan/domain/plan_repository.dart';
import 'package:ride_doctor/features/profile/data/profile_providers.dart';
import 'package:ride_doctor/features/race_prep/data/race_providers.dart';
import 'package:ride_doctor/features/weather/data/weather_providers.dart';
import 'package:ride_doctor/features/weather/domain/weather_status.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'plan_providers.g.dart';

@Riverpod(keepAlive: true)
Future<PlanRepository> planRepository(Ref ref) async => DriftPlanRepository(
  await ref.watch(appDatabaseProvider.future),
  clock: ref.watch(clockProvider),
  newId: ref.watch(idGeneratorProvider),
);

@Riverpod(keepAlive: true)
Stream<List<CompletedRide>> completedRides(Ref ref) async* {
  yield* (await ref.watch(planRepositoryProvider.future)).watchRides();
}

@Riverpod(keepAlive: true)
Stream<List<DailyCheckIn>> checkIns(Ref ref) async* {
  yield* (await ref.watch(planRepositoryProvider.future)).watchCheckIns();
}

@Riverpod(keepAlive: true)
Stream<PlanSettings?> storedPlanSettings(Ref ref) async* {
  yield* (await ref.watch(planRepositoryProvider.future)).watchSettings();
}

@Riverpod(keepAlive: true)
Stream<CalendarDay?> riderSince(Ref ref) async* {
  yield* (await ref.watch(planRepositoryProvider.future)).watchRiderSince();
}

@Riverpod(keepAlive: true)
Stream<List<DayChoice>> dayChoices(Ref ref) async* {
  yield* (await ref.watch(planRepositoryProvider.future)).watchChoices();
}

@Riverpod(keepAlive: true)
Stream<List<Clearance>> clearances(Ref ref) async* {
  yield* (await ref.watch(planRepositoryProvider.future)).watchClearances();
}

/// Bumped when the app comes back to the foreground, so a plan left open
/// overnight moves on to the new day.
@Riverpod(keepAlive: true)
class PlanTick extends _$PlanTick {
  @override
  int build() => 0;

  void tick() => state++;
}

/// The settings to plan with: the rider's own, or the defaults counted from
/// the day they set up the app.
@riverpod
PlanSettings? effectivePlanSettings(Ref ref) {
  final stored = ref.watch(storedPlanSettingsProvider);
  final profile = ref.watch(riderProfileProvider).value;
  final since = ref.watch(riderSinceProvider).value;
  if (!stored.hasValue || profile == null) return null;
  final now = ref.watch(clockProvider)();
  return stored.value ??
      PlanSettings.defaults(
        ridesPerWeek: profile.ridesPerWeek,
        today: since ?? CalendarDay.of(now),
      );
}

/// The plan for today and the next 6 days, rebuilt whenever anything it
/// depends on changes (ADR-0029). Null until the profile and records load.
@riverpod
DailyPlan? plan(Ref ref) {
  ref.watch(planTickProvider);
  final profile = ref.watch(riderProfileProvider).value;
  final settings = ref.watch(effectivePlanSettingsProvider);
  final rides = ref.watch(completedRidesProvider).value;
  final checkIns = ref.watch(checkInsProvider).value;
  final choices = ref.watch(dayChoicesProvider).value;
  final clearances = ref.watch(clearancesProvider).value;
  final races = ref.watch(racesProvider).value;
  if (profile == null ||
      settings == null ||
      rides == null ||
      checkIns == null ||
      choices == null ||
      clearances == null ||
      races == null) {
    return null;
  }
  final weather = ref.watch(weatherStatusProvider).value;
  final ready = weather is WeatherReady ? weather : null;
  return buildPlan(
    PlanInputs(
      now: ref.watch(clockProvider)(),
      profile: profile,
      settings: settings,
      pedals: ref.watch(bikeProvider).value?.pedals,
      sensors: ref.watch(sensorsProvider).value ?? const {},
      readinessYes: ref.watch(latestReadinessProvider).value?.anyYes ?? false,
      races: races,
      debriefs: ref.watch(raceDebriefsProvider).value ?? const {},
      rides: rides,
      checkIns: checkIns,
      choices: choices,
      clearances: clearances,
      forecast: ready?.forecast,
      forecastFreshness: ready?.freshness,
    ),
  );
}
