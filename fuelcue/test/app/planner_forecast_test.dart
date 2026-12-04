import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/features/planner/brief_screen.dart';
import 'package:fuelcue/features/ride/ride_screen.dart';
import 'package:fuelcue/ride/ride_io.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// Lets the database's streams and the fake server answer, then redraw.
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pumpAndSettle();
}

/// A warm forecast for every hour from two days ago to three days ahead,
/// in Open-Meteo's shape.
String _forecast() {
  final now = DateTime.now().toUtc();
  final first = DateTime.utc(now.year, now.month, now.day - 2);
  final hours = [
    for (var h = 0; h < 24 * 6; h++)
      first.add(Duration(hours: h)).millisecondsSinceEpoch ~/ 1000,
  ];
  return jsonEncode({
    'hourly': {
      'time': hours,
      'temperature_2m': [for (final _ in hours) 30],
      'relative_humidity_2m': [for (final _ in hours) 60],
    },
  });
}

const _loaded = 'Forecast loaded';
const _stale =
    'You changed the start time or the length of the ride, so the forecast '
    'no longer fits. Check the forecast again.';

Future<Harness> _plannerWithForecast(WidgetTester tester) async {
  final h = await pumpFuelCue(tester);
  h.weatherBody = _forecast();
  await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
  await tester.type(fieldLabelled('Distance (km)'), '60');
  await tester.tapOn(find.text('Check the forecast'));
  await settle(tester);
  expect(find.textContaining(_loaded), findsOneWidget);
  return h;
}

const _privacy =
    'Sends your location rounded to about 11 km, once, to ask for the '
    'forecast. Nothing else is sent.';

/// Sets the planner's start time to [time] by typing it into the picker.
Future<void> _setStart(WidgetTester tester, TimeOfDay time) async {
  await tester.tapOn(find.text('Start time'));
  await tester.tap(find.byIcon(Icons.keyboard_outlined));
  await tester.pumpAndSettle();
  final fields = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  await tester.enterText(
    fields.at(0),
    '${time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod}',
  );
  await tester.enterText(fields.at(1), time.minute.toString().padLeft(2, '0'));
  await tester.tap(find.text(time.period == DayPeriod.am ? 'AM' : 'PM'));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

BriefScreen _brief(WidgetTester tester) =>
    tester.widget<BriefScreen>(find.byType(BriefScreen));

void main() {
  testWidgets('a forecast is used for the start and length it was fetched '
      'for', (tester) async {
    await _plannerWithForecast(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
    expect(find.byType(BriefScreen), findsOneWidget);
    expect(_brief(tester).draft.heat, isNotEmpty);
    expect(_brief(tester).draft.weatherLat, isNotNull);
  });

  testWidgets('a longer ride drops the forecast and asks for it again', (
    tester,
  ) async {
    await _plannerWithForecast(tester);
    await tester.type(fieldLabelled('Hours'), '6');
    expect(find.textContaining(_loaded), findsNothing);
    expect(find.text(_stale), findsOneWidget);

    await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
    expect(find.byType(BriefScreen), findsOneWidget);
    expect(_brief(tester).draft.heat, isEmpty);
    expect(_brief(tester).draft.weatherLat, isNull);
  });

  testWidgets('fetched again after the change, it is used', (tester) async {
    final h = await _plannerWithForecast(tester);
    await tester.type(fieldLabelled('Hours'), '6');
    await tester.tapOn(find.text('Check the forecast'));
    await settle(tester);
    expect(h.weatherRequests, hasLength(2));
    expect(find.text(_stale), findsNothing);
    await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
    expect(_brief(tester).draft.heat, isNotEmpty);
    // Points reach an hour past the end of the six-hour ride.
    expect(
      _brief(tester).draft.heat.last.offset,
      greaterThanOrEqualTo(const Duration(hours: 6)),
    );
  });

  group('the forecast asks for location as the pre-ride check does', () {
    const noLocation =
        'FuelCue could not get your location. Enter the heat index '
        'yourself, or leave it blank.';

    testWidgets('allowed at its prompt, the forecast loads', (tester) async {
      final h = await pumpFuelCue(tester);
      h.weatherBody = _forecast();
      h.readiness
        ..locationNow = LocationAccess.notAsked
        ..locationAfterAsking = LocationAccess.ready;
      await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
      await tester.tapOn(find.text('Check the forecast'));
      await settle(tester);
      expect(h.readiness.locationAsks, 1);
      expect(find.textContaining(_loaded), findsOneWidget);
    });

    testWidgets('refused for good there, it is remembered, and the pre-ride '
        'check offers Settings straight away', (tester) async {
      final h = await pumpFuelCue(tester);
      h.weatherBody = _forecast();
      // As on Android: a look says "not asked" even after "refused for
      // good"; only the prompt's answer says so.
      h.readiness
        ..locationNow = LocationAccess.notAsked
        ..locationAfterAsking = LocationAccess.blocked;
      await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
      await tester.type(fieldLabelled('Distance (km)'), '60');
      await tester.tapOn(find.text('Check the forecast'));
      await settle(tester);
      expect(h.readiness.locationAsks, 1);
      expect(find.text(noLocation), findsOneWidget);
      expect(h.weatherRequests, isEmpty);
      expect(
        await tester.runAsync(
          () => h.repo.setting(Repository.settingLocationRefused),
        ),
        'on',
      );

      // Asked again, the phone would answer at once with no prompt: no
      // second ask.
      await tester.tapOn(find.text('Check the forecast'));
      await settle(tester);
      expect(h.readiness.locationAsks, 1);

      await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
      await settle(tester);
      expect(find.text('Open Settings'), findsOneWidget);
      expect(find.text('Allow location'), findsNothing);
      expect(h.readiness.locationAsks, 1);
    });
  });

  testWidgets('a new start time drops the forecast and asks for it again', (
    tester,
  ) async {
    await _plannerWithForecast(tester);
    await tester.tapOn(find.text('Start time'));
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    // The start is always on a quarter hour, so seven past is a change.
    await tester.enterText(find.byType(TextField).last, '07');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.textContaining(_loaded), findsNothing);
    expect(find.text(_stale), findsOneWidget);

    await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
    expect(find.byType(BriefScreen), findsOneWidget);
    expect(_brief(tester).draft.heat, isEmpty);
  });

  testWidgets('the privacy line stays beside the button after a note, so '
      'a second location prompt is explained too', (tester) async {
    final h = await pumpFuelCue(tester);
    h.weatherBody = _forecast();
    // Refused once: the phone will show the prompt again.
    h.readiness.locationNow = LocationAccess.notAsked;
    await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
    expect(find.text(_privacy), findsOneWidget);
    await tester.tapOn(find.text('Check the forecast'));
    await settle(tester);
    expect(h.readiness.locationAsks, 1);
    expect(find.textContaining('could not get your location'), findsOneWidget);
    expect(find.text(_privacy), findsOneWidget);

    h.readiness.locationAfterAsking = LocationAccess.ready;
    await tester.tapOn(find.text('Check the forecast'));
    await settle(tester);
    expect(h.readiness.locationAsks, 2);
    expect(find.textContaining(_loaded), findsOneWidget);
    expect(find.text(_privacy), findsOneWidget);
  });

  testWidgets('when Start drops the forecast, doing what the note says '
      'brings one back that the ride keeps', (tester) async {
    final h = await pumpFuelCue(tester);
    h.weatherBody = _forecast();
    await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
    await tester.type(fieldLabelled('Distance (km)'), '60');
    // Two hours ago: the planner reads that as tomorrow, and fetches
    // tomorrow's forecast, which says nothing about a ride started now.
    await _setStart(
      tester,
      TimeOfDay.fromDateTime(DateTime.now().subtract(const Duration(hours: 2))),
    );
    await tester.tapOn(find.text('Check the forecast'));
    await settle(tester);
    expect(find.textContaining(_loaded), findsOneWidget);
    await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await settle(tester);
    expect(find.byType(RideScreen), findsNothing);
    expect(
      find.textContaining(
        'go back, set the start time to now, and tap Check the forecast',
      ),
      findsOneWidget,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    await _setStart(tester, TimeOfDay.now());
    await tester.tapOn(find.text('Check the forecast'));
    await settle(tester);
    expect(find.textContaining(_loaded), findsOneWidget);
    await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await settle(tester);
    expect(find.byType(RideScreen), findsOneWidget);
    expect(h.container.read(rideSessionProvider)!.setup.heat, isNotEmpty);
  });
}
