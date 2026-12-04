import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/data/gpx_parser.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:fuelcue/data/sync/account.dart';
import 'package:fuelcue/data/sync/remote_store.dart';
import 'package:fuelcue/data/sync/sync_service.dart';
import 'package:fuelcue/app/auto_sync.dart';
import 'package:fuelcue/features/onboarding/onboarding_screen.dart';
import 'package:fuelcue/features/planner/brief_screen.dart';
import 'package:fuelcue/ride/ride_session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pumpAndSettle();
}

final class _FakeRemote implements RemoteStore {
  bool deleteFails = false;
  int deleted = 0;

  /// The code deleteAccount fails with, when set.
  String? deleteCode;

  /// How many syncs reached the pull. Each reads sweat_tests once (and
  /// profiles more than once: this fake keeps nothing, so a pushed profile
  /// is looked for again).
  int syncs = 0;

  @override
  String? userId = '11111111-1111-4111-8111-111111111111';

  @override
  Future<void> deleteAccount() async {
    if (deleteFails) throw const RemoteStoreException('08006');
    final code = deleteCode;
    if (code != null) throw RemoteStoreException(code);
    deleted++;
  }

  @override
  Future<List<Map<String, Object?>>> changedSince(
    String table, {
    String? after,
    required int limit,
  }) async {
    if (table == 'sweat_tests') syncs++;
    return const [];
  }

  @override
  Future<void> insertIgnoringDuplicates(
    String table,
    List<Map<String, Object?>> rows, {
    required String onConflict,
  }) async {}

  @override
  Future<List<Map<String, Object?>>> upsert(
    String table,
    List<Map<String, Object?>> rows, {
    required String onConflict,
  }) async => const [];
}

final class _FakeAccount implements Account {
  _FakeAccount(this.email);

  final _FakeRemote store = _FakeRemote();
  int signedOut = 0;

  @override
  String? email;

  @override
  Stream<String?> get changes => const Stream.empty();

  @override
  RemoteStore get remote => store;

  @override
  Future<void> sendCode(String email) async {}

  /// Thrown by [signOut], when set. Supabase drops the session on the
  /// phone before it tells the server, so an offline sign-out throws with
  /// the rider already signed out here; [signOutKeepsSession] models a
  /// sign-out that failed before that.
  Object? signOutError;
  bool signOutKeepsSession = false;

  @override
  Future<void> signOut() async {
    signedOut++;
    final error = signOutError;
    if (error == null || !signOutKeepsSession) email = null;
    if (error != null) throw error;
  }

  @override
  Future<void> verify(String email, String code) async {}
}

/// A signed-out account that records the sign-in steps and signs in when
/// the right code is given.
final class _SigningInAccount implements Account {
  final _FakeRemote store = _FakeRemote();
  final _changes = StreamController<String?>.broadcast();
  final codesSentTo = <String>[];
  final verified = <(String, String)>[];

  @override
  String? email;

  @override
  Stream<String?> get changes => _changes.stream;

  @override
  RemoteStore get remote => store;

  @override
  Future<void> sendCode(String email) async => codesSentTo.add(email.trim());

  @override
  Future<void> signOut() async {
    email = null;
    _changes.add(null);
  }

  @override
  Future<void> verify(String email, String code) async {
    verified.add((email.trim(), code.trim()));
    this.email = email.trim();
    _changes.add(this.email);
  }
}

/// Fills in the planner for a 60 km, 3 hour ride, packs what is asked
/// (food name to count) and opens the brief.
Future<void> planWithFood(
  WidgetTester tester, {
  Map<String, int> packed = const {},
}) async {
  await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
  await tester.type(fieldLabelled('Distance (km)'), '60');
  await tester.type(fieldLabelled('Climbing (m)'), '300');
  await tester.type(fieldLabelled('Hours'), '3');
  await tester.type(fieldLabelled('Minutes'), '0');
  if (packed.isNotEmpty) {
    await tester.tapOn(find.text('What are you bringing?'));
    for (final MapEntry(key: food, value: count) in packed.entries) {
      for (var i = 0; i < count; i++) {
        await tester.tapOn(find.byTooltip('$food +'));
      }
    }
  }
  await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
  await settle(tester);
}

/// Starts a ride and rides until a cue is up (spoken, vibrated, on the
/// lock screen), then goes back to Home with the ride still running.
Future<RideSession> rideUntilCue(WidgetTester tester, Harness h) async {
  await planWithFood(tester);
  await tester.tapOn(find.widgetWithText(FilledButton, 'Start ride'));
  await rideFor(tester, h, const Duration(minutes: 21));
  final session = h.container.read(rideSessionProvider)!;
  expect(session.state.value.view.activeCue, isNotNull);
  expect(h.output.presented, isNotEmpty);
  await tester.pageBack();
  await settle(tester);
  expect(session.isClosed, isFalse);
  return session;
}

/// What the removal dialogs say when a ride is in progress.
const rideEndsWarning =
    'You have a ride in progress. It will be ended and deleted, and it is '
    'not in any backup.';

/// Checks that the ride [session] was ended for good before its data went:
/// its cue and stop card are taken down (with the voice and vibration),
/// and GPS and the ride's service are stopped.
void expectSilenced(
  Harness h,
  RideSession session, {
  required int clearedBefore,
  required int catchUpsClearedBefore,
  required int stopsBefore,
}) {
  expect(session.isClosed, isTrue);
  expect(
    h.output.cleared,
    greaterThan(clearedBefore),
    reason: 'the cue, its voice and its vibration are taken down',
  );
  expect(
    h.output.catchUpsCleared,
    greaterThan(catchUpsClearedBefore),
    reason: 'a stop card is taken down too',
  );
  expect(h.sensors.stopped, isTrue);
  expect(h.keepAlive.stops, greaterThan(stopsBefore));
  expect(h.keepAlive.running, isFalse);
}

void main() {
  group('removing data during a ride', () {
    testWidgets('Delete everything warns, then ends the ride and takes its '
        'cue down before wiping', (tester) async {
      final h = await pumpFuelCue(tester);
      final session = await rideUntilCue(tester, h);
      final cleared = h.output.cleared;
      final catchUps = h.output.catchUpsCleared;
      final stops = h.keepAlive.stops;

      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Delete my data'));
      expect(find.text(rideEndsWarning), findsOneWidget);
      await tester.tap(find.text('Delete everything'));
      await settle(tester);

      expectSilenced(
        h,
        session,
        clearedBefore: cleared,
        catchUpsClearedBefore: catchUps,
        stopsBefore: stops,
      );
      expect(await tester.runAsync(h.repo.profile), isNull);
      expect(await tester.runAsync(h.repo.activeRide), isNull);
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('signing out with "Also remove this phone\'s data" warns '
        'once it is ticked, then ends the ride and takes its cue down', (
      tester,
    ) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      final session = await rideUntilCue(tester, h);
      final cleared = h.output.cleared;
      final catchUps = h.output.catchUpsCleared;
      final stops = h.keepAlive.stops;

      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.widgetWithText(OutlinedButton, 'Sign out'));
      expect(
        find.text(rideEndsWarning),
        findsNothing,
        reason: 'signing out alone leaves the ride running',
      );
      await tester.tapOn(find.text('Also remove this phone\'s data'));
      expect(find.text(rideEndsWarning), findsOneWidget);
      await tester.tapOn(find.widgetWithText(FilledButton, 'Sign out'));
      await settle(tester);

      expect(account.signedOut, 1);
      expectSilenced(
        h,
        session,
        clearedBefore: cleared,
        catchUpsClearedBefore: catchUps,
        stopsBefore: stops,
      );
      expect(await tester.runAsync(h.repo.profile), isNull);
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('signing out without removing anything keeps the ride '
        'running', (tester) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      final session = await rideUntilCue(tester, h);
      final cleared = h.output.cleared;

      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.widgetWithText(OutlinedButton, 'Sign out'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Sign out'));
      await settle(tester);

      expect(account.signedOut, 1);
      expect(session.isClosed, isFalse);
      expect(h.output.cleared, cleared);
      expect(h.keepAlive.running, isTrue);
    });

    testWidgets('removing another account\'s data warns about the ride in '
        'progress, then ends it and takes its cue down', (tester) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      await tester.runAsync(
        () => h.repo.setSetting(
          SyncService.ownerKey,
          '22222222-2222-4222-8222-222222222222',
        ),
      );
      await settle(tester);
      final session = await rideUntilCue(tester, h);
      final cleared = h.output.cleared;
      final catchUps = h.output.catchUpsCleared;
      final stops = h.keepAlive.stops;

      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Remove this phone\'s data'));
      expect(find.text(rideEndsWarning), findsOneWidget);
      await tester.tapOn(find.widgetWithText(FilledButton, 'Remove'));
      await settle(tester);

      expectSilenced(
        h,
        session,
        clearedBefore: cleared,
        catchUpsClearedBefore: catchUps,
        stopsBefore: stops,
      );
      expect(await tester.runAsync(h.repo.profile), isNull);
      expect(await tester.runAsync(h.repo.activeRide), isNull);
    });

    testWidgets('a ride left open by an earlier run is named too', (
      tester,
    ) async {
      final h = await pumpFuelCue(
        tester,
        seed: (db) => Repository(db).startRide(
          setup: testSetup(),
          name: 'Open ride',
          startedAt: DateTime.now(),
        ),
      );
      await settle(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Delete my data'));
      expect(find.text(rideEndsWarning), findsOneWidget);
      await tester.tap(find.text('Delete everything'));
      await settle(tester);
      expect(await tester.runAsync(h.repo.activeRide), isNull);
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });
  });

  group('settings', () {
    testWidgets('switching to Tagalog changes the app and the stored choice', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Tagalog'));
      await settle(tester);
      expect((await tester.runAsync(h.repo.profile))!.language, 'tl');
      expect(find.text('Language'), findsNothing);
      expect(find.text('Wika'), findsOneWidget);
    });

    testWidgets('cue switches and the confirmation mode are stored', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Voice'));
      await tester.tapOn(find.text('Only count it if I tap Done'));
      await settle(tester);
      expect(
        await tester.runAsync(() => h.repo.setting(Repository.settingVoice)),
        'off',
      );
      expect(
        (await tester.runAsync(h.repo.profile))!.cueConfirmation,
        CueConfirmation.tapRequired.wire,
      );
    });

    testWidgets('with no server configured, the account card says so', (
      tester,
    ) async {
      await pumpFuelCue(tester);
      await tester.tapOn(find.text('Settings'));
      expect(
        find.text(
          'Backup is not set up in this build. Everything still works on this phone.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('export hands over the rider\'s data without internals', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Export my data'));
      await settle(tester);
      final data = h.exported!;
      expect(data['format'], 'fuelcue-export');
      final profile = (data['profile']! as List).single as Map;
      expect(profile['weight_kg'], 68);
      expect(profile.containsKey('dirty'), isFalse);
      expect(profile.containsKey('synced_at'), isFalse);
      expect(data['foods'], isEmpty, reason: 'built-in foods are not theirs');
    });

    testWidgets('delete my data wipes the phone and returns to onboarding', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Delete my data'));
      expect(find.text('Delete everything?'), findsOneWidget);
      expect(find.text(rideEndsWarning), findsNothing, reason: 'no ride');
      await tester.tap(find.text('Delete everything'));
      await settle(tester);
      expect(await tester.runAsync(h.repo.profile), isNull);
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(
        h.cacheCopiesCleared,
        1,
        reason: 'an export or a GPX copy in the cache goes too',
      );
      expect(
        (await tester.runAsync(h.repo.foods))!.where((f) => f.builtIn),
        isNotEmpty,
        reason: 'the built-in Baon stays',
      );
    });

    testWidgets('cancelling the delete removes nothing', (tester) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Delete my data'));
      await tester.tapOn(find.text('Cancel'));
      await settle(tester);
      expect(await tester.runAsync(h.repo.profile), isNotNull);
      expect(h.cacheCopiesCleared, 0);
    });

    testWidgets('a signed-out rider can ask for a code and sign in with it', (
      tester,
    ) async {
      final account = _SigningInAccount();
      await pumpFuelCue(tester, account: account);
      await tester.tapOn(find.text('Settings'));
      FilledButton sendButton() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Email me a code'),
      );
      expect(sendButton().onPressed, isNull, reason: 'nothing typed yet');

      await tester.type(
        find.widgetWithText(TextField, 'Email'),
        'rider@example',
      );
      expect(sendButton().onPressed, isNull, reason: 'not an address yet');

      // The button wakes up as the rider types, with nothing else to
      // rebuild the card.
      await tester.enterText(
        find.widgetWithText(TextField, 'Email'),
        ' rider@example.com ',
      );
      await tester.pump();
      expect(sendButton().onPressed, isNotNull);

      await tester.tapOn(find.text('Email me a code'));
      await settle(tester);
      expect(account.codesSentTo, ['rider@example.com']);

      await tester.type(
        find.widgetWithText(TextField, 'Code from the email'),
        '123456',
      );
      await tester.tapOn(find.widgetWithText(FilledButton, 'Sign in'));
      await settle(tester);
      expect(account.verified, [('rider@example.com', '123456')]);
      expect(find.text('Signed in as rider@example.com'), findsOneWidget);
    });

    testWidgets('signed in, delete removes the account first, then the phone', (
      tester,
    ) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      await tester.tapOn(find.text('Settings'));
      expect(find.text('Signed in as rider@example.com'), findsOneWidget);
      await tester.tapOn(find.text('Delete my data'));
      await tester.tap(find.text('Delete everything'));
      await settle(tester);
      expect(account.store.deleted, 1);
      expect(account.signedOut, 1);
      expect(await tester.runAsync(h.repo.profile), isNull);
    });

    testWidgets('if the account cannot be deleted, nothing is removed', (
      tester,
    ) async {
      final account = _FakeAccount('rider@example.com')
        ..store.deleteFails = true;
      final h = await pumpFuelCue(tester, account: account);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Delete my data'));
      await tester.tap(find.text('Delete everything'));
      await settle(tester);
      expect(await tester.runAsync(h.repo.profile), isNotNull);
      expect(account.signedOut, 0);
      expect(
        find.textContaining('The account could not be deleted right now'),
        findsOneWidget,
      );
    });
    testWidgets('a delete whose earlier answer was lost still finishes: '
        '"already deleted" signs out and wipes the phone', (tester) async {
      final account = _FakeAccount('rider@example.com')
        ..store.deleteCode = 'P0002';
      final h = await pumpFuelCue(tester, account: account);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Delete my data'));
      await tester.tap(find.text('Delete everything'));
      await settle(tester);
      expect(account.signedOut, 1);
      expect(await tester.runAsync(h.repo.profile), isNull);
      expect(find.text('Your data has been deleted.'), findsOneWidget);
      expect(
        find.textContaining('The account could not be deleted right now'),
        findsNothing,
      );
    });

    testWidgets('signing out keeps this phone\'s data unless asked', (
      tester,
    ) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.widgetWithText(OutlinedButton, 'Sign out'));
      expect(find.text('Sign out?'), findsOneWidget);
      await tester.tapOn(find.widgetWithText(FilledButton, 'Sign out'));
      await settle(tester);
      expect(account.signedOut, 1);
      expect(await tester.runAsync(h.repo.profile), isNotNull);
    });

    testWidgets('signing out can also remove this phone\'s data', (
      tester,
    ) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      await tester.runAsync(
        () => h.repo.setSetting(SyncService.cursorKey('rides'), 'x'),
      );
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.widgetWithText(OutlinedButton, 'Sign out'));
      await tester.tapOn(find.text('Also remove this phone\'s data'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Sign out'));
      await settle(tester);
      expect(account.signedOut, 1);
      expect(await tester.runAsync(h.repo.profile), isNull);
      expect(
        await tester.runAsync(
          () => h.repo.setting(SyncService.cursorKey('rides')),
        ),
        isNull,
      );
      expect(
        (await tester.runAsync(h.repo.foods))!.where((f) => f.builtIn),
        isNotEmpty,
        reason: 'the built-in Baon stays',
      );
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('an offline sign-out still removes this phone\'s data '
        'when asked', (tester) async {
      final account = _FakeAccount('rider@example.com')
        ..signOutError = Exception('no connection');
      final h = await pumpFuelCue(tester, account: account);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.widgetWithText(OutlinedButton, 'Sign out'));
      await tester.tapOn(find.text('Also remove this phone\'s data'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Sign out'));
      await settle(tester);
      expect(account.signedOut, 1);
      expect(account.email, isNull);
      expect(
        await tester.runAsync(h.repo.profile),
        isNull,
        reason: 'signed out on the phone, so the removal goes ahead',
      );
      expect(h.cacheCopiesCleared, 1);
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('a sign-out that did not happen removes nothing and says so', (
      tester,
    ) async {
      final account = _FakeAccount('rider@example.com')
        ..signOutError = Exception('storage')
        ..signOutKeepsSession = true;
      final h = await pumpFuelCue(tester, account: account);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.widgetWithText(OutlinedButton, 'Sign out'));
      await tester.tapOn(find.text('Also remove this phone\'s data'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Sign out'));
      await settle(tester);
      expect(account.email, 'rider@example.com');
      expect(await tester.runAsync(h.repo.profile), isNotNull);
      expect(
        find.textContaining('You could not be signed out right now'),
        findsOneWidget,
      );
    });

    testWidgets('if the phone\'s data cannot be removed after signing out, '
        'the rider is told', (tester) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      h.cacheCleanError = Exception('disk');
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.widgetWithText(OutlinedButton, 'Sign out'));
      await tester.tapOn(find.text('Also remove this phone\'s data'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Sign out'));
      await settle(tester);
      expect(account.signedOut, 1);
      expect(
        find.textContaining('this phone\'s data could not be removed'),
        findsOneWidget,
      );
    });

    testWidgets('another account\'s data is not added during a ride: the '
        'rider is asked to finish it first', (tester) async {
      final account = _FakeAccount('rider@example.com');
      const other = '22222222-2222-4222-8222-222222222222';
      // Written before the app starts: a write while it watches would
      // never finish under the test clock.
      final h = await pumpFuelCue(
        tester,
        account: account,
        seed: (db) async {
          final repo = Repository(db);
          await repo.setSetting(SyncService.ownerKey, other);
          await repo.startRide(
            setup: testSetup(),
            name: 'Open ride',
            startedAt: DateTime.now(),
          );
        },
      );
      await settle(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Add it to this account'));
      expect(
        find.text('Add this phone\'s data to rider@example.com?'),
        findsNothing,
      );
      expect(
        find.text(
          'Finish your ride first. Then you can add this phone\'s data to '
          'this account.',
        ),
        findsOneWidget,
      );
      expect(
        await tester.runAsync(() => h.repo.setting(SyncService.ownerKey)),
        other,
      );
    });

    testWidgets('another account\'s data waits for the rider to choose; '
        'adding it makes it this account\'s', (tester) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      await tester.runAsync(
        () => h.repo.setSetting(
          SyncService.ownerKey,
          '22222222-2222-4222-8222-222222222222',
        ),
      );
      await settle(tester);
      await tester.tapOn(find.text('Settings'));
      expect(
        find.text('This phone has another account\'s data'),
        findsOneWidget,
      );
      expect(find.text('Back up now'), findsNothing);

      final before = account.store.syncs;
      await tester.tapOn(find.text('Add it to this account'));
      expect(
        find.text('Add this phone\'s data to rider@example.com?'),
        findsOneWidget,
      );
      await tester.tapOn(find.widgetWithText(FilledButton, 'Add it'));
      await settle(tester);
      expect(
        await tester.runAsync(() => h.repo.setting(SyncService.ownerKey)),
        account.store.userId,
      );
      expect(account.store.syncs, greaterThan(before));
      expect(find.text('Backed up.'), findsOneWidget);
      expect(find.text('Back up now'), findsOneWidget);
      expect(await tester.runAsync(h.repo.profile), isNotNull);
    });

    testWidgets('another account\'s data can be removed instead', (
      tester,
    ) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      await tester.runAsync(
        () => h.repo.setSetting(
          SyncService.ownerKey,
          '22222222-2222-4222-8222-222222222222',
        ),
      );
      await settle(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Remove this phone\'s data'));
      expect(find.text('Remove this phone\'s data?'), findsOneWidget);
      await tester.tapOn(find.widgetWithText(FilledButton, 'Remove'));
      await settle(tester);
      expect(await tester.runAsync(h.repo.profile), isNull);
      expect(account.signedOut, 0, reason: 'still signed in to this account');
      expect(
        await tester.runAsync(() => h.repo.setting(SyncService.ownerKey)),
        account.store.userId,
        reason: 'the phone now syncs with this account',
      );
      expect(find.text(rideEndsWarning), findsNothing, reason: 'no ride');
    });

    testWidgets('removing another account\'s data reports the backup that '
        'follows truly, though the wipe takes Settings away first', (
      tester,
    ) async {
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(tester, account: account);
      await tester.runAsync(
        () => h.repo.setSetting(
          SyncService.ownerKey,
          '22222222-2222-4222-8222-222222222222',
        ),
      );
      await settle(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Remove this phone\'s data'));
      // On a phone the cache clean-up is file I/O, and frames keep coming.
      final cleaning = h.holdCacheClean = Completer<void>();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      for (var i = 0; i < 50; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
        if (find.byType(OnboardingScreen).evaluate().isNotEmpty) break;
      }
      expect(
        find.byType(OnboardingScreen),
        findsOneWidget,
        reason: 'the profile is gone, so Settings is no longer on screen',
      );
      cleaning.complete();
      await settle(tester);

      expect(h.cacheCopiesCleared, 1);
      expect(
        await tester.runAsync(() => h.repo.setting(SyncService.ownerKey)),
        account.store.userId,
      );
      expect(find.textContaining('Backup did not finish'), findsNothing);
      expect(find.text('Backed up.'), findsOneWidget);
    });

    testWidgets('if another account\'s data cannot be removed, the rider is '
        'told that, and to retry the removal, never to delete the account', (
      tester,
    ) async {
      final account = _FakeAccount('rider@example.com');
      // The wipe fails as a disk error would: the whole wipe is one
      // transaction, so nothing is removed and the other account's data,
      // and the card offering to remove it, stay.
      final h = await pumpFuelCue(
        tester,
        account: account,
        seed: (db) => db.customStatement(
          'CREATE TEMP TRIGGER wipe_fails BEFORE DELETE ON profiles '
          "BEGIN SELECT RAISE(ABORT, 'disk'); END",
        ),
      );
      await tester.runAsync(
        () => h.repo.setSetting(
          SyncService.ownerKey,
          '22222222-2222-4222-8222-222222222222',
        ),
      );
      await settle(tester);
      await tester.tapOn(find.text('Settings'));
      await tester.tapOn(find.text('Remove this phone\'s data'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Remove'));
      await settle(tester);
      expect(find.textContaining('Backup did not finish'), findsNothing);
      expect(
        find.text(
          'This phone\'s data could not all be removed. Tap Remove this '
          'phone\'s data to try again.',
        ),
        findsOneWidget,
      );
      expect(account.store.deleted, 0, reason: 'the account is untouched');
      expect(
        find.text('Remove this phone\'s data'),
        findsOneWidget,
        reason: 'the action the message names is still there',
      );

      // Doing what the message says works once the disk does.
      await tester.runAsync(
        () => h.db.customStatement('DROP TRIGGER wipe_fails'),
      );
      await tester.tapOn(find.text('Remove this phone\'s data'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Remove'));
      await settle(tester);
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(
        await tester.runAsync(() => h.repo.setting(SyncService.ownerKey)),
        account.store.userId,
      );
      expect(account.store.deleted, 0);
    });
  });

  group('automatic backup', () {
    testWidgets('runs when the app starts and when it comes back, at most '
        'every 10 minutes, and never while a ride is open', (tester) async {
      var now = DateTime.now();
      final account = _FakeAccount('rider@example.com');
      final h = await pumpFuelCue(
        tester,
        account: account,
        overrides: [syncClockProvider.overrideWithValue(() => now)],
      );
      await settle(tester);
      expect(account.store.syncs, 1, reason: 'on start');
      // A minute after that sync finished, by the phone's clock.
      final lastOk = await tester.runAsync(
        () => h.repo.setting(Repository.settingLastSync),
      );
      now = DateTime.parse(lastOk!).add(const Duration(minutes: 1));

      Future<void> comeBack() async {
        final binding = tester.binding;
        binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await settle(tester);
      }

      await comeBack();
      expect(account.store.syncs, 1, reason: 'only just synced');

      now = now.add(const Duration(minutes: 11));
      await comeBack();
      expect(account.store.syncs, 2, reason: 'back after a while');

      await tester.runAsync(
        () => h.repo.startRide(
          setup: testSetup(),
          name: 'Open ride',
          startedAt: DateTime.now(),
        ),
      );
      now = now.add(const Duration(minutes: 11));
      await comeBack();
      expect(account.store.syncs, 2, reason: 'a ride is open');
    });

    testWidgets('does nothing while signed out', (tester) async {
      final account = _FakeAccount(null);
      await pumpFuelCue(tester, account: account);
      await settle(tester);
      expect(account.store.syncs, 0);
    });
  });

  group('Baon library', () {
    testWidgets('a rider can add, edit and delete their own food', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Baon'));
      expect(find.text('Common ride food'), findsOneWidget);
      expect(
        find.text(
          'These values are approximate. Check the label of what you actually buy.',
        ),
        findsOneWidget,
      );

      await tester.tapOn(find.text('Add your own'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Required'), findsNWidgets(3));

      await tester.type(fieldLabelled('Name'), '  Lola\'s  suman  ');
      await tester.type(
        fieldLabelled('One portion is (for example: 1 piece)'),
        '1 piece',
      );
      await tester.type(fieldLabelled('Carbs in one portion (g)'), '31.5');
      await tester.tapOn(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);

      var mine = (await tester.runAsync(h.repo.foods))!
          .where((f) => !f.builtIn)
          .toList();
      expect(mine.single.name, "Lola's suman", reason: 'text is tidied');
      expect(mine.single.carbsG, 31.5);
      expect(find.text('Your own'), findsOneWidget);

      await tester.tapOn(find.text("Lola's suman"));
      await tester.type(fieldLabelled('Carbs in one portion (g)'), '28');
      await tester.tapOn(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);
      mine = (await tester.runAsync(h.repo.foods))!
          .where((f) => !f.builtIn)
          .toList();
      expect(mine.single.carbsG, 28);

      await tester.tapOn(find.text("Lola's suman"));
      await tester.tapOn(find.byTooltip('Delete'));
      await settle(tester);
      expect(
        (await tester.runAsync(h.repo.foods))!.where((f) => !f.builtIn),
        isEmpty,
      );
    });

    testWidgets('a name the server would refuse is caught in the form', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Baon'));
      await tester.tapOn(find.text('Add your own'));
      await tester.type(fieldLabelled('Name'), 'Turon <2 pcs>');
      await tester.type(
        fieldLabelled('One portion is (for example: 1 piece)'),
        '1 piece',
      );
      await tester.type(fieldLabelled('Carbs in one portion (g)'), '31.55');
      await tester.tapOn(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);
      expect(find.text('Leave out the < and > signs'), findsOneWidget);
      expect(find.text('Use at most 1 digit after the point'), findsOneWidget);
      expect(
        (await tester.runAsync(h.repo.foods))!.where((f) => !f.builtIn),
        isEmpty,
      );
      final name = tester.widget<TextField>(
        find.descendant(
          of: fieldLabelled('Name'),
          matching: find.byType(TextField),
        ),
      );
      final portion = tester.widget<TextField>(
        find.descendant(
          of: fieldLabelled('One portion is (for example: 1 piece)'),
          matching: find.byType(TextField),
        ),
      );
      expect(name.maxLength, 60, reason: "the server's foods.name limit");
      expect(portion.maxLength, 40, reason: "foods.portion_label's limit");
    });

    testWidgets('built-in foods cannot be opened for editing', (tester) async {
      await pumpFuelCue(tester);
      await tester.tapOn(find.text('Baon'));
      await tester.tapOn(find.textContaining('Banana').first);
      expect(find.text('Edit food'), findsNothing);
    });
  });

  group('profile', () {
    testWidgets('a weight typed to three decimals is caught in the form', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Profile'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Run a sweat test'));
      await tester.type(fieldLabelled('Weight before (kg)'), '70.255');
      await tester.type(fieldLabelled('Weight after (kg)'), '69.004');
      await tester.type(fieldLabelled('Fluid drunk (mL)'), '500');
      await tester.pumpAndSettle();
      await tester.tapOn(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);
      expect(
        find.text('Use at most 2 digits after the point'),
        findsNWidgets(2),
      );
      expect(await tester.runAsync(h.repo.sweatTests), isEmpty);
    });

    testWidgets('a plausible sweat test is saved and shown', (tester) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Profile'));
      expect(
        find.text('No sweat test yet. FuelCue is guessing from the heat.'),
        findsOneWidget,
      );
      await tester.tapOn(find.widgetWithText(FilledButton, 'Run a sweat test'));

      FilledButton save() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save'),
      );
      expect(save().onPressed, isNull);

      await tester.type(fieldLabelled('Weight before (kg)'), '68.0');
      await tester.type(fieldLabelled('Weight after (kg)'), '67.4');
      await tester.type(fieldLabelled('Fluid drunk (mL)'), '500');
      await tester.pumpAndSettle();
      // 0.6 kg lost + 0.5 L drunk over one hour = 1.10 L/h.
      expect(
        find.textContaining('Your sweat rate: 1.10 L per hour'),
        findsOneWidget,
      );
      expect(save().onPressed, isNotNull);

      await tester.tapOn(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);
      final tests = (await tester.runAsync(h.repo.sweatTests))!;
      expect(tests.single.rateLPerH, closeTo(1.1, 0.001));
      expect(find.text('1.10 L/h'), findsOneWidget);
    });

    testWidgets('a weighing slip cannot become a drinking target', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text('Profile'));
      await tester.tapOn(find.widgetWithText(FilledButton, 'Run a sweat test'));
      await tester.type(fieldLabelled('Weight before (kg)'), '68');
      await tester.type(fieldLabelled('Weight after (kg)'), '62');
      await tester.type(fieldLabelled('Fluid drunk (mL)'), '500');
      await tester.pumpAndSettle();
      expect(find.textContaining('does not look right'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
            .onPressed,
        isNull,
      );
      expect(await tester.runAsync(h.repo.sweatTests), isEmpty);
    });

    testWidgets('90 g per hour stays locked until it has been earned', (
      tester,
    ) async {
      await pumpFuelCue(tester);
      await tester.tapOn(find.text('Profile'));
      expect(
        find.text(
          'Unlocks after three rides at 60 g per hour with no stomach trouble.',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );
    });

    testWidgets('logging today\'s weight updates the profile and the trend', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      await tester.tapOn(find.text("Log today's weight"));
      await tester.type(fieldLabelled('Body weight (kg)'), '67.2');
      await tester.tapOn(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);
      expect((await tester.runAsync(h.repo.profile))!.weightKg, 67.2);
      expect(find.text('67.2 kg'), findsOneWidget);
    });
  });

  group('pre-ride brief', () {
    const banana = 'Banana (lakatan or latundan)';

    testWidgets('with no food chosen, the Pack card names food to bring, not '
        'grams', (tester) async {
      await pumpFuelCue(tester);
      await planWithFood(tester);
      expect(find.byType(BriefScreen), findsOneWidget);
      // [BLUEPRINT] "what to pack (\"2 bottles, 3 bananas, ...\")"
      expect(find.text('2 bananas'), findsOneWidget);
      // Philippine English leaves a Filipino food's name as it is.
      expect(find.text('2 suman'), findsOneWidget);
      expect(
        find.textContaining("this is FuelCue's suggestion"),
        findsOneWidget,
      );
      expect(find.textContaining('g of carbs to eat in total'), findsNothing);
      // The schedule's eat cues name the same foods.
      await tester.tapOn(find.text('What the ride will tell you'));
      expect(
        find.textContaining(RegExp(r'about \d+ g of carbs')),
        findsNothing,
      );
      expect(find.textContaining('suman'), findsWidgets);
    });

    testWidgets('food the rider packed is listed back, with what more to '
        'bring in the same food', (tester) async {
      await pumpFuelCue(tester);
      await planWithFood(tester, packed: {banana: 2});
      expect(find.text('2 bananas'), findsOneWidget);
      expect(
        find.text('Not quite enough for this plan. Also bring 3 bananas.'),
        findsOneWidget,
      );
      expect(find.textContaining(' g more'), findsNothing);
      // The ride counts on the bananas the brief said to bring: once the
      // two packed are eaten, the cues still name bananas, not grams.
      await tester.tapOn(find.text('What the ride will tell you'));
      expect(
        find.textContaining(RegExp(r'about \d+ g of carbs')),
        findsNothing,
      );
    });

    testWidgets('only a drink packed: the brief adds food and the cues name '
        'it', (tester) async {
      await pumpFuelCue(tester);
      await planWithFood(tester, packed: {'Sports drink': 1});
      expect(
        find.textContaining('Not quite enough for this plan. Also bring '),
        findsOneWidget,
      );
      await tester.tapOn(find.text('What the ride will tell you'));
      expect(
        find.textContaining(RegExp(r'about \d+ g of carbs')),
        findsNothing,
      );
      expect(find.textContaining('banana'), findsWidgets);
    });

    testWidgets('enough packed: the brief says it covers the plan', (
      tester,
    ) async {
      await pumpFuelCue(tester);
      await planWithFood(tester, packed: {banana: 6, 'Dried mango': 1});
      expect(find.text('6 bananas'), findsOneWidget);
      expect(find.text('one small pack of dried mango (30 g)'), findsOneWidget);
      expect(find.text('That covers the plan.'), findsOneWidget);
    });

    testWidgets('in Tagalog the packing list is in Tagalog', (tester) async {
      await pumpFuelCue(tester, language: 'tl');
      await tester.tapOn(find.widgetWithText(FilledButton, 'Magplano ng ride'));
      await tester.type(fieldLabelled('Layo (km)'), '60');
      await tester.type(fieldLabelled('Ahon (m)'), '300');
      await tester.type(fieldLabelled('Oras'), '3');
      await tester.type(fieldLabelled('Minuto'), '0');
      await tester.tapOn(
        find.widgetWithText(FilledButton, 'Tingnan ang plano ko'),
      );
      await settle(tester);
      expect(find.text('2 saging'), findsOneWidget);
      expect(find.text('2 suman'), findsOneWidget);
    });

    testWidgets('a measured sweat rate is shown as a number with its test', (
      tester,
    ) async {
      await pumpFuelCue(
        tester,
        seed: (db) => Repository(db).addSweatTest(
          const SweatTest(
            weightBeforeKg: 70,
            weightAfterKg: 69.2,
            fluidDrunkMl: 500,
            duration: Duration(hours: 1),
            heatIndexC: 34,
          ),
        ),
      );
      await planWithFood(tester);
      expect(
        find.textContaining(
          RegExp(
            r'^About 1\.\d L of sweat an hour in this heat, from your sweat '
            r'test on .+ at a heat index of 34 °C\.$',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('Estimate. A sweat test makes it yours.'), findsNothing);
    });
  });

  group('planner helpers', () {
    testWidgets('a GPX import fills in distance and climbing', (tester) async {
      final h = await pumpFuelCue(tester);
      h.gpx = GpxRoute(
        name: 'Sierra Madre',
        distanceKm: 84.26,
        climbM: 1432.4,
        pointCount: 4000,
        profile: RouteProfile(const [
          RoutePoint(0, 20),
          RoutePoint(40, 600),
          RoutePoint(84.26, 30),
        ]),
      );
      await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
      await tester.tapOn(find.text('Import a GPX file'));
      await settle(tester);
      String field(String label) =>
          tester.widget<TextFormField>(fieldLabelled(label)).controller!.text;
      expect(field('Distance (km)'), '84.3');
      // [BLUEPRINT] Accuracy: climbing from GPS altitude is "rounded to
      // 10 m", in the note and in the field.
      expect(field('Climbing (m)'), '1430');
      expect(field('Ride name'), 'Sierra Madre');
      expect(find.text('84.3 km with 1430 m of climbing'), findsOneWidget);
    });

    testWidgets('a route longer than a plan can be is planned at the most, '
        'and the planner says so', (tester) async {
      final h = await pumpFuelCue(tester);
      h.gpx = GpxRoute(
        name: 'Manila-Baguio-Manila 650',
        distanceKm: 650.4,
        climbM: 3200,
        pointCount: 9000,
        profile: RouteProfile(const [RoutePoint(0, 10), RoutePoint(650.4, 12)]),
      );
      await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
      await tester.tapOn(find.text('Import a GPX file'));
      await settle(tester);
      expect(
        tester
            .widget<TextFormField>(fieldLabelled('Distance (km)'))
            .controller!
            .text,
        '600',
      );
      expect(
        find.text(
          '600 km with 3200 m of climbing '
          'FuelCue plans rides up to 600 km, so this plan uses 600 km.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a file that is not GPX says so and changes nothing', (
      tester,
    ) async {
      final h = await pumpFuelCue(tester);
      h.gpxError = GpxException('not gpx');
      await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
      await tester.tapOn(find.text('Import a GPX file'));
      await settle(tester);
      expect(
        find.text('FuelCue could not read that GPX file.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'the forecast is asked for a rounded place, never the exact one',
      (tester) async {
        final h = await pumpFuelCue(tester);
        h.place = (latitude: 14.554729, longitude: 121.024445);
        await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
        await tester.tapOn(find.text('Check the forecast'));
        await settle(tester);
        final sent = h.weatherRequests.single;
        expect(sent.queryParameters['latitude'], '14.6');
        expect(sent.queryParameters['longitude'], '121.0');
        expect(sent.toString(), isNot(contains('14.55')));
        // The fake server answered 503: the planner carries on without it.
        expect(
          find.text(
            'No forecast right now. The plan will assume a normal warm day.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('with no location, nothing is sent at all', (tester) async {
      final h = await pumpFuelCue(tester);
      h.place = null;
      await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
      await tester.tapOn(find.text('Check the forecast'));
      await settle(tester);
      expect(h.weatherRequests, isEmpty);
      expect(
        find.textContaining('FuelCue could not get your location.'),
        findsOneWidget,
      );
    });

    testWidgets('a danger-heat ride is warned about before it starts', (
      tester,
    ) async {
      await pumpFuelCue(tester);
      await tester.tapOn(find.widgetWithText(FilledButton, 'Plan a ride'));
      await tester.type(fieldLabelled('Distance (km)'), '50');
      await tester.type(fieldLabelled('Heat index (°C), if you know it'), '44');
      await tester.tapOn(find.widgetWithText(FilledButton, 'See my plan'));
      expect(find.byType(BriefScreen), findsOneWidget);
      expect(
        find.textContaining('It will be dangerously hot.'),
        findsOneWidget,
      );
    });
  });
}
