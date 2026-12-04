import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/app/app.dart';
import 'package:fuelcue/features/onboarding/onboarding_screen.dart';
import 'package:fuelcue/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

void main() {
  testWidgets('a new rider must accept both statements before continuing', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester, withProfile: false);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Not medical advice'), findsOneWidget);
    expect(find.text('What FuelCue keeps, and why'), findsOneWidget);

    FilledButton next() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continue'),
    );
    expect(next().onPressed, isNull);
    await tester.tapOn(find.text('I am 18 or older'));
    expect(next().onPressed, isNull, reason: 'one box is not consent');
    await tester.tapOn(
      find.text('I understand, and I agree to FuelCue keeping this data'),
    );
    expect(next().onPressed, isNotNull);
    expect(await tester.runAsync(h.repo.profile), isNull);
  });

  testWidgets('onboarding stores the profile with the consent it was given', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester, withProfile: false);
    await tester.tapOn(find.text('I am 18 or older'));
    await tester.tapOn(
      find.text('I understand, and I agree to FuelCue keeping this data'),
    );
    await tester.tapOn(find.widgetWithText(FilledButton, 'Continue'));
    expect(find.text('About you'), findsOneWidget);

    // Nothing typed: nothing saved.
    await tester.tapOn(
      find.widgetWithText(FilledButton, 'Start using FuelCue'),
    );
    expect(find.text('Required'), findsNWidgets(2));
    expect(await tester.runAsync(h.repo.profile), isNull);

    // Someone under 18 cannot get past the birth year.
    await tester.type(fieldLabelled('Body weight (kg)'), '68,5');
    await tester.type(
      fieldLabelled('Birth year'),
      '${DateTime.now().year - 15}',
    );
    await tester.tapOn(
      find.widgetWithText(FilledButton, 'Start using FuelCue'),
    );
    expect(await tester.runAsync(h.repo.profile), isNull);
    expect(find.byType(OnboardingScreen), findsOneWidget);

    await tester.type(fieldLabelled('Birth year'), '2003');
    await tester.tapOn(find.text('I ride long regularly'));
    await tester.tapOn(
      find.widgetWithText(FilledButton, 'Start using FuelCue'),
    );
    await tester.pumpAndSettle();

    final profile = (await tester.runAsync(h.repo.profile))!;
    expect(profile.weightKg, 68.5, reason: 'a comma is a decimal point too');
    expect(profile.birthYear, 2003);
    expect(profile.experienceLevel, 'intermediate');
    expect(profile.language, 'en');
    expect(profile.consentVersion, consentVersion);
    expect(profile.consentedAt, isNotNull);
    expect(profile.routeBackup, isFalse);
    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.text('Plan a ride'), findsOneWidget);
  });

  testWidgets('choosing Tagalog on the first screen changes it at once', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester, withProfile: false);
    await tester.tapOn(find.text('Tagalog'));
    expect(find.text('Not medical advice'), findsNothing);
    expect(find.text('Hindi ito payong medikal'), findsOneWidget);

    await tester.tapOn(find.byType(CheckboxListTile).at(0));
    await tester.tapOn(find.byType(CheckboxListTile).at(1));
    await tester.tapOn(find.byType(FilledButton));
    await tester.type(find.byType(TextFormField).at(0), '70');
    await tester.type(find.byType(TextFormField).at(1), '2001');
    await tester.tapOn(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect((await tester.runAsync(h.repo.profile))!.language, 'tl');
    expect(find.byType(HomeShell), findsOneWidget);
  });

  testWidgets('the consent step lists everything FuelCue keeps', (
    tester,
  ) async {
    await pumpFuelCue(tester, withProfile: false);
    // The next step asks for the birth year, and Profile for a maximum heart
    // rate: both are named, with why, before the rider agrees.
    expect(
      find.text('Your birth year, only to check that you are 18 or older.'),
      findsOneWidget,
    );
    expect(find.textContaining('your maximum heart rate'), findsOneWidget);
    expect(consentVersion, greaterThan(1), reason: 'the wording changed');

    await tester.tapOn(find.text('I am 18 or older'));
    await tester.tapOn(
      find.text('I understand, and I agree to FuelCue keeping this data'),
    );
    await tester.tapOn(find.widgetWithText(FilledButton, 'Continue'));
    expect(
      find.text('Only used to check that you are 18 or older.'),
      findsOneWidget,
    );
  });

  testWidgets('Back on "About you" returns to the consent step, not out of '
      'the app', (tester) async {
    final platformCalls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call.method);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await pumpFuelCue(tester, withProfile: false);
    await tester.tapOn(find.text('I am 18 or older'));
    await tester.tapOn(
      find.text('I understand, and I agree to FuelCue keeping this data'),
    );
    await tester.tapOn(find.widgetWithText(FilledButton, 'Continue'));
    await tester.type(fieldLabelled('Body weight (kg)'), '68');
    expect(find.text('About you'), findsOneWidget);

    // The phone's own Back gesture, not the app bar's arrow.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(platformCalls, isNot(contains('SystemNavigator.pop')));
    expect(find.text('Before you ride'), findsOneWidget);
    expect(find.text('About you'), findsNothing);

    // Forward again: what was typed is still there.
    await tester.tapOn(find.widgetWithText(FilledButton, 'Continue'));
    expect(
      tester
          .widget<TextFormField>(fieldLabelled('Body weight (kg)'))
          .controller!
          .text,
      '68',
    );

    // On the first step, Back leaves the app as usual.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(platformCalls, contains('SystemNavigator.pop'));
  });

  testWidgets('a rider who agreed to an older text is asked again, once', (
    tester,
  ) async {
    final h = await pumpFuelCue(tester, consent: consentVersion - 1);
    expect(find.byType(HomeShell), findsNothing);
    expect(
      find.text(
        'FuelCue now tells you more about what it keeps. Please read it '
        'again and agree to carry on.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Your birth year, only to check that you are 18 or older.'),
      findsOneWidget,
    );
    FilledButton next() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continue'),
    );
    await tester.tapOn(find.text('I am 18 or older'));
    expect(next().onPressed, isNull);
    await tester.tapOn(
      find.text('I understand, and I agree to FuelCue keeping this data'),
    );
    await tester.tapOn(find.widgetWithText(FilledButton, 'Continue'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    final profile = (await tester.runAsync(h.repo.profile))!;
    expect(profile.consentVersion, consentVersion);
    expect(profile.weightKg, 68, reason: 'nothing else is asked again');
    expect(find.byType(HomeShell), findsOneWidget);
  });

  // The rider already has a profile here, and its language is what the app
  // speaks, so the toggle must change that, not only the first-run choice.
  for (final (from, to) in [('en', 'tl'), ('tl', 'en')]) {
    testWidgets('the language toggle works when consent is asked again '
        '($from to $to)', (tester) async {
      final h = await pumpFuelCue(
        tester,
        language: from,
        consent: consentVersion - 1,
      );
      final before = lookupL10n(Locale(from));
      final after = lookupL10n(Locale(to));
      expect(find.text(before.consentRenewIntro), findsOneWidget);
      expect(find.text(before.disclaimerTitle), findsOneWidget);

      await tester.tapOn(
        find.text(to == 'tl' ? after.languageTagalog : after.languageEnglish),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text(before.disclaimerTitle), findsNothing);
      expect(find.text(after.disclaimerTitle), findsOneWidget);
      expect(find.text(after.consentRenewIntro), findsOneWidget);
      expect(find.text(after.privacyBirthYear), findsOneWidget);
      final selected = tester
          .widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>))
          .selected;
      expect(selected, {to});

      // Agreeing in the new language keeps it.
      await tester.tapOn(find.text(after.consentAdult));
      await tester.tapOn(find.text(after.consentAgree));
      await tester.tapOn(
        find.widgetWithText(FilledButton, after.actionContinue),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final profile = (await tester.runAsync(h.repo.profile))!;
      expect(profile.consentVersion, consentVersion);
      expect(profile.language, to);
      expect(find.byType(HomeShell), findsOneWidget);
      expect(
        Localizations.localeOf(tester.element(find.byType(HomeShell))),
        Locale(to),
      );
    });
  }
}
