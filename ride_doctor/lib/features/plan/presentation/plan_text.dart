import 'package:ride_doctor/core/science/fuelling.dart';
import 'package:ride_doctor/features/plan/domain/plan_output.dart';
import 'package:ride_doctor/l10n/generated/app_localizations.dart';

/// Whether a reason rests on research, is our own coaching rule, or is a
/// non-negotiable safety rule (docs/PLAN.md labels).
enum RuleLabel { research, coachingRule, safetyRule }

RuleLabel labelFor(PlanReason reason) => switch (reason) {
  PlanReason.medicalStop ||
  PlanReason.medicalCleared ||
  PlanReason.painStop ||
  PlanReason.ill ||
  PlanReason.readinessHold ||
  PlanReason.stormAllDay ||
  PlanReason.heatDanger ||
  PlanReason.heatExtremeDanger => RuleLabel.safetyRule,
  PlanReason.taper ||
  PlanReason.raceWeek ||
  PlanReason.notAcclimatised ||
  PlanReason.bigWeek => RuleLabel.research,
  _ => RuleLabel.coachingRule,
};

extension PlanText on AppLocalizations {
  String sessionName(SessionType type) => switch (type) {
    SessionType.rest => sessionRest,
    SessionType.recoverySpin => sessionRecoverySpin,
    SessionType.easyEndurance => sessionEasyEndurance,
    SessionType.longRide => sessionLongRide,
    SessionType.skills => sessionSkills,
    SessionType.tempo => sessionTempo,
    SessionType.threshold => sessionThreshold,
    SessionType.hillRepeats => sessionHillRepeats,
    SessionType.raceAccelerations => sessionRaceAccelerations,
    SessionType.sharpener => sessionSharpener,
    SessionType.openers => sessionOpeners,
    SessionType.race => sessionRace,
  };

  String sessionPurpose(SessionType type) => switch (type) {
    SessionType.rest => purposeRest,
    SessionType.recoverySpin => purposeRecoverySpin,
    SessionType.easyEndurance => purposeEasyEndurance,
    SessionType.longRide => purposeLongRide,
    SessionType.skills => purposeSkills,
    SessionType.tempo => purposeTempo,
    SessionType.threshold => purposeThreshold,
    SessionType.hillRepeats => purposeHillRepeats,
    SessionType.raceAccelerations => purposeRaceAccelerations,
    SessionType.sharpener => purposeSharpener,
    SessionType.openers => purposeOpeners,
    SessionType.race => purposeRace,
  };

  /// Foster's modified CR-10 words; 6, 8 and 9 have none, so they take the
  /// word below them.
  String effortAnchor(int effort) => switch (effort) {
    <= 0 => effortAnchor0,
    1 => effortAnchor1,
    2 => effortAnchor2,
    3 => effortAnchor3,
    4 => effortAnchor4,
    5 || 6 => effortAnchor5,
    7 || 8 || 9 => effortAnchor7,
    _ => effortAnchor10,
  };

  String talkTest(int effort) => switch (effort) {
    <= 3 => talkFullSentences,
    4 || 5 => talkFewWords,
    6 || 7 => talkWordOrTwo,
    _ => talkNone,
  };

  String effortTarget(EffortRange range) =>
      sessionEffortTarget(range.toString(), effortAnchor(range.high));

  String duration(int seconds) {
    if (seconds < 60) return durationSeconds(seconds);
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return s == 0 ? durationMinutes(m) : durationMinutesSeconds(m, s);
  }

  String stepText(SessionStep step) {
    final effort = step.effort.toString();
    final main = switch (step.kind) {
      StepKind.warmUp => stepWarmUp(duration(step.seconds)),
      StepKind.coolDown => stepCoolDown(duration(step.seconds)),
      StepKind.steady => stepSteady(duration(step.seconds), effort),
      StepKind.drills => stepDrills(duration(step.seconds)),
      StepKind.strides => stepStrides(
        step.repeats,
        duration(step.seconds),
        effort,
        duration(step.restSeconds),
      ),
      StepKind.intervals => stepIntervals(
        step.repeats,
        duration(step.seconds),
        effort,
        duration(step.restSeconds),
      ),
    };
    if (step.sets > 1) {
      final sets = stepSets(step.sets, duration(step.restBetweenSetsSeconds));
      return '$main. $sets';
    }
    return main;
  }

  String reasonText(PlanReason reason) => switch (reason) {
    PlanReason.medicalStop => reasonMedicalStop,
    PlanReason.medicalCleared => reasonMedicalCleared,
    PlanReason.painStop => reasonPainStop,
    PlanReason.ill => reasonIll,
    PlanReason.returnAfterIllness => reasonReturnAfterIllness,
    PlanReason.painYesterday => reasonPainYesterday,
    PlanReason.painRecurring => reasonPainRecurring,
    PlanReason.painFreeFirst => reasonPainFreeFirst,
    PlanReason.coldYesterday => reasonColdYesterday,
    PlanReason.readinessHold => reasonReadinessHold,
    PlanReason.raceDay => reasonRaceDay,
    PlanReason.raceAdvice => reasonRaceAdvice,
    PlanReason.afterRace => reasonAfterRace,
    PlanReason.raceWeek => reasonRaceWeek,
    PlanReason.taper => reasonTaper,
    PlanReason.twoRacesClose => reasonTwoRacesClose,
    PlanReason.stormAllDay => reasonStormAllDay,
    PlanReason.heatExtremeDanger => reasonHeatExtremeDanger,
    PlanReason.heatDanger => reasonHeatDanger,
    PlanReason.bigWeek => reasonBigWeek,
    PlanReason.poorSleep => reasonPoorSleep,
    PlanReason.twoPoorNights => reasonTwoPoorNights,
    PlanReason.verySore => reasonVerySore,
    PlanReason.harderThanPlanned => reasonHarderThanPlanned,
    PlanReason.hardYesterday => reasonHardYesterday,
    PlanReason.qualityDone => reasonQualityDone,
    PlanReason.heatExtremeCaution => reasonHeatExtremeCaution,
    PlanReason.notAcclimatised => reasonNotAcclimatised,
    PlanReason.rainLikely => reasonRainLikely,
    PlanReason.windowMoved => reasonWindowMoved,
    PlanReason.noWindowLeft => reasonNoWindowLeft,
    PlanReason.noForecast => reasonNoForecast,
    PlanReason.staleForecast => reasonStaleForecast,
    PlanReason.madeEasier => reasonMadeEasier,
    PlanReason.skipped => reasonSkipped,
    PlanReason.moved => reasonMoved,
    PlanReason.moveIgnored => reasonMoveIgnored,
    PlanReason.returning => reasonReturning,
    PlanReason.settleIn => reasonSettleIn,
    PlanReason.recoveryWeek => reasonRecoveryWeek,
  };

  String ruleLabel(RuleLabel label) => switch (label) {
    RuleLabel.research => labelResearch,
    RuleLabel.coachingRule => labelCoachingRule,
    RuleLabel.safetyRule => labelSafetyRule,
  };

  String noteText(SessionNote note, {required int sessionMinutes}) =>
      switch (note) {
        SessionNote.heatWarningSigns => noteHeatWarningSigns,
        SessionNote.drink => noteDrink,
        SessionNote.electrolytes => noteElectrolytes,
        SessionNote.fuel => () {
          final carbs = carbohydrateDuringRide(
            rideMinutes: sessionMinutes < 1 ? 1 : sessionMinutes,
          ).value;
          return noteFuel(carbs.minGramsPerHour, carbs.maxGramsPerHour);
        }(),
        SessionNote.uv => noteUv,
        SessionNote.uvExtra => noteUvExtra,
        SessionNote.wetRoads => noteWetRoads,
        SessionNote.cramps => noteCramps,
        SessionNote.indoorHeat => noteIndoorHeat,
        SessionNote.rideBeforeTen => noteRideBeforeTen,
        SessionNote.pacingFirstRace => notePacingFirstRace,
        SessionNote.timeTrialPacing => noteTimeTrialPacing,
      };

  String raceAdviceText(RaceAdvice advice) => switch (advice) {
    RaceAdvice.doNotRaceSeekCare => raceAdviceDoNotRace,
    RaceAdvice.adviseNotRacingPain => raceAdvicePain,
    RaceAdvice.noRacingWithFever => raceAdviceFever,
    RaceAdvice.adviseNotStartingHeat => raceAdviceExtremeHeat,
    RaceAdvice.dangerHeatOnlyIfUsedToIt => raceAdviceDangerHeat,
    RaceAdvice.thunderFollowOrganiser => raceAdviceThunder,
  };
}
