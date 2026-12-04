import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/features/review/review_screen.dart';
import 'package:fuelcue/features/ride/ride_screen.dart';
import 'package:fuelcue/ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// A finished ride on day [day] of May 2026 that ate [share] of a 120 g
/// carbohydrate target.
RidesCompanion _ride(String id, int day, double share, {bool full = false}) =>
    RidesCompanion.insert(
      id: id,
      startedAt: DateTime.utc(2026, 5, day, 22),
      endedAt: Value(DateTime.utc(2026, 5, day, 25)),
      movingSeconds: const Value(3 * 3600),
      distanceKm: const Value(60),
      carbTargetG: const Value(120),
      fluidTargetMl: const Value(1650),
      carbsG: Value(120 * share),
      fluidMl: const Value(1600),
      carbGPerH: const Value(45),
      fuelingScore: Value(full ? 100 : 40),
      fullyFueled: Value(full),
      status: const Value('finished'),
      name: Value('Ride $id'),
      updatedAt: DateTime.utc(2026, 5, day, 25),
    );

Future<void> Function(AppDatabase) _rides(List<RidesCompanion> rides) =>
    (db) async {
      for (final ride in rides) {
        await db.into(db.rides).insert(ride);
      }
    };

Future<void> _openReview(WidgetTester tester, String rideId) async {
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .push(
        MaterialPageRoute<void>(builder: (_) => ReviewScreen(rideId: rideId)),
      );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
  expect(find.byType(ReviewScreen), findsOneWidget);
}

const _underFueling =
    'On your last three rides you ate under half your carb target. Eating '
    'enough is what gets you home strong.';

void main() {
  testWidgets('the third under-fueled ride in a row says so in its own review', (
    tester,
  ) async {
    // [BLUEPRINT] "Under-fueling shows up in the review. Three rides in a
    // row below half the carbohydrate target raises a gentle flag."
    await pumpFuelCue(
      tester,
      seed: _rides([
        _ride('r1', 1, 0.3),
        _ride('r2', 2, 0.4),
        _ride('r3', 3, 0.2),
      ]),
    );
    await _openReview(tester, 'r3');
    expect(find.text(_underFueling), findsOneWidget);
  });

  testWidgets('two under-fueled rides are not yet a pattern', (tester) async {
    await pumpFuelCue(
      tester,
      seed: _rides([
        _ride('r1', 1, 0.3),
        _ride('r2', 2, 0.4),
        _ride('r3', 3, 0.2),
      ]),
    );
    // Reviewed later, the second ride is judged on the rides up to it.
    await _openReview(tester, 'r2');
    expect(find.text(_underFueling), findsNothing);
  });

  testWidgets('a fully fueled ride shows the streak it extends', (
    tester,
  ) async {
    await pumpFuelCue(
      tester,
      seed: _rides([
        _ride('r1', 1, 0.3),
        _ride('r2', 2, 1, full: true),
        _ride('r3', 3, 1, full: true),
        _ride('r4', 4, 0.6),
      ]),
    );
    await _openReview(tester, 'r3');
    expect(find.text('2 fully fueled rides in a row'), findsOneWidget);
  });

  testWidgets('a ride that was not fully fueled shows no streak', (
    tester,
  ) async {
    await pumpFuelCue(
      tester,
      seed: _rides([_ride('r1', 1, 1, full: true), _ride('r2', 2, 0.6)]),
    );
    await _openReview(tester, 'r2');
    expect(find.textContaining('in a row'), findsNothing);
  });

  group('the tank refills with a wave', () {
    testWidgets('on the review', (tester) async {
      await pumpFuelCue(tester, seed: _rides([_ride('r1', 1, 0.8)]));
      await _openReview(tester, 'r1');
      expect(find.byType(TankWave), findsOneWidget);
    });

    testWidgets('but not when the phone asks for less motion', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpFuelCue(tester, seed: _rides([_ride('r1', 1, 0.8)]));
      await _openReview(tester, 'r1');
      expect(find.byType(TankWave), findsNothing);
      expect(find.text('Carbs'), findsOneWidget);
    });

    /// A rider who must tap each cue lets them all go by for 40 minutes.
    Future<Harness> rideIgnoringCues(WidgetTester tester) async {
      final h = await pumpFuelCue(
        tester,
        seed: (db) => Repository(db).updateProfile(
          ProfilesCompanion(
            cueConfirmation: Value(CueConfirmation.tapRequired.wire),
          ),
        ),
      );
      await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
      await tester.type(fieldLabelled('Distance (km)'), '60');
      await tester.type(fieldLabelled('Hours'), '3');
      await tester.type(fieldLabelled('Minutes'), '0');
      await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
      expect(find.byType(RideScreen), findsOneWidget);
      await rideFor(tester, h, const Duration(minutes: 40));
      final session = h.container.read(rideSessionProvider)!;
      expect(session.state.value.view.moving, isTrue);
      // Never while moving: the tank is a plain bar that changes in a step.
      expect(find.byType(TankWave), findsNothing);
      expect(find.text('While you are stopped'), findsNothing);
      return h;
    }

    testWidgets('at a stop, never while moving', (tester) async {
      final h = await rideIgnoringCues(tester);
      await rideFor(tester, h, const Duration(minutes: 1), kmh: 0);
      await tester.pumpAndSettle();
      expect(find.text('While you are stopped'), findsOneWidget);
      expect(find.byType(TankWave), findsOneWidget);

      // Rolling on: the card closes and the wave with it.
      await rideFor(tester, h, const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.byType(TankWave), findsNothing);
      await tester.runAsync(h.container.read(rideSessionProvider)!.settled);
    });

    testWidgets('at a stop, but not when the phone asks for less motion', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final h = await rideIgnoringCues(tester);
      await rideFor(tester, h, const Duration(minutes: 1), kmh: 0);
      await tester.pumpAndSettle();
      expect(find.text('While you are stopped'), findsOneWidget);
      expect(find.byType(TankWave), findsNothing);
      await tester.runAsync(h.container.read(rideSessionProvider)!.settled);
    });
  });
}
