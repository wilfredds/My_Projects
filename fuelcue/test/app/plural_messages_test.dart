import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/l10n/app_localizations.dart';

/// Every message that takes a plural count, called with [count].
///
/// Intl picks a plural branch by the locale's rule, not by the number alone.
/// Tagalog's rule (intl's `_ceb_rule`) calls 1, 2, 3, 5, 7, 8, 10, 11 and
/// most other numbers "one", so an `=1{...}` branch with a literal 1 in it
/// is shown for 2 as well. These calls catch any message that would show
/// the wrong number.
Map<String, String> pluralMessages(L10n l10n, int count) => {
  'fieldDecimals': l10n.fieldDecimals(count),
  'homeStreak': l10n.homeStreak(count),
  'briefPackBottles': l10n.briefPackBottles(count, '750'),
  'briefPackElectrolytes': l10n.briefPackElectrolytes(count),
  'briefWarnEarlierStart': l10n.briefWarnEarlierStart(count, '30'),
  'settingsSyncHeldBack': l10n.settingsSyncHeldBack(count),
};

void main() {
  test('every plural message in the ARB files is checked here', () {
    final arb = jsonDecode(
      File('lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, Object?>;
    final plurals = {
      for (final entry in arb.entries)
        if (entry.value is String &&
            RegExp(r'\{\w+, plural,').hasMatch(entry.value! as String))
          entry.key,
    };
    expect(
      pluralMessages(lookupL10n(const Locale('en')), 1).keys.toSet(),
      plurals,
    );
  });

  for (final language in ['en', 'tl']) {
    test('$language plural messages show the number they were given', () {
      final l10n = lookupL10n(Locale(language));
      for (var count = 1; count <= 120; count++) {
        pluralMessages(l10n, count).forEach((key, text) {
          expect(
            RegExp('(^|[^0-9])$count([^0-9]|\$)').hasMatch(text),
            isTrue,
            reason: '$language $key($count) was "$text"',
          );
        });
      }
    });
  }

  test('Tagalog says two decimals when two are allowed', () {
    final tl = lookupL10n(const Locale('tl'));
    expect(tl.fieldDecimals(2), contains('2'));
    expect(tl.fieldDecimals(2), isNot(contains('1')));
    expect(tl.fieldDecimals(1), contains('1'));
  });

  test('no bottles is still said in words', () {
    expect(
      lookupL10n(const Locale('en')).briefPackBottles(0, '0'),
      startsWith('No bottles'),
    );
    expect(
      lookupL10n(const Locale('tl')).briefPackBottles(0, '0'),
      startsWith('Walang bote'),
    );
  });
}
