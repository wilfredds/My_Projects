import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/app/theme.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/features/baon/baon_screen.dart';
import 'package:fuelcue/features/onboarding/onboarding_screen.dart';
import 'package:fuelcue/features/planner/brief_screen.dart';
import 'package:fuelcue/features/planner/ride_check_screen.dart';
import 'package:fuelcue/features/review/review_screen.dart';
import 'package:fuelcue/features/ride/ride_screen.dart';
import 'package:fuelcue/l10n/app_localizations.dart';
import 'package:fuelcue/ride/ride_io.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// A layout that does not fit throws in a widget test, so walking the app on
/// the smallest phone it supports, in the longer language, with the system
/// font turned up, is a test of every screen's layout at once.
void main() {
  for (final language in ['en', 'tl']) {
    testWidgets('onboarding fits a small phone with large text ($language)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.localeTestValue = Locale(language);
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      await pumpFuelCue(tester, withProfile: false, size: const Size(360, 640));
      expect(find.byType(OnboardingScreen), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -4000));
      await tester.pumpAndSettle();
    });

    testWidgets('a cue is answered without scrolling, on a small phone with '
        'large text ($language)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final l10n = lookupL10n(Locale(language));
      final h = await pumpFuelCue(
        tester,
        language: language,
        size: const Size(360, 640),
      );
      // A status bar and a three-button navigation bar.
      const bars = FakeViewPadding(top: 24, bottom: 48);
      tester.view
        ..padding = bars
        ..viewPadding = bars;
      await tester.pumpAndSettle();
      const screen = Size(360, 640);
      const visibleTop = 24.0;
      const visibleBottom = 640.0 - 48;

      Rect button(String label) => tester.getRect(
        find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      void onScreen(Rect rect, String what) {
        expect(rect.top, greaterThanOrEqualTo(visibleTop), reason: what);
        expect(rect.bottom, lessThanOrEqualTo(visibleBottom), reason: what);
      }

      await tester.tapOn(find.widgetWithText(FilledButton, l10n.homePlanRide));
      await tester.type(fieldLabelled(l10n.planName), 'Tagaytay loop');
      await tester.type(fieldLabelled(l10n.planDistance), '60');
      await tester.type(fieldLabelled(l10n.planClimb), '500');
      await tester.type(fieldLabelled(l10n.planHours), '3');
      await tester.type(fieldLabelled(l10n.planMinutes), '0');
      await tester.tapOn(find.widgetWithText(FilledButton, l10n.planSeeBrief));
      await tester.tapOn(find.widgetWithText(FilledButton, l10n.briefStart));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RideScreen), findsOneWidget);
      final session = h.container.read(rideSessionProvider)!;

      // With no cue up, the logging and symptom buttons are all on screen.
      for (final label in [
        l10n.rideIAte,
        l10n.rideIDrank,
        l10n.rideRefilled,
        l10n.rideSymptom,
      ]) {
        onScreen(button(label), label);
      }

      final kinds = <CueKind>{};
      for (var minute = 0; minute < 90 && kinds.length < 2; minute++) {
        await rideFor(tester, h, const Duration(minutes: 1));
        final cue = session.state.value.view.activeCue;
        if (cue == null) continue;
        final done = tester.getRect(
          find.widgetWithText(FilledButton, l10n.actionDone),
        );
        onScreen(done, 'Done for ${cue.kind}');
        expect(done.top, greaterThanOrEqualTo(screen.height / 2));
        expect(done.height, greaterThanOrEqualTo(Touch.ride * 1.5));
        if (cue.kind.isIntake) {
          for (final label in [
            if (!cue.returned) l10n.actionLater,
            l10n.actionSkip,
          ]) {
            final rect = button(label);
            onScreen(rect, label);
            expect(rect.bottom, lessThanOrEqualTo(done.top), reason: label);
          }
        }
        // The start of the cue is in view above the buttons.
        final words = tester.getRect(find.text(session.text.sentence(cue)));
        expect(words.top, greaterThanOrEqualTo(visibleTop));
        expect(words.top, lessThan(done.top - Touch.ride));

        // Tapped where it is: no scrolling first.
        await tester.tapAt(done.center);
        await tester.runAsync(session.settled);
        await tester.pump();
        expect(session.state.value.view.activeCue?.id, isNot(cue.id));
        kinds.add(cue.kind);
      }
      expect(kinds, hasLength(2), reason: 'a drink cue and an eat cue');
      await tester.runAsync(session.settled);
    });

    testWidgets('a new cue starts in view even after the list was scrolled, '
        'on a small phone with large text ($language)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final l10n = lookupL10n(Locale(language));
      final h = await pumpFuelCue(
        tester,
        language: language,
        size: const Size(360, 640),
      );
      const bars = FakeViewPadding(top: 24, bottom: 48);
      tester.view
        ..padding = bars
        ..viewPadding = bars;
      await tester.pumpAndSettle();
      const visibleTop = 24.0;

      await tester.tapOn(find.widgetWithText(FilledButton, l10n.homePlanRide));
      await tester.type(fieldLabelled(l10n.planName), 'Tagaytay loop');
      await tester.type(fieldLabelled(l10n.planDistance), '60');
      await tester.type(fieldLabelled(l10n.planClimb), '500');
      await tester.type(fieldLabelled(l10n.planHours), '3');
      await tester.type(fieldLabelled(l10n.planMinutes), '0');
      await tester.tapOn(find.widgetWithText(FilledButton, l10n.planSeeBrief));
      await tester.tapOn(find.widgetWithText(FilledButton, l10n.briefStart));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RideScreen), findsOneWidget);
      final session = h.container.read(rideSessionProvider)!;

      for (var minute = 0; minute < 90; minute++) {
        await rideFor(tester, h, const Duration(minutes: 1));
        if (session.state.value.view.activeCue != null) break;
      }
      final first = session.state.value.view.activeCue;
      expect(first, isNotNull);

      // The symptom button sits at the end of the list while a cue is up:
      // scroll down to it, as a rider would, and tap it.
      final symptom = find.ancestor(
        of: find.text(l10n.rideSymptom),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      await tester.scrollUntilVisible(
        symptom,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final scrolled = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels;
      final firstWords = find.text(session.text.sentence(first!));
      expect(
        scrolled > 0 &&
            (firstWords.evaluate().isEmpty ||
                tester.getRect(firstWords).top < visibleTop),
        isTrue,
        reason: 'the list is scrolled past the start of the cue',
      );
      await tester.tap(symptom);
      await tester.runAsync(session.settled);
      await tester.pumpAndSettle();

      final coolDown = session.state.value.view.activeCue;
      expect(coolDown?.kind, CueKind.coolDown);
      final done = tester.getRect(
        find.widgetWithText(FilledButton, l10n.actionDone),
      );
      final words = tester.getRect(find.text(session.text.sentence(coolDown!)));
      // The new cue is read from its start: its title is whole and in view,
      // and its sentence starts in view above Done. (The test font is far
      // wider than the phone's, so a long title can push the sentence low.)
      final title = tester.getRect(
        find.text(session.text.title(coolDown).toUpperCase()),
      );
      expect(title.top, greaterThanOrEqualTo(visibleTop));
      expect(title.bottom, lessThanOrEqualTo(done.top));
      expect(words.top, greaterThanOrEqualTo(visibleTop));
      expect(words.top, lessThan(done.top));
      await tester.runAsync(session.settled);
    });

    testWidgets('every screen fits a small phone with large text ($language)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final l10n = lookupL10n(Locale(language));
      final h = await pumpFuelCue(
        tester,
        language: language,
        size: const Size(360, 640),
      );

      // The five tabs.
      for (var tab = 1; tab < 5; tab++) {
        await tester.tap(find.byType(NavigationDestination).at(tab));
        await tester.pumpAndSettle();
      }

      // The food editor, from the Baon tab.
      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.byType(FoodEditorScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // Plan, brief, ride.
      await tester.tap(find.byType(NavigationDestination).at(0));
      await tester.pumpAndSettle();
      await tester.tapOn(find.widgetWithText(FilledButton, l10n.homePlanRide));
      await tester.type(
        fieldLabelled(l10n.planName),
        'Tagaytay — Talisay loop',
      );
      await tester.type(fieldLabelled(l10n.planDistance), '120');
      await tester.type(fieldLabelled(l10n.planClimb), '1500');
      await tester.type(fieldLabelled(l10n.planHours), '6');
      await tester.type(fieldLabelled(l10n.planMinutes), '30');
      // Low battery, and nothing ready on the phone (location refused for
      // good on an earlier ride): the brief's battery warning and every
      // card of the pre-ride check are laid out.
      await tester.runAsync(
        () => h.repo.setSetting(Repository.settingLocationRefused, 'on'),
      );
      h.readiness
        ..level = 30
        ..locationNow = LocationAccess.notAsked
        ..notifications = false
        ..battery = false;
      await tester.tapOn(find.widgetWithText(FilledButton, l10n.planSeeBrief));
      expect(find.byType(BriefScreen), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -4000));
      await tester.pumpAndSettle();

      await tester.tapOn(find.widgetWithText(FilledButton, l10n.briefStart));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RideCheckScreen), findsOneWidget);
      expect(find.textContaining(l10n.checkLocationBlocked), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      await tester.tapOn(
        find.widgetWithText(FilledButton, l10n.checkStartTimer),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RideScreen), findsOneWidget);

      // Long enough for the clock to pass an hour and several cues to show,
      // one of them left on screen.
      final session = h.container.read(rideSessionProvider)!;
      for (var i = 0; i < 8; i++) {
        await rideFor(tester, h, const Duration(minutes: 10));
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(session.state.value.view.wall, const Duration(minutes: 80));
      expect(h.output.presented, isNotEmpty);

      await tester.tapOn(find.text(l10n.rideEnd));
      await tester.tap(find.text(l10n.rideEndSave));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReviewScreen), findsOneWidget);

      // Scroll the review to the bottom so every card is laid out.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
    });
  }
}
