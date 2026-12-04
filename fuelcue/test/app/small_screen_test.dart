import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/app/providers.dart';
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
      await pumpFuelCue(
        tester,
        withProfile: false,
        size: const Size(360, 640),
      );
      expect(find.byType(OnboardingScreen), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -4000));
      await tester.pumpAndSettle();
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
      await tester.type(fieldLabelled(l10n.planName), 'Tagaytay — Talisay loop');
      await tester.type(fieldLabelled(l10n.planDistance), '120');
      await tester.type(fieldLabelled(l10n.planClimb), '1500');
      await tester.type(fieldLabelled(l10n.planHours), '6');
      await tester.type(fieldLabelled(l10n.planMinutes), '30');
      // Low battery, and nothing ready on the phone: the brief's battery
      // warning and every card of the pre-ride check are laid out.
      h.readiness
        ..level = 30
        ..locationNow = LocationAccess.blocked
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
