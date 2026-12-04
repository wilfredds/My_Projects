import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:fuelcue/l10n/app_localizations.dart';
import 'package:fuelcue/ride/cue_text.dart';
import 'package:fuelcue/ride/ride_io.dart';

import '../support/fakes.dart';

const _banana = 'f00d0000-0000-4000-8000-000000000001';

/// Every cue the engine issues on a long, hot, badly-behaved ride.
List<Cue> everyCue() {
  final cues = <Cue>[];
  for (final answer in [CueResponse.done, CueResponse.skip, null]) {
    final engine = RideEngine(
      RidePlanner.plan(
        const PlanInput(
          riderMassKg: 68,
          distanceKm: 120,
          climbM: 900,
          plannedDuration: Duration(hours: 6),
          intensity: Intensity.hard,
          bottles: 1,
          bottleMl: 500,
          packed: [PackedFood(id: _banana, carbsPerPortionG: 23, quantity: 30)],
          heat: [
            HeatPoint(Duration.zero, 31),
            HeatPoint(Duration(hours: 2), 43),
            HeatPoint(Duration(hours: 4), 53),
          ],
        ),
      ).setup,
    );
    for (var s = 5; s <= 6 * 3600; s += 5) {
      final events = engine.tick(
        RideTick(wall: Duration(seconds: s), speedMps: 6, grade: 0),
      );
      for (final event in events) {
        if (event is CueIssued) {
          cues.add(event.cue);
          if (answer != null) engine.respond(event.cue.id, answer);
        }
      }
      if (s == 3600) cues.addAll(engine.reportSymptom().whereType<CueIssued>().map((e) => e.cue));
    }
  }
  return cues;
}

void main() {
  final en = lookupL10n(const Locale('en'));
  final tl = lookupL10n(const Locale('tl'));

  test('English and Tagalog define exactly the same messages', () {
    Map<String, Object?> load(String name) =>
        (jsonDecode(File('lib/l10n/$name').readAsStringSync()) as Map)
            .cast<String, Object?>();
    final english = load('app_en.arb');
    final tagalog = load('app_tl.arb');
    Set<String> keys(Map<String, Object?> arb) =>
        arb.keys.where((k) => !k.startsWith('@')).toSet();
    expect(keys(tagalog), keys(english));

    final placeholder = RegExp(r'\{(\w+)(?:\}|,\s*plural)');
    for (final key in keys(english)) {
      Set<String> names(Map<String, Object?> arb) => placeholder
          .allMatches(arb[key]! as String)
          .map((m) => m.group(1)!)
          .toSet();
      expect((tagalog[key]! as String).trim(), isNotEmpty, reason: key);
      // A plural's inner branches repeat the variable, so compare as sets.
      expect(
        names(tagalog).difference({'other'}),
        names(english).difference({'other'}),
        reason: 'placeholders of "$key"',
      );
    }
  });

  test('every kind of cue has a title and a sentence in both languages', () {
    final cues = everyCue();
    final kinds = cues.map((c) => c.kind).toSet();
    expect(
      kinds,
      containsAll([
        CueKind.drink,
        CueKind.eat,
        CueKind.heatWarning,
        CueKind.coolDown,
        CueKind.refill,
      ]),
    );
    for (final l10n in [en, tl]) {
      final text = CueText(
        l10n,
        foods: const {_banana: FoodWords('banana', '1 medium')},
      );
      for (final cue in cues) {
        expect(text.title(cue), isNotEmpty);
        final sentence = text.sentence(cue);
        expect(sentence, isNotEmpty);
        expect(sentence, isNot(contains('{')), reason: sentence);
        expect(sentence, isNot(contains('null')), reason: sentence);
      }
    }
  });

  test('a cue names the packed food in portions, not grams', () {
    final text = CueText(
      en,
      foods: const {_banana: FoodWords('banana', '1 medium')},
    );
    FoodSuggestion banana(double portions) => FoodSuggestion(
      foodId: _banana,
      portions: portions,
      carbsG: 23 * portions,
      sodiumMg: 0,
    );
    expect(text.what(carbsG: 11.5, food: banana(0.5)), 'half a banana');
    expect(text.what(carbsG: 23, food: banana(1)), 'one banana');
    expect(
      text.what(carbsG: 34.5, food: banana(1.5)),
      'one and a half bananas',
    );
    expect(text.what(carbsG: 46, food: banana(2)), '2 bananas');
    expect(text.what(carbsG: 57.5, food: banana(2.5)), '2 and a half bananas');
    expect(text.what(carbsG: 20), 'about 20 g of carbs');
  });

  group('a portion that is not one of the food says what it is', () {
    // The engine counts portions as the Baon list defines them: one portion
    // of puto is two small pieces. "One puto" would be half the carbs.
    String say(L10n l10n, String name, String portion, double portions) =>
        CueText(l10n).amount(portions, FoodWords(name, portion));

    test('in English', () {
      expect(say(en, 'puto', '2 small pieces', 1), '2 small pieces of puto');
      expect(say(en, 'puto', '2 small pieces', 0.5), 'one small piece of puto');
      expect(say(en, 'puto', '2 small pieces', 1.5), '3 small pieces of puto');
      expect(
        say(en, 'dried mango', '1 small pack (30 g)', 1),
        'one small pack of dried mango (30 g)',
      );
      expect(
        say(en, 'dried mango', '1 small pack (30 g)', 2),
        '2 small packs of dried mango',
      );
      expect(
        say(en, 'dried mango', '1 small pack (30 g)', 0.5),
        'half a small pack of dried mango',
      );
      expect(
        say(en, 'plain crackers', '1 pack (3 crackers)', 1),
        'one pack of plain crackers (3 crackers)',
      );
      expect(
        say(en, 'cooked rice', '1 cup', 1.5),
        'one and a half cups of cooked rice',
      );
      expect(
        say(en, 'banana cue', '1 stick (2 pieces)', 1),
        'one stick of banana cue (2 pieces)',
      );
      expect(say(en, 'energy gel', '1 sachet', 0.5), 'half a sachet of energy gel');
      // One of the food itself: just the food, with English plurals and
      // articles right.
      expect(say(en, 'suman', '1 piece', 1), 'one suman');
      expect(say(en, 'boiled kamote', '1 medium', 2), '2 boiled kamote');
      expect(
        say(en, 'peanut butter sandwich', '1 sandwich', 2),
        '2 peanut butter sandwiches',
      );
      expect(say(en, 'cereal bar', '1 bar', 3), '3 cereal bars');
      expect(say(en, 'apple', '1 piece', 0.5), 'half an apple');
      // A rider's own food with a label the app cannot read.
      expect(
        say(en, 'trail mix', 'a handful', 1),
        'one serving of trail mix (a handful)',
      );
      expect(say(en, 'trail mix', '100 g', 2), '200 g of trail mix');
      expect(say(en, 'turon', '', 2), '2 turon');
    });

    test('Filipino food names stay as they are in English', () {
      // Philippine English says "2 suman", not "2 sumans".
      expect(say(en, 'suman', '1 piece', 2), '2 suman');
      expect(say(en, 'pandesal', '1 piece', 3), '3 pandesal');
      expect(say(en, 'turon', '1 piece', 1.5), 'one and a half turon');
      expect(say(en, 'hopia', '1 piece', 2.5), '2 and a half hopia');
      expect(say(en, 'puto', '', 2), '2 puto');
      // English names still take their plural.
      expect(say(en, 'banana', '1 medium', 2), '2 bananas');
      expect(
        say(en, 'boiled saba banana', '1 piece', 2),
        '2 boiled saba bananas',
      );
      expect(say(en, 'apple', '1 piece', 2), '2 apples');
    });

    test('a portion in grams or millilitres is said as a number', () {
      // The engine counts in half portions, so a rider's own "25 g" food
      // is often asked for at 12.5 g: never "12 and a half g".
      expect(say(en, 'trail mix', '25 g', 0.5), '12.5 g of trail mix');
      expect(say(en, 'trail mix', '25 g', 1.5), '37.5 g of trail mix');
      expect(say(en, 'trail mix', '25 g', 1), '25 g of trail mix');
      expect(say(en, 'trail mix', '25 g', 2), '50 g of trail mix');
      expect(say(en, 'honey', '15 g', 0.5), '7.5 g of honey');
      expect(
        say(en, 'chocolate milk', '250 mL', 0.5),
        '125 mL of chocolate milk',
      );
      expect(say(tl, 'trail mix', '25 g', 0.5), '12.5 g ng trail mix');
      expect(say(tl, 'trail mix', '25 g', 2.5), '62.5 g ng trail mix');
      // A bar that weighs 25 g is still counted in bars.
      expect(say(en, 'nut bar', '1 bar (25 g)', 0.5), 'half a nut bar');
    });

    test('in Tagalog', () {
      expect(say(tl, 'puto', '2 maliit na piraso', 1), '2 maliit na piraso ng puto');
      expect(
        say(tl, 'puto', '2 maliit na piraso', 0.5),
        'isang maliit na piraso ng puto',
      );
      expect(
        say(tl, 'pinatuyong mangga', '1 maliit na pakete (30 g)', 1),
        'isang maliit na pakete ng pinatuyong mangga (30 g)',
      );
      expect(say(tl, 'kanin', '1 tasa', 0.5), 'kalahating tasa ng kanin');
      expect(say(tl, 'saging', '1 katamtaman', 1), 'isang saging');
      expect(say(tl, 'saging', '1 katamtaman', 1.5), "isa't kalahating saging");
      expect(say(tl, 'saging', '1 katamtaman', 3), '3 saging');
      expect(say(tl, 'suman', '1 piraso', 2.5), '2 at kalahating suman');
    });

    test('in a whole cue', () {
      const puto = 'f00d0000-0000-4000-8000-000000000006';
      final text = CueText(
        en,
        foods: const {puto: FoodWords('puto', '2 small pieces')},
      );
      final cue = Cue(
        id: 'c1',
        slotId: 'c1',
        presentation: 1,
        kind: CueKind.eat,
        priority: CuePriority.eat,
        rideClock: const Duration(minutes: 40),
        wall: const Duration(minutes: 40),
        carbsG: 24,
        food: const FoodSuggestion(
          foodId: puto,
          portions: 1,
          carbsG: 24,
          sodiumMg: 60,
        ),
        eatReason: EatReason.scheduled,
      );
      expect(text.sentence(cue), 'Eat now: 2 small pieces of puto.');
    });
  });

  group('big sips', () {
    Cue drink(CueKind kind, int sips) => Cue(
      id: 'c1',
      slotId: 'c1',
      presentation: 1,
      kind: kind,
      priority: CuePriority.drink,
      rideClock: const Duration(minutes: 15),
      wall: const Duration(minutes: 15),
      fluidMl: 50.0 * sips,
      sips: sips,
      carbsG: 20,
    );
    String drinkUp(L10n l10n, int sips) => CueText(
      l10n,
    ).catchUp(CatchUpItem(CatchUpKind.drink, fluidMl: 50.0 * sips, sips: sips));

    // Intl's Tagalog plural rule calls 2, 3, 5 and 7 "one" as well, so
    // each count is checked in both languages.
    for (final sips in [1, 2, 3, 4, 5, 7]) {
      test('$sips in English and Tagalog', () {
        final one = sips == 1;
        final enSips = one ? '1 big sip' : '$sips big sips';
        final tlSips = one ? '1 malaking lagok' : '$sips malalaking lagok';
        expect(
          CueText(en).sentence(drink(CueKind.drink, sips)),
          'Sip check. $enSips.',
        );
        expect(
          CueText(tl).sentence(drink(CueKind.drink, sips)),
          'Inom muna. $tlSips.',
        );
        expect(
          CueText(en).sentence(drink(CueKind.drinkAndEat, sips)),
          startsWith('Drink and eat. $enSips, then '),
        );
        expect(
          CueText(tl).sentence(drink(CueKind.drinkAndEat, sips)),
          startsWith('Inom at kain. $tlSips, tapos '),
        );
        expect(drinkUp(en, sips), 'Drink ${50 * sips} mL, about $enSips');
        expect(drinkUp(tl, sips), 'Uminom ng ${50 * sips} mL, mga $tlSips');
      });
    }
  });

  test('a food the app has no name for falls back to grams', () {
    final text = CueText(en);
    expect(
      text.what(
        carbsG: 23,
        food: const FoodSuggestion(
          foodId: 'unknown',
          portions: 1,
          carbsG: 23,
          sodiumMg: 0,
        ),
      ),
      'about 23 g of carbs',
    );
  });

  test('a returning cue says it is a reminder', () {
    final setup = testSetup(confirmation: CueConfirmation.tapRequired);
    final engine = RideEngine(setup);
    final firsts = <String, Cue>{};
    Cue? first;
    Cue? again;
    for (var s = 5; s <= 2 * 3600 && again == null; s += 5) {
      for (final e in engine.tick(
        RideTick(wall: Duration(seconds: s), speedMps: 6, grade: 0),
      )) {
        if (e is! CueIssued) continue;
        final cue = e.cue;
        if (cue.presentation > 1) {
          // The engine only keeps the slot when the same instruction comes
          // back on its own; one folded into a bigger cue is a new cue.
          first = firsts[cue.slotId];
          again = cue;
        } else if (cue.kind == CueKind.drink) {
          firsts[cue.slotId] = cue;
          engine.respond(cue.id, CueResponse.later);
        } else {
          engine.respond(cue.id, CueResponse.done);
        }
      }
    }
    expect(again, isNotNull);
    expect(first, isNotNull);
    final text = CueText(en);
    expect(text.sentence(first!), isNot(startsWith('Reminder')));
    expect(text.sentence(again!), startsWith('Reminder'));
    expect(CueText(tl).sentence(again), isNot(CueText(tl).sentence(first)));
  });

  test('short names drop the bracketed detail', () {
    expect(CueText.shortName('Banana (lakatan or latundan)'), 'banana');
    expect(CueText.shortName('  Suman  '), 'suman');
  });

  test('each kind of cue has its own vibration', () {
    final cues = everyCue();
    Cue of(CueKind kind) => cues.firstWhere((c) => c.kind == kind);
    final drink = vibrationPattern(of(CueKind.drink));
    final eat = vibrationPattern(of(CueKind.eat));
    final heat = vibrationPattern(of(CueKind.heatWarning));
    // Buzzes are the odd positions: wait, buzz, wait, buzz...
    int buzzes(List<int> p) => p.length ~/ 2;
    expect(buzzes(drink), 2, reason: 'two short for drink');
    expect(buzzes(eat), 3, reason: 'three short for eat');
    expect(buzzes(heat), 1, reason: 'one long for a warning');
    expect(heat[1], greaterThan(drink[1] * 3));
  });
}
