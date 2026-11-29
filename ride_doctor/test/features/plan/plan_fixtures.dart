import 'package:ride_doctor/core/time/calendar_day.dart';
import 'package:ride_doctor/features/plan/domain/plan_inputs.dart';
import 'package:ride_doctor/features/profile/domain/rider_profile.dart';
import 'package:ride_doctor/features/weather/domain/forecast.dart';

/// The reference rider (docs/PLAN.md; CLAUDE.md "Owner context"): 4 rides a
/// week of about 90 minutes, 8 hours available, racing to get faster, no
/// sensors, flat pedals.
const france = RiderProfile(
  displayName: 'France',
  birthYear: 2004,
  heightCm: 165,
  weightKg: 58.5,
  yearsRiding: 1.5,
  ridesPerWeek: 4,
  typicalRideMinutes: 90,
  hoursPerWeek: 8,
  goal: RidingGoal.raceFaster,
);

/// Monday 30 November 2026.
final monday = CalendarDay(2026, 11, 30);

/// Plan settings as the defaults give them: Tue, Thu, Sat, Sun.
PlanSettings settingsFor({
  CalendarDay? startedOn,
  TimeSlot? usualSlot,
  bool hasTrainer = false,
  bool cooled = false,
  Set<int>? ridingDays,
}) => PlanSettings(
  ridingDays: ridingDays ?? defaultRidingDays(4),
  startedOn: startedOn ?? monday,
  usualSlot: usualSlot,
  hasTrainer: hasTrainer,
  trainerRoomCooled: cooled,
);

PlanInputs inputsFor({
  DateTime? now,
  RiderProfile profile = france,
  PlanSettings? settings,
  List<CompletedRide> rides = const [],
  List<DailyCheckIn> checkIns = const [],
  List<DayChoice> choices = const [],
  List<Clearance> clearances = const [],
  bool readinessYes = false,
  Forecast? forecast,
  ForecastFreshness? freshness,
}) => PlanInputs(
  now: now ?? monday.at(5),
  profile: profile,
  settings: settings ?? settingsFor(),
  rides: rides,
  checkIns: checkIns,
  choices: choices,
  clearances: clearances,
  readinessYes: readinessYes,
  forecast: forecast,
  forecastFreshness: forecast == null
      ? null
      : (freshness ?? ForecastFreshness.fresh),
);

var _rideId = 0;

CompletedRide rideOn(
  CalendarDay day, {
  int minutes = 90,
  int effort = 3,
  RideKind kind = RideKind.easy,
}) => CompletedRide(
  id: 'ride-${++_rideId}',
  day: day,
  minutes: minutes,
  effort: effort,
  kind: kind,
);

/// [weeks] weeks of 4 rides of [minutes] each on Tue, Thu, Sat, Sun,
/// ending the week before [monday].
List<CompletedRide> loggedWeeks(int weeks, {int minutes = 90}) => [
  for (var w = weeks; w >= 1; w--)
    for (final d in [1, 3, 5, 6])
      rideOn(monday.addDays(-7 * w + d), minutes: minutes),
];

/// A hot Cavite day in Open-Meteo's shape: (hour, temperature, humidity,
/// rain chance, WMO code). Heat index: early morning caution, from mid
/// morning extreme caution, midday to mid afternoon danger.
DayWeather caviteDay(
  CalendarDay day, {
  double extraHeat = 0,
  Set<int> stormHours = const {},
  Map<int, double> rain = const {},
}) {
  const rows = [
    (0, 25.0, 90.0),
    (1, 25.0, 90.0),
    (2, 25.0, 90.0),
    (3, 25.0, 90.0),
    (4, 25.0, 90.0),
    (5, 25.0, 90.0),
    (6, 26.0, 88.0),
    (7, 27.0, 84.0),
    (8, 29.0, 76.0),
    (9, 31.0, 70.0),
    (10, 32.0, 68.0),
    (11, 33.0, 66.0),
    (12, 34.0, 64.0),
    (13, 34.5, 63.0),
    (14, 34.0, 64.0),
    (15, 33.0, 66.0),
    (16, 32.0, 70.0),
    (17, 30.0, 76.0),
    (18, 28.0, 82.0),
    (19, 27.0, 86.0),
    (20, 26.0, 88.0),
    (21, 26.0, 88.0),
    (22, 25.0, 90.0),
    (23, 25.0, 90.0),
  ];
  return DayWeather(
    day: day,
    sunrise: day.at(6, 5),
    sunset: day.at(17, 30),
    hours: [
      for (final (hour, temp, rh) in rows)
        HourWeather(
          time: day.at(hour),
          temperatureC: temp + extraHeat,
          humidityPercent: rh,
          rainChancePercent: rain[hour] ?? 10,
          weatherCode: stormHours.contains(hour) ? 95 : 1,
          uvIndex: hour >= 9 && hour <= 15 ? 10 : 1,
          gustKmh: 20,
        ),
    ],
  );
}

Forecast forecastFor(List<DayWeather> days, {DateTime? fetchedAt}) => Forecast(
  latitude: 14.4,
  longitude: 120.9,
  fetchedAt: fetchedAt ?? monday.at(4),
  days: days,
);

/// A week of [caviteDay]s from [monday].
Forecast caviteWeek({double extraHeat = 0}) => forecastFor([
  for (var d = 0; d < 7; d++)
    caviteDay(monday.addDays(d), extraHeat: extraHeat),
]);
