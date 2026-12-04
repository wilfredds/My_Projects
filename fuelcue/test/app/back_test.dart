import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/app/app.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/features/ride/ride_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

/// Back must never close FuelCue while a ride is running. On Android 15 and
/// older, Back at the first screen ends in SystemNavigator.pop, which
/// finishes the window, and that used to take the ride's coaching with it.
void main() {
  testWidgets(
    'Back while riding goes home, then to the background, never closes',
    (tester) async {
      final platformCalls = <String>[];
      final hostCalls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        platformCalls.add(call.method);
        return null;
      });
      messenger.setMockMethodCallHandler(
        const MethodChannel('app.fuelcue/ride'),
        (call) async {
          hostCalls.add(call.method);
          return true;
        },
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
        messenger.setMockMethodCallHandler(
          const MethodChannel('app.fuelcue/ride'),
          null,
        );
      });

      final h = await pumpFuelCue(tester);
      final session = (await tester.runAsync(
        () => h.container
            .read(rideSessionProvider.notifier)
            .start(setup: testSetup(), name: 'Tagaytay loop'),
      ))!;
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<void>(
              builder: (_) => RideScreen(session: session),
            ),
          );
      await tester.pumpAndSettle();
      expect(find.byType(RideScreen), findsOneWidget);

      // Back on the ride screen: Home, with the ride still running.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(RideScreen), findsNothing);
      expect(find.byType(HomeShell), findsOneWidget);
      expect(session.isClosed, isFalse);

      // Back on Home: the app goes to the background, it is not closed.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(platformCalls, isNot(contains('SystemNavigator.pop')));
      expect(hostCalls, ['moveTaskToBack']);
      expect(session.isClosed, isFalse);
      expect(h.keepAlive.running, isTrue);

      // And again: still never closed.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(platformCalls, isNot(contains('SystemNavigator.pop')));
      expect(hostCalls, ['moveTaskToBack', 'moveTaskToBack']);

      // With the ride over, Back on Home closes the app as usual.
      final ended = h.container.read(rideSessionProvider.notifier).finish();
      for (
        var i = 0;
        i < 5 && h.container.read(rideSessionProvider) != null;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      expect(await ended, isNotNull);
      await tester.pumpAndSettle();
      expect(h.keepAlive.running, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(platformCalls, contains('SystemNavigator.pop'));
      expect(hostCalls, hasLength(2));
    },
  );
}
