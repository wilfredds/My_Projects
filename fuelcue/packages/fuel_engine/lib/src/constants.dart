/// Every physiological and behavioural number FuelCue uses, in one place.
///
/// Rules for this file (see docs/blueprint.md, "Engine design rules"):
///  * No number that affects what a rider is told to eat or drink may live
///    anywhere else in the codebase.
///  * Every constant carries a comment naming where it came from. There are
///    three kinds of source, and the comment says which:
///      [SOURCED]   taken from a published guideline named in the blueprint.
///      [BLUEPRINT] a product decision written down in docs/blueprint.md.
///      [DESIGN]    a FuelCue engineering default chosen while building the
///                  engine. Not from a publication. These are the ones a
///                  registered nutritionist-dietitian should look at first.
///      [APPROX]    general sports-science knowledge, not checked against a
///                  source for this project. Treat as approximate.
library;

abstract final class FuelConstants {
  // ---------------------------------------------------------------------
  // Carbohydrate
  // ---------------------------------------------------------------------

  /// The steps a carbohydrate target can sit on, in grams per hour.
  /// [SOURCED] Jeukendrup, "A Step Towards Personalized Sports Nutrition:
  /// Carbohydrate Intake During Exercise", Sports Medicine 2014: guidance is
  /// in g/h (not per kg), about 60 g/h is the ceiling for 2 to 3 hour efforts
  /// and about 90 g/h for very long ones, and less-trained riders and easy
  /// rides need less. [BLUEPRINT] the 30 and 45 steps are FuelCue's
  /// conservative beginner defaults.
  static const List<int> carbLadderGPerH = [0, 30, 45, 60, 90];

  /// Rides shorter than this get water only and no eating cues.
  /// [BLUEPRINT] "Under 1 hour: 0 g/h".
  static const Duration carbNoneBelow = Duration(hours: 1);

  /// Upper edge (inclusive) of the 30 g/h band. [BLUEPRINT] "1 to 2 hours".
  static const Duration carbBand30UpTo = Duration(hours: 2);

  /// Upper edge (inclusive) of the 45 g/h band. [BLUEPRINT] "2 to 3 hours".
  /// Inclusive because the blueprint's own golden example is "a 3 hour ride
  /// at 45 g/h".
  static const Duration carbBand45UpTo = Duration(hours: 3);

  /// Hard ceiling for every rider who has not unlocked high-carb fueling.
  /// [SOURCED] Jeukendrup 2014 (single-source carbohydrate ceiling).
  static const int carbCapGPerH = 60;

  /// Hard ceiling for gut-trained riders on rides over three hours.
  /// [SOURCED] Jeukendrup 2014: needs a glucose plus fructose mix.
  static const int carbCapGutTrainedGPerH = 90;

  /// The lowest eating target a ride that has eating cues can be moved to by
  /// an "easy" effort. [DESIGN] "Easy spinning drops it by one step" would
  /// otherwise take a 1 to 2 hour ride from 30 g/h to nothing; FuelCue keeps
  /// the eating habit instead, because "eat before you are hungry" is the
  /// rule the app exists to teach.
  static const int carbFloorWhenEatingGPerH = 30;

  /// Minutes between eating cues at 30 g/h.
  /// [BLUEPRINT] "One small portion every 30 minutes."
  static const Duration eatIntervalAt30 = Duration(minutes: 30);

  /// Minutes between eating cues at 45 g/h and above.
  /// [BLUEPRINT] "First cue at minute 20, then every 20 minutes."
  static const Duration eatInterval = Duration(minutes: 20);

  /// How far above the normal portion one eating cue may go to make up a
  /// shortfall. [DESIGN] Portions are suggested in halves of a real food
  /// ("half a banana"), which rarely equals the planned grams exactly; this
  /// lets the next cue round up so the hour still adds up. The hourly cap
  /// still applies on top.
  static const double eatCatchUpFactor = 1.5;

  /// Below this an eating cue is not worth issuing after capping.
  /// [DESIGN]
  static const double minCarbCueG = 5;

  /// How many clean rides at 60 g/h unlock the offer of 90 g/h.
  /// [BLUEPRINT] "several rides at 60 g/h without stomach trouble".
  /// [DESIGN] "several" is read as three.
  static const int highCarbUnlockRides = 3;

  /// A ride counts towards the unlock when the rider ate at least this share
  /// of a 60 g/h target. [DESIGN]
  static const double highCarbUnlockAdherence = 0.9;

  // ---------------------------------------------------------------------
  // Fluid
  // ---------------------------------------------------------------------

  /// Time between sip checks in normal conditions.
  /// [SOURCED] NATA Position Statement: Fluid Replacement for the Physically
  /// Active, 2017: about 200 mL every 15 to 20 minutes is a workable rhythm.
  static const Duration drinkInterval = Duration(minutes: 15);

  /// Time between sip checks in the Danger band and above.
  /// [BLUEPRINT] "Danger: shorter cue intervals". [DESIGN] ten minutes.
  static const Duration drinkIntervalDanger = Duration(minutes: 10);

  /// Hard ceiling on any drink target, in mL per hour.
  /// [APPROX] roughly the practical limit of what most stomachs absorb; the
  /// blueprint marks this figure as approximate and unsourced.
  static const int fluidCapMlPerH = 1000;

  /// Lowest drink target the engine will set. [DESIGN]
  static const int fluidFloorMlPerH = 200;

  /// Share of the predicted sweat loss the drink target replaces.
  /// [SOURCED] NATA 2017: never drink more than you sweat.
  /// [BLUEPRINT] "replace most of it". [DESIGN] "most" is read as 80%.
  static const double sweatReplacementFraction = 0.8;

  /// Body-mass loss the plan should stay under. [SOURCED] NATA 2017: 2%.
  static const double maxBodyMassLossFraction = 0.02;

  /// Sweat rate assumed for a rider who has not run a sweat test, by heat
  /// band (none, caution, extreme caution, danger, extreme danger), in L/h.
  /// [DESIGN] These are guesses, and the app labels them "estimate" and asks
  /// the rider to test. They sit at the low end of the 0.5 to 4.0 L/h adult
  /// range the NATA statement reports, so an untested rider is never pushed
  /// to drink more than a typical person sweats. With the 80% replacement
  /// above they give drink targets of 450, 600, 750, 900 and 1000 mL/h: the
  /// blueprint's "drink target up one step" per band.
  static const List<double> defaultSweatLPerHByBand = [
    0.55,
    0.75,
    0.95,
    1.15,
    1.35,
  ];

  /// How much a measured sweat rate is shifted per heat band of difference
  /// between the test and the ride. [DESIGN] Same step as the table above.
  static const double sweatShiftLPerHPerBand = 0.2;

  /// A sweat test result outside this range is treated as a measuring
  /// mistake and ignored. [SOURCED] NATA 2017 reports 0.5 to 4.0 L/h in
  /// adults; [DESIGN] the lower bound is relaxed to 0.2 for small riders on
  /// cool, easy test rides.
  static const double sweatRateMinPlausibleLPerH = 0.2;
  static const double sweatRateMaxPlausibleLPerH = 4.0;

  /// Shortest sweat test the app accepts. [BLUEPRINT] "a one hour ride";
  /// [DESIGN] anything under 30 minutes is too noisy to use.
  static const Duration sweatTestMinDuration = Duration(minutes: 30);

  /// Volume of one "big sip", used only to turn mL into a spoken count.
  /// [DESIGN] 50 mL, so 150 mL every 15 minutes reads "three big sips", the
  /// blueprint's wording.
  static const double mlPerBigSip = 50;

  /// Drink targets are rounded to this step. [DESIGN]
  static const int fluidRoundingMl = 50;

  /// Below this a drink cue is not worth issuing after capping. [DESIGN]
  static const double minFluidCueMl = 50;

  /// Bottle level that triggers the refill warning.
  /// [BLUEPRINT] "Bottle gauge at 20%".
  static const double bottleLowFraction = 0.2;

  /// Bottle level at which a stop suggests refilling. [DESIGN]
  static const double bottleRefillAtStopFraction = 0.5;

  /// The refill warning is only worth giving if this much ride is left.
  /// [DESIGN]
  static const Duration refillWorthItRemaining = Duration(minutes: 20);

  // ---------------------------------------------------------------------
  // Sodium
  // ---------------------------------------------------------------------
  // [SOURCED] NATA 2017 reports sodium losses from 0.2 to 7.3 g per hour and
  // gives no fixed dose, so FuelCue never prescribes grams of sodium.

  /// When the electrolyte prompt first appears in the Caution band.
  /// [BLUEPRINT] "when the ride passes 2 hours in hot conditions".
  static const Duration electrolyteAfterCaution = Duration(hours: 2);

  /// When it first appears from Extreme caution upward.
  /// [BLUEPRINT] "electrolyte prompt from the first hour".
  static const Duration electrolyteAfterHot = Duration(hours: 1);

  /// Ride length beyond which plain-water overdrinking is warned against.
  /// [BLUEPRINT] "rides over 4 hours, where low blood sodium becomes a real
  /// risk".
  static const Duration plainWaterWarningAfter = Duration(hours: 4);

  // ---------------------------------------------------------------------
  // Heat
  // ---------------------------------------------------------------------
  // [SOURCED] PAGASA heat index classification as reported in GMA News'
  // explainer: Caution 27 to 32 C, Extreme caution 33 to 41 C, Danger 42 to
  // 51 C, Extreme danger 52 C and above. Whole degrees, so the heat index is
  // rounded before it is classified.
  static const int heatCautionFromC = 27;
  static const int heatExtremeCautionFromC = 33;
  static const int heatDangerFromC = 42;
  static const int heatExtremeDangerFromC = 52;

  /// Heat index assumed when there is no forecast (no signal at plan time).
  /// [DESIGN] 30 C: the Caution band, "normal targets". An ordinary warm
  /// Philippine morning. The app says the forecast is missing.
  static const double assumedHeatIndexWithoutForecastC = 30;

  /// Time between shade-stop suggestions in the Extreme caution band.
  /// [BLUEPRINT] "every 60 to 90 minutes". [DESIGN] the midpoint.
  static const Duration shadeIntervalExtremeCaution = Duration(minutes: 75);

  /// Time between shade-stop suggestions from Danger upward. [DESIGN] the
  /// short end of the blueprint's range.
  static const Duration shadeIntervalDanger = Duration(minutes: 60);

  /// A stop at least this long counts as a shade stop. [DESIGN]
  static const Duration shadeStopCountsAfter = Duration(minutes: 3);

  // ---------------------------------------------------------------------
  // Energy, without a power meter
  // ---------------------------------------------------------------------
  // [APPROX] Standard road-cycling power model (rolling resistance, gravity
  // and aerodynamic drag over drivetrain efficiency; e.g. Martin et al.,
  // "Validation of a Mathematical Model for Road Cycling Power", J. Applied
  // Biomechanics 1998). The coefficients below are typical textbook values
  // for an upright recreational rider, not measurements. Wind and drafting
  // are invisible to a phone, which is why the result is shown as a range.

  static const double gravity = 9.80665; // m/s^2, standard gravity.
  static const double rollingResistance = 0.006; // Crr, road tyre on asphalt.
  static const double airDensity = 1.16; // kg/m^3, about 30 C at sea level.
  static const double dragArea = 0.40; // CdA in m^2, upright on the hoods.
  static const double drivetrainEfficiency = 0.96;

  /// Bike, bottles, tools and clothes, added to body weight. [DESIGN]
  static const double defaultBikeAndKitKg = 12;

  /// Work in kJ is shown as kcal one for one.
  /// [BLUEPRINT] human efficiency on a bike (about 20 to 25%) roughly cancels
  /// the 4.184 kJ per kcal conversion.
  static const double kcalPerKJOfWork = 1.0;

  /// Half-width of the energy range shown to the rider.
  /// [BLUEPRINT] "within about a quarter either way".
  static const double energyUncertainty = 0.25;

  /// Energy figures are rounded to this many kcal. [DESIGN]
  static const int energyRoundingKcal = 50;

  // ---------------------------------------------------------------------
  // The fuel tank (a teaching picture, not a measurement)
  // ---------------------------------------------------------------------

  /// Usable carbohydrate store at the start, per kg of body weight.
  /// [DESIGN] A teaching model. Chosen so that an unfed beginner ride at a
  /// steady effort reaches the floor at roughly three hours, which is when
  /// beginners typically report running out of energy. The gauge never shows
  /// a gram figure.
  static const double tankGPerKg = 3.5;
  static const double tankMinG = 150;
  static const double tankMaxG = 400;

  /// Share of energy that comes from carbohydrate, by effort
  /// (easy, moderate, hard). [APPROX] Carbohydrate use rises with intensity;
  /// the three steps are round numbers, not measurements.
  static const List<double> carbShareOfEnergyByIntensity = [0.45, 0.60, 0.75];

  /// Energy per gram of carbohydrate. [APPROX] Atwater factor.
  static const double kcalPerGramCarb = 4.0;

  /// Tank level below which an eating cue fires early.
  /// [BLUEPRINT] "fire early if the projected tank drops below a floor".
  /// [DESIGN] a quarter of the tank.
  static const double tankFloorFraction = 0.25;

  /// How far ahead the tank is projected. [DESIGN]
  static const Duration tankProjection = Duration(minutes: 30);

  // ---------------------------------------------------------------------
  // Live ride behaviour
  // ---------------------------------------------------------------------

  /// No more than one cue in this window.
  /// [BLUEPRINT] "No more than one cue every 5 minutes."
  static const Duration nagFloor = Duration(minutes: 5);

  /// "Later" and a first "Skip" bring the cue back this long after the tap.
  /// [BLUEPRINT] "A skipped cue returns once". [DESIGN] the nag floor.
  static const Duration cueReturnAfter = Duration(minutes: 5);

  /// In "assume done" mode an untouched cue is treated as done after this
  /// long. [DESIGN] Shorter than the nag floor so it never collides with the
  /// next cue.
  static const Duration assumeDoneAfter = Duration(minutes: 3);

  /// Non-urgent cues wait while the rider is going faster than this...
  /// [BLUEPRINT] "Hold cues on descents. If speed is high..."
  /// [DESIGN] 35 km/h.
  static const double descentHoldSpeedMps = 35 / 3.6;

  /// ...or the road points down more steeply than this.
  /// [BLUEPRINT] "...or the grade is steeply negative". [DESIGN] -4%.
  static const double descentHoldGrade = -0.04;

  /// A GPS speed above this is a bad fix, not a bicycle, and is treated as
  /// no speed at all (the engine runs at the planned pace for that tick).
  /// [DESIGN] 30 m/s (108 km/h), the same limit the app uses to drop a
  /// position jump "no bicycle makes" (lib/ride/platform_io.dart).
  static const double maxPlausibleSpeedMps = 30;

  /// Below this speed the rider counts as stopped. [DESIGN] 3 km/h.
  static const double movingSpeedMps = 3 / 3.6;

  /// A stop this long brings up the catch-up card.
  /// [BLUEPRINT] "After 30 seconds stationary".
  static const Duration catchUpAfter = Duration(seconds: 30);

  /// Smallest shortfall worth mentioning on the catch-up card. [DESIGN]
  static const double catchUpMinCarbsG = 10;
  static const double catchUpMinFluidMl = 100;

  /// Most the catch-up card will suggest drinking in one go. [DESIGN]
  static const double catchUpMaxFluidMl = 400;

  /// Consecutive eating cues not done before the rider is warned.
  /// [BLUEPRINT] "Rider skips two eating cues".
  static const int missedMealsWarnAt = 2;

  /// "Climb ahead. Eat now while it is still flat."
  /// [BLUEPRINT] "Climb starts in 2 km".
  static const double climbAheadKm = 2.0;

  /// An eating cue due within this window of a climb start is pulled
  /// forward onto the flat. [DESIGN]
  static const Duration climbPullForward = Duration(minutes: 20);

  /// What counts as a climb on an imported route. [DESIGN]
  static const double climbMinGainM = 30;
  static const double climbMinAvgGrade = 0.03;

  /// Climb per kilometre above which a ride is treated as hard.
  /// [BLUEPRINT] "A climb-heavy or hard ride raises it by one step".
  /// [DESIGN] 15 m of climbing per km.
  static const double climbHeavyMPerKm = 15;

  /// No eating cue when the ride is expected to end within this long: food
  /// eaten as you roll home does nothing for the ride. [DESIGN]
  static const Duration noEatNearEnd = Duration(minutes: 10);

  /// No sip check in the last few minutes either. [DESIGN]
  static const Duration noDrinkNearEnd = Duration(minutes: 5);

  /// Once a ride has run this far past its plan the engine stops assuming
  /// it is about to end and resumes normal cues. [DESIGN]
  static const Duration overrunGrace = Duration(minutes: 5);

  /// A gap this long between engine ticks means the phone suspended the app.
  /// [BLUEPRINT] "a watchdog cue if the timer stalls". [DESIGN] one minute.
  static const Duration stallGap = Duration(minutes: 1);

  // ---------------------------------------------------------------------
  // Review
  // ---------------------------------------------------------------------
  // [DESIGN] The fueling score is a FuelCue invention: a weighted blend of
  // how much of the carbohydrate plan, the drink plan and the cues the rider
  // completed. It is a habit score, not a physiological measurement.
  static const double scoreWeightCarbs = 0.50;
  static const double scoreWeightFluid = 0.35;
  static const double scoreWeightCues = 0.15;

  /// Drinking up to this multiple of the plan still scores full marks; more
  /// than that is scored down, because overdrinking is not a virtue.
  /// [DESIGN], following NATA 2017's "never drink more than you sweat".
  static const double overdrinkTolerance = 1.25;

  /// A "fully fueled" ride, for the streak counter. [DESIGN]
  static const int fullyFueledScore = 80;
  static const double fullyFueledCarbShare = 0.8;

  /// [BLUEPRINT] "Three rides in a row below half the carbohydrate target
  /// raises a gentle flag."
  static const int underFuelingRides = 3;
  static const double underFuelingShare = 0.5;

  /// [BLUEPRINT] "The app shows a 7 day average".
  static const int weightTrendDays = 7;
}
