import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/features/planner/brief_screen.dart';
import 'package:fuelcue/features/planner/ride_check_screen.dart';
import 'package:fuelcue/features/ride/ride_screen.dart';
import 'package:fuelcue/features/settings/settings_screen.dart';
import 'package:fuelcue/ride/ride_io.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import 'ride_flow_test.dart' show planRide;

/// The rationale every location problem carries.
const _withoutLocation =
    'Without location, FuelCue runs as a timer: no distance, no descent '
    'hold, no auto-pause.';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pumpAndSettle();
}

/// The rider leaves for the phone's Settings and comes back.
Future<void> backFromSettings(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await settle(tester);
}

Future<void> tapStart(WidgetTester tester) async {
  await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
  await settle(tester);
}

void main() {
  group('the pre-ride check', () {
    testWidgets('with everything ready, Start goes straight to the ride', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await planRide(tester);
      await tapStart(tester);
      expect(find.byType(RideCheckScreen), findsNothing);
      expect(find.byType(RideScreen), findsOneWidget);
      expect(h.readiness.locationAsks, 0);
    });

    testWidgets('location is explained first, then asked for', (tester) async {
      final h = await pumpFuelCue(tester);
      h.readiness
        ..locationNow = LocationAccess.notAsked
        ..locationAfterAsking = LocationAccess.ready;
      await planRide(tester);
      await tapStart(tester);

      expect(find.byType(RideCheckScreen), findsOneWidget);
      expect(find.textContaining(_withoutLocation), findsOneWidget);
      expect(
        find.textContaining('only during a ride, and it stays on this phone'),
        findsOneWidget,
      );
      // Not asked yet: the explanation comes before the phone's prompt.
      expect(h.readiness.locationAsks, 0);
      expect(
        find.widgetWithText(FilledButton, 'Start as a timer'),
        findsOneWidget,
      );

      await tester.tapOn(find.text('Allow location'));
      await settle(tester);
      expect(h.readiness.locationAsks, 1);
      expect(find.textContaining('Location is on.'), findsOneWidget);

      await tapStart(tester);
      expect(find.byType(RideScreen), findsOneWidget);
      expect(h.sensors.started, isTrue);
    });

    testWidgets(
      'location refused for good: a way to Settings, and a ride as a timer',
      (tester) async {
        // As on Android: looking only ever says "not asked". Refused for
        // good shows only in the prompt's answer, which comes back at once
        // with no prompt on screen.
        final h = await pumpFuelCue(tester);
        h.readiness
          ..locationNow = LocationAccess.notAsked
          ..locationAfterAsking = LocationAccess.blocked;
        await planRide(tester);
        await tapStart(tester);

        await tester.tapOn(find.text('Allow location'));
        await settle(tester);
        expect(h.readiness.locationAsks, 1);
        expect(
          find.textContaining('Location is blocked for FuelCue.'),
          findsOneWidget,
        );
        expect(find.textContaining(_withoutLocation), findsOneWidget);
        expect(find.text('Allow location'), findsNothing);
        await tester.tapOn(find.text('Open Settings'));
        expect(h.readiness.opened, ['app']);
        expect(
          await tester.runAsync(
            () => h.repo.setting(Repository.settingLocationRefused),
          ),
          'on',
        );

        // Nothing changed in Settings: still blocked, not "Allow" again.
        await backFromSettings(tester);
        expect(
          find.textContaining('Location is blocked for FuelCue.'),
          findsOneWidget,
        );
        expect(h.readiness.locationAsks, 1);

        await tester.tapOn(
          find.widgetWithText(FilledButton, 'Start as a timer'),
        );
        await settle(tester);
        expect(find.byType(RideScreen), findsOneWidget);
      },
    );

    testWidgets('a refusal for good is remembered until location is allowed', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.runAsync(
        () => h.repo.setSetting(Repository.settingLocationRefused, 'on'),
      );
      h.readiness
        ..locationNow = LocationAccess.notAsked
        ..locationAfterAsking = LocationAccess.blocked;
      await planRide(tester);
      await tapStart(tester);

      // The next ride's check offers Settings straight away, and does
      // not try a prompt that would not show.
      expect(find.byType(RideCheckScreen), findsOneWidget);
      expect(
        find.textContaining('Location is blocked for FuelCue.'),
        findsOneWidget,
      );
      expect(find.text('Allow location'), findsNothing);
      await tester.tapOn(find.text('Open Settings'));
      expect(h.readiness.opened, ['app']);
      expect(h.readiness.locationAsks, 0);

      // The rider allows it in Settings and comes back.
      h.readiness.locationNow = LocationAccess.ready;
      await backFromSettings(tester);
      expect(find.textContaining('Location is on.'), findsOneWidget);
      expect(
        await tester.runAsync(
          () => h.repo.setting(Repository.settingLocationRefused),
        ),
        'off',
      );

      // Taken away again later: the phone may ask again, so it is tried.
      h.readiness
        ..locationNow = LocationAccess.notAsked
        ..locationAfterAsking = LocationAccess.ready;
      await backFromSettings(tester);
      await tester.tapOn(find.text('Allow location'));
      await settle(tester);
      expect(h.readiness.locationAsks, 1);
      expect(find.textContaining('Location is on.'), findsOneWidget);
    });

    testWidgets('location switched off: turned on from the check', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      h.readiness.locationNow = LocationAccess.off;
      await planRide(tester);
      await tapStart(tester);

      expect(
        find.textContaining('Location is switched off on this phone.'),
        findsOneWidget,
      );
      await tester.tapOn(find.text('Turn on location'));
      expect(h.readiness.opened, ['location']);

      // The rider switches it on and comes back: the check looks again.
      h.readiness.locationNow = LocationAccess.ready;
      await backFromSettings(tester);
      expect(find.textContaining('Location is on.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Start ride'), findsOneWidget);
    });

    testWidgets('approximate location: precise is asked for, then Settings', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      h.readiness.locationNow = LocationAccess.approximate;
      await planRide(tester);
      await tapStart(tester);

      expect(
        find.textContaining('only has your approximate location'),
        findsOneWidget,
      );
      await tester.tapOn(find.text('Allow precise location'));
      await settle(tester);
      expect(h.readiness.locationAsks, 1);
      // Still approximate: the prompt will not come back, Settings will.
      await tester.tapOn(find.text('Open Settings'));
      expect(h.readiness.opened, ['app']);
    });

    testWidgets('refused notifications lead to the notification settings', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      h.readiness
        ..notifications = false
        ..notificationsAfterAsking = false;
      await planRide(tester);
      await tapStart(tester);

      expect(find.textContaining('Notifications are off.'), findsOneWidget);
      await tester.tapOn(find.text('Allow notifications'));
      await settle(tester);
      expect(h.readiness.notificationAsks, 1);
      await tester.tapOn(find.text('Open Settings'));
      expect(h.readiness.opened, ['notifications']);

      // Location is fine, so this is a full ride.
      await tapStart(tester);
      expect(find.byType(RideScreen), findsOneWidget);
    });

    testWidgets('Back from the check starts nothing', (tester) async {
      final h = await pumpFuelCue(tester);
      h.readiness.locationNow = LocationAccess.notAsked;
      await planRide(tester);
      await tapStart(tester);
      await tester.pageBack();
      await settle(tester);
      expect(find.byType(BriefScreen), findsOneWidget);
      expect(h.sensors.started, isFalse);
      expect(await tester.runAsync(h.repo.activeRide), isNull);
      // And Start can be tapped again.
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Start ride'),
            )
            .onPressed,
        isNotNull,
      );
    });
  });

  group('battery optimisation', () {
    testWidgets(
      'is explained once, before the first ride, and can be skipped',
      (tester) async {
        final h = await pumpFuelCue(tester);
        h.readiness.battery = false;
        await planRide(tester);
        await tapStart(tester);

        expect(find.byType(RideCheckScreen), findsOneWidget);
        expect(
          find.textContaining('Some phones stop apps in the background'),
          findsOneWidget,
        );
        await tester.tapOn(find.text('Open battery settings'));
        expect(h.readiness.opened, ['battery']);
        expect(
          await tester.runAsync(
            () => h.repo.setting(Repository.settingBatteryPromptSeen),
          ),
          'on',
        );

        // Skipped: the rider goes back without changing anything, and the
        // next Start does not ask again.
        await tester.pageBack();
        await settle(tester);
        await tapStart(tester);
        expect(find.byType(RideCheckScreen), findsNothing);
        expect(find.byType(RideScreen), findsOneWidget);
      },
    );

    testWidgets('is not shown when Android already leaves FuelCue alone', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      h.readiness.battery = true;
      await planRide(tester);
      await tapStart(tester);
      expect(find.byType(RideCheckScreen), findsNothing);
      expect(
        await tester.runAsync(
          () => h.repo.setting(Repository.settingBatteryPromptSeen),
        ),
        isNull,
      );
    });

    testWidgets('Settings keeps a way back to it', (tester) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Settings'));
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.textContaining('Allowed.'), findsOneWidget);
      // Settings is one of the app's tabs and lives as long as the app:
      // it looks again whenever the rider comes back to FuelCue.
      h.readiness.battery = false;
      await backFromSettings(tester);
      expect(
        find.textContaining('Your phone may stop FuelCue in the background'),
        findsOneWidget,
      );
      await tester.tapOn(find.text('Run in the background during a ride'));
      expect(h.readiness.opened, ['battery']);

      h.readiness.battery = true;
      await backFromSettings(tester);
      expect(find.textContaining('Allowed.'), findsOneWidget);
    });
  });

  group('battery in the brief', () {
    testWidgets('a rough estimate, and a warning when the phone is low', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      h.readiness.level = 30;
      await planRide(tester);
      await settle(tester);
      // 3 hours with GPS and the screen off (the default).
      expect(
        find.text('This ride may use about 10–35% of a full charge.'),
        findsOneWidget,
      );
      expect(find.textContaining('A rough guess'), findsOneWidget);
      expect(find.textContaining('Your phone is at 30%.'), findsOneWidget);
      expect(find.textContaining('The screen stays on'), findsNothing);
    });

    testWidgets('no warning with charge to spare', (tester) async {
      final h = await pumpFuelCue(tester);
      h.readiness.level = 95;
      await planRide(tester);
      await settle(tester);
      expect(find.textContaining('Your phone is at'), findsNothing);
    });

    testWidgets('a screen kept on is called out, and counted', (tester) async {
      final h = await pumpFuelCue(tester);
      h.readiness.level = 95;
      await tester.runAsync(
        () => h.repo.setSetting(Repository.settingKeepScreenOn, 'on'),
      );
      await planRide(tester);
      await settle(tester);
      expect(find.textContaining('The screen stays on'), findsOneWidget);
      // Up to 95% for 3 hours with the screen on: even a full phone would
      // finish with less than the reserve.
      expect(
        find.text('This ride may use about 40–95% of a full charge.'),
        findsOneWidget,
      );
      expect(find.textContaining('Your phone is at 95%.'), findsOneWidget);
    });
  });

  group('keep the screen on', () {
    testWidgets('is off until the rider turns it on', (tester) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Settings'));
      await settle(tester);
      final toggle = find.widgetWithText(
        SwitchListTile,
        'Keep the screen on during a ride',
      );
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      await tester.tapOn(find.text('Home'));

      await planRide(tester);
      await tapStart(tester);
      expect(find.byType(RideScreen), findsOneWidget);
      expect(h.screenKeptOn, [false]);
    });

    testWidgets('stays on when the rider chose it', (tester) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Keep the screen on during a ride'));
      await settle(tester);
      expect(
        await tester.runAsync(
          () => h.repo.setting(Repository.settingKeepScreenOn),
        ),
        'on',
      );
      await tester.tapOn(find.text('Home'));
      await planRide(tester);
      await tapStart(tester);
      expect(h.screenKeptOn, [true]);
    });
  });

  group('the ride screen says why GPS is off', () {
    testWidgets('location switched off mid-ride', (tester) async {
      final h = await pumpFuelCue(tester);
      await planRide(tester);
      await tapStart(tester);
      await rideFor(tester, h, const Duration(seconds: 5));
      expect(find.text('Location is off. Running as a timer.'), findsNothing);

      h.sensors.access = LocationAccess.off;
      final session = h.container.read(rideSessionProvider)!;
      session.tickAt(const Duration(seconds: 30), Motion.none);
      await tester.pump();
      expect(find.text('Location is off. Running as a timer.'), findsOneWidget);
    });

    testWidgets('approximate location only', (tester) async {
      final h = await pumpFuelCue(tester);
      h.sensors.access = LocationAccess.approximate;
      // Approximate was explained before the ride; the rider rode anyway.
      h.readiness.locationNow = LocationAccess.approximate;
      await planRide(tester);
      await tapStart(tester);
      await tester.tapOn(find.widgetWithText(FilledButton, 'Start as a timer'));
      await settle(tester);
      expect(
        find.text('Only approximate location. Running as a timer.'),
        findsOneWidget,
      );
    });
  });
}
