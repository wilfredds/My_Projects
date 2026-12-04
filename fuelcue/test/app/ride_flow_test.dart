import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/app/theme.dart';
import 'package:fuelcue/features/home/home_screen.dart';
import 'package:fuelcue/features/planner/brief_screen.dart';
import 'package:fuelcue/features/review/review_screen.dart';
import 'package:fuelcue/features/ride/ride_screen.dart';
import 'package:fuelcue/ui/widgets.dart';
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

/// Back from the ride screen to Home, with the ride still running.
Future<void> leaveRideScreen(WidgetTester tester) async {
  await tester.pageBack();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
  expect(find.byType(HomeScreen), findsOneWidget);
}

/// The WCAG contrast ratio of two opaque colours.
double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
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
    final cue = h.container
        .read(rideSessionProvider)!
        .state
        .value
        .view
        .activeCue!;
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

    final detail = (await tester.runAsync(() => h.repo.rideDetail(active.id)))!;
    expect(detail.ride.status, 'finished');
    expect(detail.ride.movingSeconds, 61 * 60);
    expect(detail.cues.firstWhere((c) => c.engineId == cue.id).status, 'done');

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

    // And it shows the answers the rider gave, not the ride as it was
    // before they answered.
    final answers = tester
        .widgetList<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
        .map((b) => b.selected)
        .toList();
    expect(answers, [
      {false},
      {true},
    ]);
  });

  testWidgets('everything a rider touches while riding is glove-sized', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await rideFor(tester, h, const Duration(minutes: 41));

    final cue = h.container
        .read(rideSessionProvider)!
        .state
        .value
        .view
        .activeCue!;
    final sentence = h.container.read(rideSessionProvider)!.text.sentence(cue);
    final words = tester.widget<Text>(find.text(sentence));
    expect(words.style!.fontSize, greaterThanOrEqualTo(Touch.cueText));
    expect(Touch.cueText, greaterThanOrEqualTo(28));

    void gloveSized(List<String> labels) {
      for (final label in labels) {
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
    }

    // While a cue is up: its answers, and the symptom button further up.
    gloveSized(['Done', 'Later', 'Skip', 'Cramps or dizzy']);

    // Once it is answered: the logging buttons.
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.runAsync(h.container.read(rideSessionProvider)!.settled);
    await tester.pump();
    gloveSized(['I ate', 'I drank', 'Refilled', 'Cramps or dizzy']);
  });

  testWidgets('while a cue is up, the bottom half of the screen is Done', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    final session = h.container.read(rideSessionProvider)!;
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

    // No cue: the logging and symptom buttons sit at the bottom.
    await rideFor(tester, h, const Duration(minutes: 5));
    expect(session.state.value.view.activeCue, isNull);
    for (final label in ['I ate', 'I drank', 'Refilled', 'Cramps or dizzy']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    await rideFor(tester, h, const Duration(minutes: 16));
    final cue = session.state.value.view.activeCue!;
    expect(cue.kind.isIntake, isTrue);
    final done = tester.getRect(find.widgetWithText(FilledButton, 'Done'));
    expect(
      done.top,
      greaterThanOrEqualTo(screen.height / 2),
      reason: 'Done is in the bottom half',
    );
    expect(
      done.contains(Offset(screen.width / 2, screen.height * 0.75)),
      isTrue,
    );
    expect(done.height, greaterThanOrEqualTo(Touch.ride * 2));
    expect(done.width, greaterThanOrEqualTo(screen.width - 2 * Gap.m - 1));
    // Later and Skip are smaller, and above it.
    for (final label in ['Later', 'Skip']) {
      final rect = tester.getRect(
        find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(rect.bottom, lessThanOrEqualTo(done.top), reason: label);
      expect(rect.height, lessThan(done.height), reason: label);
    }
    // Nothing that logs or reports can be hit by a stab at the bottom.
    for (final label in ['I ate', 'I drank', 'Refilled']) {
      expect(find.text(label), findsNothing, reason: label);
    }

    // A stab at the lowest point of the screen answers the cue, and
    // reports nothing.
    await tester.tapAt(Offset(screen.width / 2, screen.height - Gap.m - 4));
    await tester.runAsync(session.settled);
    await tester.pump();
    expect(session.state.value.view.activeCue, isNull);
    final row = (await tester.runAsync(
      () => h.repo.rideDetail(session.rideId),
    ))!;
    expect(row.cues.firstWhere((c) => c.engineId == cue.id).status, 'done');
    expect(find.text('I ate'), findsOneWidget);
  });

  testWidgets('an answer goes to the cue the rider saw, not a newer one', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    final session = h.container.read(rideSessionProvider)!;
    await rideFor(tester, h, const Duration(minutes: 21));
    final shown = session.state.value.view.activeCue!;
    expect(shown.kind.isIntake, isTrue);

    VoidCallback pressOf(String label) => tester
        .widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text(label),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        )
        .onPressed!;
    final answers = [pressOf('Done'), pressOf('Later'), pressOf('Skip')];

    // A newer cue takes its place before the tap lands.
    session.reportSymptom();
    final newer = session.state.value.view.activeCue!;
    expect(newer.id, isNot(shown.id));

    for (final answer in answers) {
      answer();
      expect(session.state.value.view.activeCue?.id, newer.id);
    }
    await tester.runAsync(session.settled);
  });

  testWidgets('the fuel gauge is a picture, not a measurement', (tester) async {
    final semantics = tester.ensureSemantics();
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await rideFor(tester, h, const Duration(minutes: 5));
    await tester.tapOn(find.text('I drank'));
    await tester.tapOn(find.text('200 mL'));

    final fuel = find.byType(Gauge).first;
    final water = find.byType(Gauge).last;
    // No exact figure on the tank: no percentage and no grams.
    expect(
      find.descendant(of: fuel, matching: find.textContaining('%')),
      findsNothing,
    );
    expect(
      find.descendant(of: fuel, matching: find.textContaining(' g')),
      findsNothing,
    );
    // And the screen says what it is.
    expect(
      find.descendant(
        of: fuel,
        matching: find.text('A picture to learn from, not a measurement.'),
      ),
      findsOneWidget,
    );

    // A screen reader hears the same as the screen shows, captions too.
    final fuelLabel = tester.getSemantics(fuel).label;
    expect(fuelLabel, contains('Fuel'));
    expect(fuelLabel, contains('full'));
    expect(fuelLabel, contains('not a measurement'));
    expect(fuelLabel, isNot(contains('%')));
    final waterLabel = tester.getSemantics(water).label;
    expect(waterLabel, contains('Water'));
    expect(waterLabel, contains('%'));
    expect(waterLabel, contains('Drunk 200 of'));
    semantics.dispose();
    await tester.runAsync(h.container.read(rideSessionProvider)!.settled);
  });

  testWidgets(
    'a rider can log food and water themselves, and report symptoms',
    (tester) async {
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
    },
  );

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
    // Enough pandesal for the plan, so the brief adds no bananas to the
    // pocket: there is exactly one. Half a banana is nearer a cue's 15 g
    // than half a pandesal, so the banana would be offered if it were
    // still there.
    for (var i = 0; i < 10; i++) {
      await tester.tapOn(find.byTooltip('Pandesal +'));
    }
    await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    final session = h.container.read(rideSessionProvider)!;
    const bananaId = 'f00d0000-0000-4000-8000-000000000001';
    expect(
      session.setup.pantry.singleWhere((f) => f.id == bananaId).quantity,
      1,
    );

    await rideFor(tester, h, const Duration(minutes: 5));
    await tester.tapOn(find.text('I ate'));
    await tester.tapOn(find.text(banana).first);
    expect(session.state.value.view.carbsLoggedG, 23);

    // The only banana is gone: the next eating cues offer pandesal.
    await rideFor(tester, h, const Duration(minutes: 60));
    final eats = h.output.presented.where((p) => p.cue.kind.hasEat).toList();
    expect(eats, isNotEmpty);
    for (final eat in eats) {
      expect(eat.cue.food, isNotNull, reason: eat.sentence);
      expect(eat.cue.food!.foodId, isNot(bananaId), reason: eat.sentence);
    }
    await tester.runAsync(session.settled);
  });

  testWidgets(
    'leaving the ride screen keeps the ride, and Home offers it back',
    (tester) async {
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
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Plan a ride'),
            )
            .onPressed,
        isNull,
        reason: 'one ride at a time',
      );

      await tester.tapOn(find.widgetWithText(FilledButton, 'Resume'));
      expect(find.byType(RideScreen), findsOneWidget);
      expect(h.container.read(rideSessionProvider)!.isClosed, isFalse);
      await tester.runAsync(h.container.read(rideSessionProvider)!.settled);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('while a ride runs, Plan a ride stays readable and says why '
        '(${brightness.name})', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final h = await pumpFuelCue(tester);
      await planRide(tester);
      await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
      await rideFor(tester, h, const Duration(minutes: 3));
      await leaveRideScreen(tester);

      final plan = find.widgetWithText(FilledButton, 'Plan a ride');
      final button = tester.widget<FilledButton>(plan);
      expect(button.onPressed, isNull);
      final card = Theme.of(tester.element(plan)).colorScheme.primary;
      const disabled = {WidgetState.disabled};
      final back = Color.alphaBlend(
        button.style!.backgroundColor!.resolve(disabled)!,
        card,
      );
      final label = Color.alphaBlend(
        button.style!.foregroundColor!.resolve(disabled)!,
        back,
      );
      expect(
        contrast(label, back),
        greaterThanOrEqualTo(4.5),
        reason: 'the label can still be read',
      );
      expect(
        contrast(back, card),
        greaterThan(1.1),
        reason: 'the button can still be seen on the card',
      );
      expect(
        find.text('Finish the ride in progress before you plan the next one.'),
        findsOneWidget,
      );
      await tester.runAsync(h.container.read(rideSessionProvider)!.settled);
    });
  }

  testWidgets('End it on Home asks first, and Keep riding keeps the ride', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await rideFor(tester, h, const Duration(minutes: 3));
    final session = h.container.read(rideSessionProvider)!;
    await leaveRideScreen(tester);

    await tester.tapOn(find.widgetWithText(OutlinedButton, 'End it'));
    expect(find.text('End this ride?'), findsOneWidget);
    await tester.tapOn(find.text('Keep riding'));
    expect(find.text('End this ride?'), findsNothing);
    expect(session.isClosed, isFalse);
    expect(find.text('You have a ride in progress'), findsOneWidget);
    expect(await tester.runAsync(h.repo.activeRide), isNotNull);

    await tester.tapOn(find.widgetWithText(OutlinedButton, 'End it'));
    await tester.tap(find.text('End and review'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(session.isClosed, isTrue);
    expect(find.byType(ReviewScreen), findsOneWidget);
    final row = (await tester.runAsync(
      () => h.repo.rideDetail(session.rideId),
    ))!;
    expect(row.ride.status, 'finished');
  });

  testWidgets('End and review on Home opens the review even when the ride\'s '
      'end takes the card away first', (tester) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await rideFor(tester, h, const Duration(minutes: 3));
    final session = h.container.read(rideSessionProvider)!;
    await leaveRideScreen(tester);

    // On a phone, stopping the ride's service is a round trip to Android,
    // and frames keep coming while it happens.
    final stopping = h.keepAlive.holdStop = Completer<void>();
    final stopsBefore = h.keepAlive.stops;
    await tester.tapOn(find.widgetWithText(OutlinedButton, 'End it'));
    await tester.tap(find.text('End and review'));
    for (var i = 0; i < 100 && h.keepAlive.stops == stopsBefore; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(h.keepAlive.stops, stopsBefore + 1, reason: 'the ride is ending');
    // The ride is stored as finished by now, so Home draws without it.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('You have a ride in progress'), findsNothing);

    stopping.complete();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(session.isClosed, isTrue);
    expect(find.byType(ReviewScreen), findsOneWidget);
  });

  testWidgets('End it on Home can throw the ride away', (tester) async {
    final h = await pumpFuelCue(tester);
    await planRide(tester);
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
    await rideFor(tester, h, const Duration(minutes: 3));
    final session = h.container.read(rideSessionProvider)!;
    await leaveRideScreen(tester);

    await tester.tapOn(find.widgetWithText(OutlinedButton, 'End it'));
    await tester.tap(find.text('Discard this ride'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(session.isClosed, isTrue);
    expect(find.byType(ReviewScreen), findsNothing);
    expect(find.text('You have a ride in progress'), findsNothing);
    final row = (await tester.runAsync(
      () => h.repo.rideDetail(session.rideId),
    ))!;
    expect(row.ride.status, 'discarded');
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
      tester
          .widget<TextFormField>(fieldLabelled('Distance (km)'))
          .controller!
          .text,
      '60',
    );
    expect(
      tester
          .widget<TextFormField>(fieldLabelled('Climbing (m)'))
          .controller!
          .text,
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
