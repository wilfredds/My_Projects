import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/app/theme.dart';
import 'package:fuelcue/features/home/home_screen.dart';
import 'package:fuelcue/features/planner/brief_screen.dart';
import 'package:fuelcue/features/review/review_screen.dart';
import 'package:fuelcue/features/ride/ride_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// Fills in the planner for a 60 km, 3 hour ride and opens the brief.
Future<void> planRide(WidgetTester tester, {String? heatIndex}) async {
  await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
  await tester.type(fieldLabelled('Ride name'), 'Tagaytay loop');
  await tester.type(fieldLabelled('Distance (km)'), '60');
  await tester.type(fieldLabelled('Climbing (m)'), '500');
  await tester.type(fieldLabelled('Hours'), '3');
  await tester.type(fieldLabelled('Minutes'), '0');
  if (heatIndex != null) {
    await tester.type(
      fieldLabelled('Heat index (°C), if you know it'),
      heatIndex,
    );
  }
  await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
}

void main() {
  testWidgets('plan, brief, ride, answer a cue, finish and review', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester, heatIndex: '33');

    // The brief is the engine's plan, in words.
    expect(find.byType(BriefScreen), findsOneWidget);
    expect(find.text('Tagaytay loop'), findsOneWidget);
    expect(find.textContaining('g of carbs per hour'), findsOneWidget);
    expect(find.textContaining('mL per hour'), findsWidgets);
    expect(find.textContaining('Heat index up to 33°C'), findsOneWidget);
    expect(find.text('Estimate. A sweat test makes it yours.'), findsOneWidget);

    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    expect(find.byType(RideScreen), findsOneWidget);
    expect(h.sensors.started, isTrue);
    expect(find.text('Nothing to do right now. Keep riding.'), findsOneWidget);
    final active = await tester.runAsync(h.repo.activeRide);
    expect(active!.planId, isNotNull, reason: 'the ride is linked to its plan');

    // Twenty-one minutes in, the first cue is on screen, spoken and stored.
    await rideFor(tester, h, const Duration(minutes: 21));
    final cue = h.container.read(rideSessionProvider)!.state.value.view.activeCue!;
    final spoken = h.output.presented.last.sentence;
    expect(find.text(spoken), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Done'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tapOn(find.widgetWithText(FilledButton, 'Done'));
    await tester.runAsync(h.container.read(rideSessionProvider)!.settled);
    await tester.pump();
    expect(find.text(spoken), findsNothing);

    await rideFor(tester, h, const Duration(minutes: 40));
    await tester.tapOn(find.text('End ride'));
    expect(find.text('End this ride?'), findsOneWidget);
    await tester.tap(find.text('End and review'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(find.text('Fueling score'), findsOneWidget);
    expect(find.text('One thing to take from this ride'), findsOneWidget);
    expect(find.text('Did you run out of energy?'), findsOneWidget);
    expect(find.text('Now eat a proper meal'), findsOneWidget);
    expect(h.sensors.stopped, isTrue);

    final detail = (await tester.runAsync(
      () => h.repo.rideDetail(active.id),
    ))!;
    expect(detail.ride.status, 'finished');
    expect(detail.ride.movingSeconds, 61 * 60);
    expect(
      detail.cues.firstWhere((c) => c.engineId == cue.id).status,
      'done',
    );

    // The answers to the two questions are stored.
    await tester.tapOn(find.text('No').first);
    await tester.tapOn(find.text('Yes').last);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    final answered = (await tester.runAsync(
      () => h.repo.rideDetail(active.id),
    ))!.ride;
    expect(answered.ranOutOfEnergy, isFalse);
    expect(answered.stomachTrouble, isTrue);

    // And the ride is in the history.
    await tester.tapOn(find.widgetWithText(FilledButton, 'Done'));
    expect(find.text('Recent rides'), findsOneWidget);
    expect(find.text('Tagaytay loop'), findsWidgets);

    // Opened again later, the review no longer tells the rider to go and eat.
    await tester.tapOn(find.byType(RideTile));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(find.text('Fueling score'), findsOneWidget);
    expect(find.text('Now eat a proper meal'), findsNothing);
  });

  testWidgets('everything a rider touches while riding is glove-sized', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await rideFor(tester, h, const Duration(minutes: 41));

    final cue = h.container.read(rideSessionProvider)!.state.value.view.activeCue!;
    final sentence = h.container.read(rideSessionProvider)!.text.sentence(cue);
    final words = tester.widget<Text>(find.text(sentence));
    expect(words.style!.fontSize, greaterThanOrEqualTo(Touch.cueText));
    expect(Touch.cueText, greaterThanOrEqualTo(28));

    for (final label in [
      'Done',
      'Later',
      'Skip',
      'I ate',
      'I drank',
      'Refilled',
      'Cramps or dizzy',
    ]) {
      final button = find.ancestor(
        of: find.text(label),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(button, findsOneWidget, reason: label);
      expect(
        tester.getSize(button).height,
        greaterThanOrEqualTo(Touch.ride),
        reason: '"$label" must be at least ${Touch.ride} dp tall',
      );
    }
  });

  testWidgets('a rider can log food and water themselves, and report symptoms', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await rideFor(tester, h, const Duration(minutes: 5));
    final session = h.container.read(rideSessionProvider)!;

    await tester.tapOn(find.text('I drank'));
    await tester.tapOn(find.text('200 mL'));
    expect(session.state.value.view.fluidLoggedMl, 200);

    await tester.tapOn(find.text('I ate'));
    expect(find.text('What did you eat?'), findsOneWidget);
    await tester.tapOn(find.textContaining('Banana').first);
    expect(session.state.value.view.carbsLoggedG, 23);

    await tester.tapOn(find.text('Cramps or dizzy'));
    expect(session.state.value.view.activeCue!.kind, CueKind.coolDown);
    expect(find.textContaining('Stop and cool down.'), findsOneWidget);
    await tester.runAsync(session.settled);
  });

  testWidgets('food eaten from the pocket with "I ate" is not offered again', (
    tester,
  ) async {
    const banana = 'Banana (lakatan or latundan)';
    final h = await pumpFuelCue(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
    await tester.type(fieldLabelled('Ride name'), 'One banana');
    await tester.type(fieldLabelled('Distance (km)'), '60');
    await tester.type(fieldLabelled('Climbing (m)'), '500');
    await tester.type(fieldLabelled('Hours'), '3');
    await tester.type(fieldLabelled('Minutes'), '0');
    await tester.tapOn(find.text('What are you bringing?'));
    await tester.tapOn(find.byTooltip('$banana +'));
    await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    final session = h.container.read(rideSessionProvider)!;
    final bananaId = session.setup.pantry.single.id;

    await rideFor(tester, h, const Duration(minutes: 5));
    await tester.tapOn(find.text('I ate'));
    await tester.tapOn(find.text(banana).first);
    expect(session.state.value.view.carbsLoggedG, 23);

    // The only banana is gone: the next eating cue asks for grams instead.
    await rideFor(tester, h, const Duration(minutes: 60));
    final eats = h.output.presented.where((p) => p.cue.kind.hasEat).toList();
    expect(eats, isNotEmpty);
    for (final eat in eats) {
      expect(eat.cue.food?.foodId, isNot(bananaId), reason: eat.sentence);
    }
    await tester.runAsync(session.settled);
  });

  testWidgets('leaving the ride screen keeps the ride, and Home offers it back', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await rideFor(tester, h, const Duration(minutes: 3));

    await tester.pageBack();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('You have a ride in progress'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Plan a ride'))
          .onPressed,
      isNull,
      reason: 'one ride at a time',
    );

    await tester.tapOn(find.widgetWithText(FilledButton, 'Resume'));
    expect(find.byType(RideScreen), findsOneWidget);
    expect(h.container.read(rideSessionProvider)!.isClosed, isFalse);
    await tester.runAsync(h.container.read(rideSessionProvider)!.settled);
  });

  testWidgets('a plan can be saved for later and opened again', (tester) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(OutlinedButton, 'Save for later'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Saved plans'), findsOneWidget);
    expect(await tester.runAsync(h.repo.activeRide), isNull);

    await tester.tapOn(find.text('Tagaytay loop'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(fieldLabelled('Distance (km)')).controller!.text,
      '60',
    );
    expect(
      tester.widget<TextFormField>(fieldLabelled('Climbing (m)')).controller!.text,
      '500',
    );
  });

  testWidgets('the planner refuses a ride it cannot plan', (tester) async {
    await pumpFuelCue(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
    await tester.type(fieldLabelled('Hours'), '0');
    await tester.type(fieldLabelled('Minutes'), '5');
    await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
    expect(find.byType(BriefScreen), findsNothing);
    expect(find.text('Required'), findsOneWidget, reason: 'distance is empty');
    expect(
      find.text('Plan a ride between 15 minutes and 12 hours.'),
      findsOneWidget,
    );
  });
}
