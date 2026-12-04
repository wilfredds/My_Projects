import 'package:fuel_engine/fuel_engine.dart';

import '../data/db/database.dart';
import '../l10n/app_localizations.dart';
import '../ui/format.dart';

/// How to say one food: the short name a cue uses and the portion the
/// engine counts in, as the Baon list labels it ("1 medium", "2 small
/// pieces", "1 small pack (30 g)").
final class FoodWords {
  const FoodWords(this.name, [this.portion = '']);

  /// The food as the rider sees it in [tagalog] or English.
  factory FoodWords.of(FoodRow food, {required bool tagalog}) => FoodWords(
    CueText.shortName(tagalog ? food.nameTl ?? food.name : food.name),
    tagalog ? food.portionLabelTl ?? food.portionLabel : food.portionLabel,
  );

  final String name;
  final String portion;
}

/// Turns the engine's cues into the words the rider hears and reads.
///
/// The engine decides what to say; this file only decides how to say it,
/// in the rider's language. (Blueprint: "Speak beginner. 'Kain na: one
/// banana' instead of 'ingest 25 g CHO'.")
final class CueText {
  const CueText(this.l10n, {this.foods = const {}});

  final L10n l10n;

  /// How to say each food the rider could be told to eat, by food id.
  final Map<String, FoodWords> foods;

  /// The short name used in a cue: "Banana (lakatan or latundan)" is
  /// "banana" when spoken on a climb.
  static String shortName(String name) {
    final cut = name.indexOf(' (');
    return (cut > 0 ? name.substring(0, cut) : name).trim().toLowerCase();
  }

  static String _number(double value) => value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);

  /// "half a banana", or "about 15 g of carbs" when nothing packed fits.
  String what({required double carbsG, FoodSuggestion? food}) {
    final words = food == null ? null : foods[food.foodId];
    if (food == null || words == null) {
      return l10n.cueWhatGrams(_number(carbsG.roundToDouble()));
    }
    return amount(food.portions, words);
  }

  /// A count, a number and a half, a portion label: "1 medium", "2 small
  /// pieces", "1 small pack (30 g)".
  static final _label = RegExp(
    r'^(\d+(?:[.,]\d+)?)\s*([^()]*?)\s*(\([^()]*\))?$',
  );

  /// [portions] of [food], in the words a rider would use.
  ///
  /// The engine counts in the food's own portions, so the portion label
  /// decides how they are said. When one portion is one of the food ("1
  /// piece", "1 medium") the food is named: "half a banana", "2 bananas".
  /// Otherwise the unit is said, so one portion of puto is "2 small pieces
  /// of puto", not "one puto" (half of what the plan counts on), and the
  /// label's detail is added for exactly one portion: "one small pack of
  /// dried mango (30 g)".
  String amount(double portions, FoodWords food) {
    final name = food.name;
    final label = food.portion.trim();
    if (label.isEmpty) return _counted(portions, name, _plural(name));

    final match = _label.firstMatch(label);
    final count = match == null
        ? null
        : double.tryParse(match[1]!.replaceAll(',', '.'));
    final units = count == null ? null : portions * count;
    String withDetail(String text, String? detail) =>
        detail != null && portions == 1 ? '$text $detail' : text;

    final measure = match?[2]!.trim() ?? '';
    if (units != null && _measures.contains(measure.toLowerCase())) {
      // A weight or volume is said as a number, whatever the half
      // portions make of it: "12.5 g of trail mix", never "12 and a half
      // g".
      return withDetail(
        l10n.portionMany(Fmt.number(units), l10n.portionUnitOf(measure, name)),
        match![3],
      );
    }

    if (match == null || units == null || (units * 2) % 1 != 0) {
      // A rider's own label the app cannot count in: "a handful".
      final serving = l10n.portionServing;
      return withDetail(
        _counted(
          portions,
          l10n.portionUnitOf(serving, name),
          l10n.portionUnitOf(_plural(serving), name),
        ),
        '($label)',
      );
    }
    final unit = match[2]!.trim().toLowerCase();
    final detail = match[3];
    if (unit.isEmpty || (count == 1 && _isTheFoodItself(unit, name))) {
      return withDetail(_counted(units, name, _plural(name)), detail);
    }
    final one = count == 1 ? unit : _singular(unit);
    final many = count == 1 ? _plural(unit) : unit;
    return withDetail(
      _counted(
        units,
        l10n.portionUnitOf(one, name),
        l10n.portionUnitOf(many, name),
      ),
      detail,
    );
  }

  /// "1 piece" of suman is one suman, and "1 sandwich" of peanut butter
  /// sandwich is one sandwich.
  bool _isTheFoodItself(String unit, String name) {
    final self = {
      for (final word in l10n.portionSelfUnits.split(','))
        word.trim().toLowerCase(),
    };
    if (self.contains(unit)) return true;
    final nameWords = name.toLowerCase().split(RegExp(r'\s+')).toSet();
    return unit.split(RegExp(r'\s+')).every(nameWords.contains);
  }

  /// [amount] of something, [one] or [many] of it: "half a banana", "one
  /// and a half cups of cooked rice", "3 small pieces of puto".
  String _counted(double amount, String one, String many) {
    final whole = amount.floor();
    final half = amount - whole >= 0.5;
    if (whole == 0) {
      return l10n.portionHalf(_startsWithVowel(one) ? 'yes' : 'no', one);
    }
    if (whole == 1 && !half) return l10n.portionOne(one);
    if (whole == 1) return l10n.portionOneAndHalf(many);
    return half
        ? l10n.portionManyAndHalf(whole.toString(), many)
        : l10n.portionMany(whole.toString(), many);
  }

  static bool _startsWithVowel(String word) =>
      word.isNotEmpty && 'aeiou'.contains(word[0].toLowerCase());

  bool get _english => l10n.localeName.startsWith('en');

  /// Units of measure are written the same for any amount: "200 g".
  static const _measures = {'g', 'kg', 'mg', 'ml', 'l', 'cl', 'oz', 'lb'};

  /// Food names that keep their form for any amount (from the ARB key
  /// portionNamesAsTheyAre).
  Set<String> get _asTheyAre => {
    for (final word in l10n.portionNamesAsTheyAre.split(','))
      if (word.trim().isNotEmpty) word.trim().toLowerCase(),
  };

  /// English plural of a name or unit: "banana" to "bananas", "sandwich"
  /// to "sandwiches", "cup" to "cups". Tagalog nouns do not change.
  String _plural(String phrase) {
    if (!_english || phrase.isEmpty) return phrase;
    final cut = phrase.lastIndexOf(' ') + 1;
    final head = phrase.substring(0, cut);
    final word = phrase.substring(cut);
    final lower = word.toLowerCase();
    if (_measures.contains(lower)) return phrase;
    // Philippine English leaves Filipino food names as they are: "2
    // suman", not "2 sumans".
    if (_asTheyAre.contains(lower)) return phrase;
    // Already plural ("gummy candies", "chips").
    if (lower.endsWith('s') && !lower.endsWith('ss')) return phrase;
    if (RegExp(r'[^aeiou]y$').hasMatch(lower)) {
      return '$head${word.substring(0, word.length - 1)}ies';
    }
    if (RegExp(r'(s|x|z|ch|sh)$').hasMatch(lower)) return '$head${word}es';
    return '$head${word}s';
  }

  /// English singular of a plural unit: "small pieces" to "small piece".
  String _singular(String phrase) {
    if (!_english || phrase.isEmpty) return phrase;
    final cut = phrase.lastIndexOf(' ') + 1;
    final head = phrase.substring(0, cut);
    final word = phrase.substring(cut);
    final lower = word.toLowerCase();
    if (_measures.contains(lower)) return phrase;
    if (lower.endsWith('ies')) {
      return '$head${word.substring(0, word.length - 3)}y';
    }
    if (RegExp(r'(ss|x|z|ch|sh)es$').hasMatch(lower)) {
      return '$head${word.substring(0, word.length - 2)}';
    }
    if (lower.endsWith('s') && !lower.endsWith('ss')) {
      return '$head${word.substring(0, word.length - 1)}';
    }
    return phrase;
  }

  static String _capital(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// The single word at the top of the card.
  String title(Cue cue) => switch (cue.kind) {
    CueKind.drink => l10n.cueTitleDrink,
    CueKind.eat => l10n.cueTitleEat,
    CueKind.drinkAndEat => l10n.cueTitleDrinkEat,
    CueKind.heatWarning => l10n.cueTitleHeat,
    CueKind.coolDown => l10n.cueTitleCoolDown,
    CueKind.shadeStop => l10n.cueTitleShade,
    CueKind.refill => l10n.cueTitleRefill,
    CueKind.missedMeals ||
    CueKind.plainWater ||
    CueKind.watchdog => l10n.cueTitleInfo,
  };

  /// The whole instruction, as spoken and as shown.
  String sentence(Cue cue) {
    final text = _sentence(cue);
    // A cue that comes back says so, so it is not mistaken for a new one.
    return cue.presentation > 1 && cue.kind.isIntake
        ? l10n.cueReminder(text)
        : text;
  }

  String _sentence(Cue cue) {
    final sips = bigSips(cue.sips);
    final eat = what(carbsG: cue.carbsG, food: cue.food);
    String withElectrolytes(String text) =>
        cue.withElectrolytes ? '$text ${l10n.cueElectrolytes}' : text;

    switch (cue.kind) {
      case CueKind.drink:
        return withElectrolytes(l10n.cueDrink(sips));
      case CueKind.eat:
        return switch (cue.eatReason) {
          EatReason.first => l10n.cueFirstBite(_capital(eat)),
          EatReason.climbAhead => l10n.cueClimbAhead(eat),
          EatReason.tankLow => l10n.cueTankLow(eat),
          EatReason.scheduled || null => l10n.cueEat(eat),
        };
      case CueKind.drinkAndEat:
        return withElectrolytes(l10n.cueDrinkAndEat(sips, eat));
      case CueKind.refill:
        if (cue.bottleEmpty) return l10n.cueRefillEmpty;
        final km = cue.remainingKm;
        return km != null && km >= 1
            ? l10n.cueRefillKm(km.round().toString())
            : l10n.cueRefill;
      case CueKind.heatWarning:
        return cue.band == HeatBand.extremeDanger
            ? l10n.cueHeatExtreme
            : l10n.cueHeatDanger;
      case CueKind.coolDown:
        return l10n.cueCoolDown;
      case CueKind.shadeStop:
        return l10n.cueShade;
      case CueKind.missedMeals:
        return l10n.cueMissedMeals;
      case CueKind.plainWater:
        return l10n.cuePlainWater;
      case CueKind.watchdog:
        return l10n.cueWatchdog;
    }
  }

  /// "1 big sip", "3 big sips". Chosen here, not by a plural message:
  /// intl's Tagalog rule puts 2, 3, 5 and 7 in the same "one" branch as 1,
  /// and Tagalog's singular ("malaking") differs from its plural
  /// ("malalaking").
  String bigSips(int sips) =>
      sips == 1 ? l10n.sipsOne : l10n.sipsMany(sips.toString());

  String band(HeatBand band) => switch (band) {
    HeatBand.none => l10n.bandNone,
    HeatBand.caution => l10n.bandCaution,
    HeatBand.extremeCaution => l10n.bandExtremeCaution,
    HeatBand.danger => l10n.bandDanger,
    HeatBand.extremeDanger => l10n.bandExtremeDanger,
  };

  String lesson(Lesson lesson) => switch (lesson) {
    Lesson.heatSymptoms => l10n.lessonHeatSymptoms,
    Lesson.ranDry => l10n.lessonRanDry,
    Lesson.skippedFirstBite => l10n.lessonSkippedFirstBite,
    Lesson.ateTooLittle => l10n.lessonAteTooLittle,
    Lesson.drankTooLittle => l10n.lessonDrankTooLittle,
    Lesson.drankTooMuch => l10n.lessonDrankTooMuch,
    Lesson.fadedLate => l10n.lessonFadedLate,
    Lesson.fullyFueled => l10n.lessonFullyFueled,
    Lesson.almostThere => l10n.lessonAlmostThere,
  };

  String catchUp(CatchUpItem item) => switch (item.kind) {
    CatchUpKind.refill => l10n.catchUpRefill,
    CatchUpKind.drink => l10n.catchUpDrink(
      item.fluidMl.round().toString(),
      bigSips(item.sips),
    ),
    CatchUpKind.eat => l10n.catchUpEat(
      what(carbsG: item.carbsG, food: item.food),
    ),
    CatchUpKind.electrolytes => l10n.catchUpElectrolytes,
    CatchUpKind.coolDown => l10n.catchUpCoolDown,
  };

  /// The whole card as one thing to say: "While you are stopped: Refill
  /// your bottles. Eat half a banana."
  String catchUpSentence(CatchUpCard card) => l10n.catchUpSpoken(
    [for (final item in card.items) '${catchUp(item)}.'].join(' '),
  );
}
