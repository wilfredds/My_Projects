import 'dart:math' as math;

import 'constants.dart';
import 'cue.dart';
import 'ride_engine.dart';

/// The one thing to take away from a ride. The app turns each into a
/// sentence; the engine only picks which one applies.
enum Lesson {
  /// The rider reported cramps or dizziness.
  heatSymptoms('heat_symptoms'),

  /// The bottles ran dry with riding still to do.
  ranDry('ran_dry'),

  /// The first eating cue was not done.
  skippedFirstBite('skipped_first_bite'),

  /// Less than half of the carbohydrate plan was eaten.
  ateTooLittle('ate_too_little'),

  /// Well under the drink plan.
  drankTooLittle('drank_too_little'),

  /// Well over the drink plan.
  drankTooMuch('drank_too_much'),

  /// Fueled early, then stopped.
  fadedLate('faded_late'),

  /// Nothing to fix.
  fullyFueled('fully_fueled'),

  /// Decent, not complete.
  almostThere('almost_there');

  const Lesson(this.wire);

  /// Stable name for storage. Matches `^[a-z_]+$` in the database.
  final String wire;

  static Lesson? fromWire(String? value) {
    for (final lesson in Lesson.values) {
      if (lesson.wire == value) return lesson;
    }
    return null;
  }
}

/// Plan against actual for one ride.
final class RideReview {
  const RideReview({
    required this.carbShare,
    required this.fluidShare,
    required this.cueCompletion,
    required this.slotsTotal,
    required this.slotsDone,
    required this.score,
    required this.lesson,
    required this.fullyFueled,
  });

  /// Carbohydrate eaten as a share of the plan. 1.0 when there was no plan
  /// to eat (a ride under an hour).
  final double carbShare;

  /// Fluid drunk as a share of the plan. May exceed 1.
  final double fluidShare;

  /// Share of eat and drink instructions that ended done.
  final double cueCompletion;
  final int slotsTotal;
  final int slotsDone;

  /// 0 to 100. A habit score: see [FuelConstants.scoreWeightCarbs].
  final int score;
  final Lesson lesson;
  final bool fullyFueled;
}

/// What the review needs to remember about an earlier ride.
final class PastRide {
  const PastRide({
    required this.carbGramsPerHour,
    required this.carbShare,
    required this.fullyFueled,
    this.stomachTrouble,
  });

  final int carbGramsPerHour;
  final double carbShare;
  final bool fullyFueled;

  /// The rider's answer to "any stomach trouble?", or null if not asked.
  final bool? stomachTrouble;
}

abstract final class Review {
  static RideReview of(RideSummary summary) {
    // An instruction shown twice (Later, or a skip coming back) is one
    // instruction. Its outcome is how its last showing ended.
    final lastBySlot = <String, CueRecord>{};
    for (final record in summary.cues) {
      if (record.cue.kind.isIntake) lastBySlot[record.cue.slotId] = record;
    }
    final slots = lastBySlot.values.toList();
    final done = slots.where((r) => r.status == CueStatus.done).length;
    final completion = slots.isEmpty ? 1.0 : done / slots.length;

    final carbShare = summary.carbTargetG <= 0
        ? 1.0
        : summary.carbsG / summary.carbTargetG;
    final fluidShare = summary.fluidTargetMl <= 0
        ? 1.0
        : summary.fluidMl / summary.fluidTargetMl;

    final carbPoints = math.min(1.0, carbShare);
    final double fluidPoints;
    if (fluidShare <= 1) {
      fluidPoints = fluidShare;
    } else if (fluidShare <= FuelConstants.overdrinkTolerance) {
      fluidPoints = 1;
    } else {
      fluidPoints = math.max(
        0.0,
        1 - (fluidShare - FuelConstants.overdrinkTolerance),
      );
    }

    final score =
        (100 *
                (FuelConstants.scoreWeightCarbs * carbPoints +
                    FuelConstants.scoreWeightFluid * fluidPoints +
                    FuelConstants.scoreWeightCues * completion))
            .round()
            .clamp(0, 100);

    final fullyFueled =
        score >= FuelConstants.fullyFueledScore &&
        carbShare >= FuelConstants.fullyFueledCarbShare;

    return RideReview(
      carbShare: carbShare,
      fluidShare: fluidShare,
      cueCompletion: completion,
      slotsTotal: slots.length,
      slotsDone: done,
      score: score,
      lesson: _lesson(
        summary,
        slots,
        carbShare: carbShare,
        fluidShare: fluidShare,
        fullyFueled: fullyFueled,
      ),
      fullyFueled: fullyFueled,
    );
  }

  /// One lesson, the most important one that applies. Safety first, then
  /// the mistakes that cost the most, then praise.
  static Lesson _lesson(
    RideSummary summary,
    List<CueRecord> slots, {
    required double carbShare,
    required double fluidShare,
    required bool fullyFueled,
  }) {
    if (summary.symptomReports > 0) return Lesson.heatSymptoms;

    final dryAt = summary.ranDryAt;
    if (dryAt != null &&
        summary.rideClock - dryAt >= FuelConstants.refillWorthItRemaining) {
      return Lesson.ranDry;
    }

    final eatSlots = slots.where((r) => r.cue.kind.hasEat).toList();
    if (eatSlots.isNotEmpty) {
      final first = eatSlots.reduce(
        (a, b) => a.cue.rideClock <= b.cue.rideClock ? a : b,
      );
      if (first.status != CueStatus.done &&
          carbShare < FuelConstants.fullyFueledCarbShare) {
        return Lesson.skippedFirstBite;
      }
    }

    if (summary.carbTargetG > 0 &&
        carbShare < FuelConstants.underFuelingShare) {
      return Lesson.ateTooLittle;
    }
    if (summary.fluidTargetMl > 0 && fluidShare < 0.6) {
      return Lesson.drankTooLittle;
    }
    if (fluidShare > FuelConstants.overdrinkTolerance) {
      return Lesson.drankTooMuch;
    }

    // Did the second half of the ride go worse than the first?
    final half = summary.rideClock ~/ 2;
    double share(Iterable<CueRecord> part) {
      final list = part.toList();
      if (list.isEmpty) return 1;
      return list.where((r) => r.status == CueStatus.done).length / list.length;
    }

    final early = slots.where((r) => r.cue.rideClock <= half);
    final late = slots.where((r) => r.cue.rideClock > half).toList();
    if (late.length >= 2 && share(early) - share(late) >= 0.3) {
      return Lesson.fadedLate;
    }

    return fullyFueled ? Lesson.fullyFueled : Lesson.almostThere;
  }

  /// How many of the most recent rides in a row were fully fueled.
  /// [newestFirst] is the ride history, most recent first.
  static int streak(Iterable<PastRide> newestFirst) {
    var count = 0;
    for (final ride in newestFirst) {
      if (!ride.fullyFueled) break;
      count++;
    }
    return count;
  }

  /// [BLUEPRINT] "Three rides in a row below half the carbohydrate target
  /// raises a gentle flag." Rides with no eating plan are ignored.
  static bool underFueling(Iterable<PastRide> newestFirst) {
    final eating = newestFirst
        .where((r) => r.carbGramsPerHour > 0)
        .take(FuelConstants.underFuelingRides)
        .toList();
    return eating.length == FuelConstants.underFuelingRides &&
        eating.every((r) => r.carbShare < FuelConstants.underFuelingShare);
  }

  /// Whether to offer the rider 90 g/h on long rides.
  /// [BLUEPRINT] "Unlocked only after the rider completes several rides at
  /// 60 g/h without stomach trouble." A ride only counts if the rider was
  /// asked about their stomach and said it was fine.
  static bool highCarbEligible(Iterable<PastRide> rides) {
    final clean = rides.where(
      (r) =>
          r.carbGramsPerHour >= FuelConstants.carbCapGPerH &&
          r.carbShare >= FuelConstants.highCarbUnlockAdherence &&
          r.stomachTrouble == false,
    );
    return clean.length >= FuelConstants.highCarbUnlockRides;
  }
}

/// One morning weigh-in.
final class WeightEntry {
  const WeightEntry(this.day, this.kg);

  /// The calendar day, as a UTC midnight. A date, not a moment.
  final DateTime day;
  final double kg;
}

abstract final class WeightTrend {
  /// [BLUEPRINT] "The app shows a 7 day average, because single readings
  /// swing with water." The mean of the readings in the seven days ending
  /// on [asOf], or null if there are none.
  static double? average(Iterable<WeightEntry> entries, DateTime asOf) {
    final end = DateTime.utc(asOf.year, asOf.month, asOf.day);
    var sum = 0.0;
    var count = 0;
    for (final entry in entries) {
      final day = DateTime.utc(entry.day.year, entry.day.month, entry.day.day);
      final age = end.difference(day).inDays;
      if (age >= 0 && age < FuelConstants.weightTrendDays) {
        sum += entry.kg;
        count++;
      }
    }
    return count == 0 ? null : sum / count;
  }
}
