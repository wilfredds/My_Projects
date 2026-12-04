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
      final text = CueText(l10n, foodNames: const {_banana: 'banana'});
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
    final text = CueText(en, foodNames: const {_banana: 'banana'});
    FoodSuggestion banana(double portions) => FoodSuggestion(
      foodId: _banana,
      portions: portions,
      carbsG: 23 * portions,
      sodiumMg: 0,
    );
    expect(text.what(carbsG: 11.5, food: banana(0.5)), 'half a banana');
    expect(text.what(carbsG: 23, food: banana(1)), 'one banana');
    expect(text.what(carbsG: 34.5, food: banana(1.5)), 'one and a half banana');
    expect(text.what(carbsG: 46, food: banana(2)), '2 banana');
    expect(text.what(carbsG: 20), 'about 20 g of carbs');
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
