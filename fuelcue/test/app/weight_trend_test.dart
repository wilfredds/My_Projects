import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/app/providers.dart';
import 'package:fuelcue/data/repository.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

/// 06:00 on 10 March in Manila, which is still 9 March in UTC. Far from
/// any day the tests run on, so nothing passes by reading the real clock.
final DateTime _morningInManila = DateTime.utc(2026, 3, 9, 22);

/// Manila is UTC+8 all year.
Duration _manila(DateTime _) => const Duration(hours: 8);

/// Lets the database's streams deliver, then the screen redraw.
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('a morning weigh-in in Manila counts for today, and the seven days '
      'end today', () async {
    final (db, _) = await openTestRepository();
    final repo = Repository(
      db,
      now: () => _morningInManila,
      utcOffset: _manila,
    );
    expect(repo.localDay(), DateTime.utc(2026, 3, 10));

    await repo.createProfile(
      weightKg: 70,
      birthYear: 2003,
      experienceLevel: 'beginner',
      language: 'en',
      consentVersion: 1,
    );
    // 4 March is the seventh day of the window; 3 March the eighth.
    await repo.logWeight(DateTime.utc(2026, 3, 4, 1), 72);
    await repo.logWeight(DateTime.utc(2026, 3, 3, 1), 90);

    final entries = await repo.watchWeights().first;
    expect(entries.first.day, DateTime.utc(2026, 3, 10));
    expect(repo.weightAverage(entries), 71);

    // The same rider, with only this morning's reading.
    expect(repo.weightAverage([entries.first]), 70);
  });

  testWidgets('the Home card shows this morning\'s weight straight away', (
    tester,
  ) async {
    final h = await pumpFuelCue(
      tester,
      overrides: [
        repositoryProvider.overrideWith(
          (ref) => Repository(
            ref.watch(databaseProvider),
            now: () => _morningInManila,
            utcOffset: _manila,
          ),
        ),
      ],
      seed: (db) async {
        // Only the two older readings: onboarding's was for the real today.
        await db.delete(db.weightLogs).go();
        final manila = Repository(
          db,
          now: () => _morningInManila,
          utcOffset: _manila,
        );
        await manila.logWeight(DateTime.utc(2026, 3, 4, 1), 72);
        await manila.logWeight(DateTime.utc(2026, 3, 3, 1), 90);
      },
    );
    await settle(tester);
    expect(find.text('72.0 kg'), findsOneWidget);

    await tester.tapOn(find.text("Log today's weight"));
    await tester.type(fieldLabelled('Body weight (kg)'), '70');
    await tester.tapOn(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);

    final stored = await tester.runAsync(
      () => h.db.select(h.db.weightLogs).get(),
    );
    expect(
      stored!.map((w) => w.loggedOn),
      containsAll(['2026-03-10', '2026-03-04', '2026-03-03']),
    );
    expect(find.text('71.0 kg'), findsOneWidget);
  });
}
