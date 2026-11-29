import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/core/database/app_database.dart';
import 'package:ride_doctor/features/onboarding/data/drift_onboarding_repositories.dart';
import 'package:ride_doctor/features/onboarding/domain/consent.dart';
import 'package:ride_doctor/features/plan/presentation/week_screen.dart';
import 'package:ride_doctor/features/reminders/data/reminder_scheduler.dart';
import 'package:ride_doctor/features/weather/data/drift_weather_store.dart';
import 'package:ride_doctor/features/weather/domain/place.dart';

import '../../helpers/fake_reminders.dart';
import '../../helpers/pump_app.dart';

/// Taps [option] in the choice field asked as [question].
Future<void> choose(WidgetTester tester, String question, String option) async {
  final field = find
      .ancestor(of: find.text(question), matching: find.byType(Column))
      .first;
  final chip = find.descendant(of: field, matching: find.text(option));
  await tester.ensureVisible(chip.first);
  await tester.pumpAndSettle();
  await tester.tap(chip.first);
  await tester.pumpAndSettle();
}

/// Types into the text field labelled [label] (plain or form field).
Future<void> enterText(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextField, label);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

const imus = Place(
  name: 'Imus',
  latitude: 14.4,
  longitude: 120.9,
  region: 'Calabarzon',
  countryCode: 'PH',
);

/// A forecast answer for one day in Open-Meteo's shape. [extraHeat] warms
/// a typical Cavite day; 4.5 makes even dawn Danger.
Map<String, Object?> forecastDay(String date, {double extraHeat = 0}) {
  const temps = [
    25,
    25,
    25,
    25,
    25,
    25,
    26,
    27,
    29,
    31,
    32,
    33,
    34,
    34.5,
    34,
    33,
    32,
    30,
    28,
    27,
    26,
    26,
    25,
    25,
  ];
  const rh = [
    90,
    90,
    90,
    90,
    90,
    90,
    88,
    84,
    76,
    70,
    68,
    66,
    64,
    63,
    64,
    66,
    70,
    76,
    82,
    86,
    88,
    88,
    90,
    90,
  ];
  return {
    'latitude': 14.4,
    'longitude': 120.9,
    'timezone': 'Asia/Manila',
    'hourly': {
      'time': [
        for (var h = 0; h < 24; h++)
          '${date}T${h.toString().padLeft(2, '0')}:00',
      ],
      'temperature_2m': [for (final t in temps) t + extraHeat],
      'relative_humidity_2m': rh,
      'precipitation_probability': List.filled(24, 10),
      'weather_code': List.filled(24, 1),
      'uv_index': [
        for (var h = 0; h < 24; h++)
          if (h >= 9 && h <= 15) 10 else 1,
      ],
    },
    'daily': {
      'time': [date],
      'sunrise': ['${date}T06:05'],
      'sunset': ['${date}T17:30'],
    },
  };
}

http.Client weatherClient({double extraHeat = 0, String date = '2026-11-26'}) =>
    MockClient((request) async {
      if (request.url.host == 'geocoding-api.open-meteo.com') {
        return http.Response(
          jsonEncode({
            'results': [
              {
                'name': 'Imus',
                'latitude': 14.42972,
                'longitude': 120.93667,
                'country_code': 'PH',
                'admin1': 'Calabarzon',
                'timezone': 'Asia/Manila',
              },
            ],
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode(forecastDay(date, extraHeat: extraHeat)),
        200,
      );
    });

Future<void> allowLocationAndTown(AppDatabase database) async {
  await DriftConsentRepository(
    database,
    clock: () => testNow,
    newId: () => 'consent-location',
  ).record(ConsentKind.location, granted: true);
  await DriftWeatherStore(database, clock: () => testNow).savePlace(imus);
}

void main() {
  testWidgets('Today shows the plan, and the week ahead', (tester) async {
    await pumpApp(tester);

    // Monday: rest with strength, in the first (settle-in) week.
    expect(find.text('Rest day'), findsWidgets);
    expect(find.text('Strength, about 20 minutes'), findsOneWidget);

    await tapButton(tester, 'See the week');
    expect(find.byType(WeekScreen), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('Skills ride · 75 min'), findsOneWidget);
  });

  testWidgets('a check-in asks every question, then is stored', (tester) async {
    final database = await pumpApp(tester);
    await tapButton(tester, 'Check in');

    await tapButton(tester, 'Save');
    expect(
      find.text('Answer each question, so nothing is guessed.'),
      findsWidgets,
    );

    await choose(tester, 'Did you ride today?', 'No');
    await choose(tester, 'How did you sleep last night?', 'Badly');
    await choose(tester, 'How tired or sore are your muscles?', 'A little');
    await choose(tester, 'Any pain?', 'Mild');
    await choose(tester, 'Are you unwell?', 'No');
    await choose(tester, 'Any warning signs today?', 'None');
    await tapButton(tester, 'Save');

    final row = await database.select(database.dailyCheckIns).getSingle();
    expect(row.day, '2026-11-23');
    expect(row.sleep, 'poor');
    expect(row.soreness, 'aLittle');
    expect(row.pain, 'mild');
    expect(row.warningSigns, '');
    expect(await database.select(database.completedRides).get(), isEmpty);
  });

  testWidgets('a ride is logged with its effort', (tester) async {
    final database = await pumpApp(tester);
    await tapButton(tester, 'Check in');
    await choose(tester, 'Did you ride today?', 'Yes');
    await enterText(tester, 'Riding time', '75');
    await choose(tester, 'How hard was the whole ride?', '4 somewhat hard');
    await choose(tester, 'What kind of ride was it?', 'Group ride');
    await choose(tester, 'How did you sleep last night?', 'Well');
    await choose(tester, 'How tired or sore are your muscles?', 'Not at all');
    await choose(tester, 'Any pain?', 'None');
    await choose(tester, 'Are you unwell?', 'No');
    await choose(tester, 'Any warning signs today?', 'None');
    await tapButton(tester, 'Save');

    final ride = await database.select(database.completedRides).getSingle();
    expect(ride.minutes, 75);
    expect(ride.effort, 4);
    expect(ride.kind, 'group');
  });

  testWidgets('a warning sign stops the plan until a professional checks', (
    tester,
  ) async {
    final database = await pumpApp(tester);
    await tapButton(tester, 'Something feels wrong?');
    await tapText(tester, 'Chest pain or pressure');
    await tapButton(tester, 'Save');

    expect(find.text('Stop and seek medical care'), findsOneWidget);
    expect(find.textContaining('Strength'), findsNothing);
    final row = await database.select(database.dailyCheckIns).getSingle();
    expect(row.warningSigns, 'chestPain');

    await tapButton(tester, 'A medical professional has checked me');
    // The confirm dialog repeats the label on its button.
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('A medical professional has checked me'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Stop and seek medical care'), findsNothing);
    expect(await database.select(database.clearances).get(), hasLength(1));
  });

  testWidgets('choosing a town asks first, then searches and saves', (
    tester,
  ) async {
    final database = await pumpApp(tester, httpClient: weatherClient());
    await tapButton(tester, 'Choose my town');

    // The consent, in full, before anything is searched.
    expect(find.textContaining('server logs can keep them'), findsOneWidget);
    expect(find.text('Search for your town'), findsNothing);
    await tapButton(tester, 'Allow');

    await enterText(tester, 'Search for your town', 'Imus, Cavite');
    await tapButton(tester, 'Search');
    await tapText(tester, 'Imus');

    final place = await database.select(database.weatherPlaces).getSingle();
    expect(place.name, 'Imus');
    expect(place.latitude, 14.4); // rounded before it is stored
    final consents = await database.select(database.consentRecords).get();
    expect(
      consents
          .where((c) => c.kind == 'location' && c.granted)
          .single
          .policyVersion,
      ConsentKind.location.currentPolicyVersion,
    );
    await revealText(tester, 'Weather data by Open-Meteo.com');
    expect(find.text('Weather data by Open-Meteo.com'), findsOneWidget);
  });

  testWidgets('a Danger forecast turns the hard day into an early easy ride', (
    tester,
  ) async {
    await pumpApp(
      tester,
      now: DateTime(2026, 11, 26, 5), // Thursday: the tempo day
      httpClient: weatherClient(extraHeat: 4.5),
      prepare: allowLocationAndTown,
    );

    expect(find.text('Easy ride'), findsOneWidget);
    expect(find.text('45 min'), findsOneWidget);
    expect(find.text('Danger'), findsWidgets);
    expect(
      find.textContaining('Even the coolest time today is Danger.'),
      findsOneWidget,
    );
    expect(find.textContaining('Best time: 6:30'), findsOneWidget);
  });

  testWidgets('switching a reminder on asks Android, then plans a week', (
    tester,
  ) async {
    final reminders = FakeReminderScheduler();
    final database = await pumpApp(tester, reminders: reminders);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tapText(tester, 'Reminders');
    await tapText(tester, "Morning: today's session, heat and best time");

    expect(reminders.requests, 1);
    final consent = (await database.select(database.consentRecords).get())
        .where((c) => c.kind == 'notifications' && c.granted);
    expect(consent, isNotEmpty);
    // 05:30 tomorrow to Sunday, then a daily fallback.
    expect(reminders.scheduled, isNotEmpty);
    expect(reminders.scheduled.first.id, 101);
    expect(reminders.scheduled.first.title, startsWith('Today:'));
    expect(reminders.scheduled.last.repeatsDaily, isTrue);
    expect(reminders.scheduled.last.title, 'Your plan for today is ready.');
    // Nothing about health on the lock screen.
    for (final n in reminders.scheduled) {
      expect('${n.title} ${n.body}'.toLowerCase(), isNot(contains('pain')));
    }
  });

  testWidgets('a refused permission leaves the reminder off and explains', (
    tester,
  ) async {
    final reminders = FakeReminderScheduler()
      ..afterRequest = NotificationAccess.denied;
    final database = await pumpApp(tester, reminders: reminders);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tapText(tester, 'Reminders');
    await tapText(tester, 'Evening: check in');

    expect(find.textContaining('Notifications are off'), findsOneWidget);
    expect(await database.select(database.reminderSettingsRows).get(), isEmpty);
    await tapButton(tester, 'Open phone settings');
    expect(reminders.settingsOpened, 1);
  });

  testWidgets('the plan setup saves the riding week', (tester) async {
    final database = await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tapText(tester, 'Your riding week');
    await tapText(tester, 'Monday');
    await choose(tester, 'When do you usually ride?', 'Early morning, 5-8');
    await choose(
      tester,
      'Have you ridden outdoors in hot weather at least 5 times in the last '
          '2 weeks?',
      'Yes',
    );
    await tapButton(tester, 'Save');

    final row = await database.select(database.planSettingsRows).getSingle();
    expect(row.ridingDays, '1,2,4,6,7');
    expect(row.usualSlot, 'earlyMorning');
    expect(row.heatAcclimatised, isTrue);
    expect(row.heatAnsweredOn, '2026-11-23');
  });
}
