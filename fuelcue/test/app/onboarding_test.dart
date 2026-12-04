import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/app/app.dart';
import 'package:fuelcue/features/onboarding/onboarding_screen.dart';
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
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start using FuelCue'));
    expect(find.text('Required'), findsNWidgets(2));
    expect(await tester.runAsync(h.repo.profile), isNull);

    // Someone under 18 cannot get past the birth year.
    await tester.type(fieldLabelled('Body weight (kg)'), '68,5');
    await tester.type(
      fieldLabelled('Birth year'),
      '${DateTime.now().year - 15}',
    );
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start using FuelCue'));
    expect(await tester.runAsync(h.repo.profile), isNull);
    expect(find.byType(OnboardingScreen), findsOneWidget);

    await tester.type(fieldLabelled('Birth year'), '2003');
    await tester.tapOn(find.text('I ride long regularly'));
    await tester.tapOn(find.widgetWithText(FilledButton, 'Start using FuelCue'));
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
}
