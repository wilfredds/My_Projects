import 'package:fuel_engine/fuel_engine.dart';

import '../l10n/app_localizations.dart';

/// Turns the engine's cues into the words the rider hears and reads.
///
/// The engine decides what to say; this file only decides how to say it,
/// in the rider's language. (Blueprint: "Speak beginner. 'Kain na: one
/// banana' instead of 'ingest 25 g CHO'.")
final class CueText {
  const CueText(this.l10n, {this.foodNames = const {}});

  final L10n l10n;

  /// Short spoken names for packed foods, by food id.
  final Map<String, String> foodNames;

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
    final name = food == null ? null : foodNames[food.foodId];
    if (food == null || name == null) {
      return l10n.cueWhatGrams(_number(carbsG.roundToDouble()));
    }
    final portions = food.portions;
    if (portions == 0.5) return l10n.portionHalf(name);
    if (portions == 1) return l10n.portionOne(name);
    if (portions == 1.5) return l10n.portionOneAndHalf(name);
    return l10n.portionMany(_number(portions), name);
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
    final sips = cue.sips.toString();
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
      item.sips.toString(),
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
