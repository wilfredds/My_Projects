import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/data/weather_client.dart';
import 'package:fuelcue/features/planner/brief_screen.dart';
import 'package:fuelcue/features/ride/ride_screen.dart';
import 'package:fuelcue/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// Lets the database's streams answer, then redraw.
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pumpAndSettle();
}

/// Saves a sweat test of [rate] L/h (one hour, nothing drunk) taken on
/// [on] at [heatIndexC].
Future<void> _sweatTest(
  AppDatabase db,
  DateTime on,
  double rate,
  double heatIndexC,
) async {
  await Repository(db, now: () => on.toUtc()).addSweatTest(
    SweatTest(
      weightBeforeKg: 70,
      weightAfterKg: 70 - rate,
      fluidDrunkMl: 0,
      duration: const Duration(hours: 1),
      heatIndexC: heatIndexC,
    ),
  );
}

PlanDraft _draft({
  required DateTime startTime,
  Duration duration = const Duration(hours: 2),
  List<HeatPoint> heat = const [],
  bool fetched = true,
}) => PlanDraft(
  name: 'Tagaytay loop',
  distanceKm: 50,
  climbM: 0,
  duration: duration,
  startTime: startTime,
  intensity: Intensity.moderate,
  bottles: 2,
  bottleMl: 750,
  heat: heat,
  weatherLat: fetched && heat.isNotEmpty ? 14.6 : null,
  weatherLon: fetched && heat.isNotEmpty ? 121.0 : null,
);

/// A forecast as the weather client returns it for a ride of [duration]
/// planned to start [toTheHour] before a clock hour: a point on every clock
/// hour from six hours before the planned start to an hour after its end,
/// warming 3 °C an hour from 27 °C at the planned start.
List<HeatPoint> _forecast(
  Duration duration, {
  Duration toTheHour = Duration.zero,
}) => [
  for (
    var offset = toTheHour - WeatherClient.lookBehind;
    offset <= duration + WeatherClient.lookAhead;
    offset += const Duration(hours: 1)
  )
    HeatPoint(offset, 27 + 3 * offset.inMinutes / 60),
];

Future<void> _openBrief(WidgetTester tester, PlanDraft draft) async {
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .push(MaterialPageRoute<void>(builder: (_) => BriefScreen(draft: draft)));
  await tester.pumpAndSettle();
  await settle(tester);
  expect(find.byType(BriefScreen), findsOneWidget);
}

Future<void> _tapStart(WidgetTester tester) async {
  await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
  await settle(tester);
}

double _heatAtStart(Harness h) =>
    h.container.read(rideSessionProvider)!.state.value.view.heatIndexC;

void main() {
  group('the measured sweat rate', () {
    testWidgets('cites the test the rate came from, not the newest one', (
      tester,
    ) async {
      // No forecast: the brief plans for 30 °C, a Caution day. Only the
      // March test is from that band; the June one is newer but cooler.
      await pumpFuelCue(
        tester,
        seed: (db) async {
          await _sweatTest(db, DateTime(2026, 3, 10, 7), 1.5, 30);
          await _sweatTest(db, DateTime(2026, 6, 2, 7), 0.6, 24);
        },
      );
      await _openBrief(tester, _draft(startTime: DateTime.now()));
      expect(
        find.text(
          'About 1.5 L of sweat an hour in this heat, from your sweat test '
          'on Tue, Mar 10 at a heat index of 30 °C.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('averaged from two tests, names both', (tester) async {
      await pumpFuelCue(
        tester,
        seed: (db) async {
          await _sweatTest(db, DateTime(2026, 3, 10, 7), 1.4, 30);
          await _sweatTest(db, DateTime(2026, 6, 2, 7), 0.6, 24);
          await _sweatTest(db, DateTime(2026, 7, 7, 7), 1.0, 31);
        },
      );
      await _openBrief(tester, _draft(startTime: DateTime.now()));
      expect(
        find.text(
          'About 1.2 L of sweat an hour in this heat, the average of your '
          'sweat tests on Tue, Jul 7 at a heat index of 31 °C and '
          'Tue, Mar 10 at a heat index of 30 °C.',
        ),
        findsOneWidget,
      );
    });
  });

  for (final language in ['en', 'tl']) {
    testWidgets('every time in the schedule fits beside its sentence, on a '
        'small phone with large text ($language)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final l10n = lookupL10n(Locale(language));
      await pumpFuelCue(tester, language: language, size: const Size(360, 640));
      await _openBrief(
        tester,
        _draft(startTime: DateTime.now(), duration: const Duration(hours: 3)),
      );
      await tester.tapOn(find.text(l10n.briefScheduleTitle));

      final times = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            RegExp(r'^\d+:\d\d(:\d\d)?$').hasMatch(w.data ?? '') &&
            find
                .ancestor(
                  of: find.byWidget(w),
                  matching: find.byType(ExpansionTile),
                )
                .evaluate()
                .isNotEmpty,
      );
      final elements = times.evaluate().toList();
      expect(
        elements.map((e) => (e.widget as Text).data),
        contains(startsWith('1:')),
        reason: 'a ride of three hours has cues past the first hour',
      );
      for (final element in elements) {
        final time = (element.widget as Text).data!;
        final paragraph = element.renderObject! as RenderParagraph;
        // A word that cannot wrap paints past a box narrower than itself,
        // with no overflow error: compare the box with the word.
        expect(
          paragraph.size.width,
          greaterThanOrEqualTo(
            paragraph.getMaxIntrinsicWidth(double.infinity) - 0.01,
          ),
          reason: '$time is wider than its column',
        );
        final right = paragraph.localToGlobal(Offset(paragraph.size.width, 0));
        final sentences = find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.data != null &&
              w.data != time &&
              (w.data!.length > 12) &&
              tester.getTopLeft(find.byWidget(w)).dy ==
                  tester.getTopLeft(find.byWidget(element.widget)).dy,
        );
        expect(sentences, findsWidgets, reason: 'the sentence beside $time');
        for (final sentence in sentences.evaluate()) {
          expect(
            right.dx,
            lessThan(tester.getTopLeft(find.byWidget(sentence.widget)).dx),
            reason: '$time runs into "${(sentence.widget as Text).data}"',
          );
        }
      }
    });
  }

  group('a ride started at another time than planned', () {
    testWidgets('started late, reads the forecast from the real start', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      const late = Duration(minutes: 45);
      // Planned for 05:45, started at 06:30. The hourly points are at
      // 06:00 (27.75 °C), 07:00 and 08:00, the last the weather client
      // keeps (it stops an hour past the 07:45 finish). The ride now ends
      // at 08:30, half an hour after that point.
      await _openBrief(
        tester,
        _draft(
          startTime: DateTime.now().subtract(late),
          heat: _forecast(
            const Duration(hours: 2),
            toTheHour: const Duration(minutes: 15),
          ),
        ),
      );
      await _tapStart(tester);
      expect(find.byType(RideScreen), findsOneWidget);
      expect(h.container.read(rideSessionProvider)!.setup.heat, isNotEmpty);
      expect(_heatAtStart(h), closeTo(27.75, 1e-9));
    });

    testWidgets('a few minutes late, keeps an hourly forecast whose last '
        'point lies before the finish', (tester) async {
      final h = await pumpFuelCue(tester);
      // Planned for 05:45 for 2 h 10 min: the last hourly point the
      // weather client keeps is 08:00 (an hour past 07:55 is 08:55).
      // Started at 06:05, the ride ends at 08:15, a quarter hour after
      // that point: the reading in force is never an hour old.
      await _openBrief(
        tester,
        _draft(
          startTime: DateTime.now().subtract(const Duration(minutes: 20)),
          duration: const Duration(hours: 2, minutes: 10),
          heat: _forecast(
            const Duration(hours: 2, minutes: 10),
            toTheHour: const Duration(minutes: 15),
          ),
        ),
      );
      await _tapStart(tester);
      expect(find.byType(RideScreen), findsOneWidget);
      expect(h.container.read(rideSessionProvider)!.setup.heat, isNotEmpty);
      expect(_heatAtStart(h), closeTo(27.75, 1e-9));
    });

    testWidgets('started early, reads the forecast from the real start', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      const early = Duration(hours: 2);
      await _openBrief(
        tester,
        _draft(
          startTime: DateTime.now().add(early),
          heat: _forecast(const Duration(hours: 2)),
        ),
      );
      await _tapStart(tester);
      expect(find.byType(RideScreen), findsOneWidget);
      expect(_heatAtStart(h), closeTo(21, 1e-9));
    });

    testWidgets('a forecast that no longer covers the ride is dropped, and '
        'the rider is told before anything starts', (tester) async {
      final h = await pumpFuelCue(tester);
      // Three hours late on a two-hour ride: the forecast ends an hour
      // after the planned finish, which is when the ride really starts.
      await _openBrief(
        tester,
        _draft(
          startTime: DateTime.now().subtract(const Duration(hours: 3)),
          heat: _forecast(const Duration(hours: 2)),
        ),
      );
      await _tapStart(tester);
      expect(find.byType(RideScreen), findsNothing);
      expect(h.container.read(rideSessionProvider), isNull);
      expect(
        find.textContaining('the forecast does not cover the ride'),
        findsOneWidget,
      );
      expect(
        find.text(lookupL10n(const Locale('en')).briefHeatAssumed),
        findsOneWidget,
      );

      await _tapStart(tester);
      expect(find.byType(RideScreen), findsOneWidget);
      expect(h.container.read(rideSessionProvider)!.setup.heat, isEmpty);
    });

    testWidgets('a heat index typed by hand is kept whenever the ride starts', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await _openBrief(
        tester,
        _draft(
          startTime: DateTime.now().subtract(const Duration(hours: 3)),
          heat: const [HeatPoint(Duration.zero, 35)],
          fetched: false,
        ),
      );
      await _tapStart(tester);
      expect(find.byType(RideScreen), findsOneWidget);
      expect(_heatAtStart(h), 35);
    });
  });
}
