// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'FuelCue';

  @override
  String get tagline =>
      'Your phone tells you when to eat and drink, so you finish the long ride strong.';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionSave => 'Save';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionAdd => 'Add';

  @override
  String get actionClose => 'Close';

  @override
  String get actionRetry => 'Try again';

  @override
  String get actionYes => 'Yes';

  @override
  String get actionNo => 'No';

  @override
  String get actionDone => 'Done';

  @override
  String get actionLater => 'Later';

  @override
  String get actionSkip => 'Skip';

  @override
  String get fieldRequired => 'Required';

  @override
  String get fieldNumber => 'Enter a number';

  @override
  String fieldRange(String min, String max) {
    return 'Enter a value from $min to $max';
  }

  @override
  String fieldDecimals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Use at most $count digits after the point',
      one: 'Use at most 1 digit after the point',
    );
    return '$_temp0';
  }

  @override
  String get fieldNoAngleBrackets => 'Leave out the < and > signs';

  @override
  String unitMinutes(String n) {
    return '$n min';
  }

  @override
  String unitHoursMinutes(String h, String m) {
    return '$h h $m min';
  }

  @override
  String unitKm(String n) {
    return '$n km';
  }

  @override
  String unitMl(String n) {
    return '$n mL';
  }

  @override
  String unitGrams(String n) {
    return '$n g';
  }

  @override
  String get consentTitle => 'Before you ride';

  @override
  String get disclaimerTitle => 'Not medical advice';

  @override
  String get disclaimerBody =>
      'FuelCue gives general sports nutrition guidance, not medical advice. If you have diabetes, a kidney or heart condition, or are pregnant, set your plan with your doctor.';

  @override
  String get privacyTitle => 'What FuelCue keeps, and why';

  @override
  String get privacyPoint1 =>
      'Your weight, sweat tests, ride plans and what you ate and drank, and your maximum heart rate if you add it. That is what the coaching is built from.';

  @override
  String get privacyBirthYear =>
      'Your birth year, only to check that you are 18 or older.';

  @override
  String get privacyPoint2 =>
      'It is stored encrypted on this phone, and the whole app works with no signal.';

  @override
  String get privacyPoint3 =>
      'Your GPS track stays on this phone unless you turn on route backup.';

  @override
  String get privacyPoint4 =>
      'If you sign in, your data is copied to your account so you can get it back. You can export or delete all of it in Settings at any time.';

  @override
  String get consentAdult => 'I am 18 or older';

  @override
  String get consentAgree =>
      'I understand, and I agree to FuelCue keeping this data';

  @override
  String get consentRenewIntro =>
      'FuelCue now tells you more about what it keeps. Please read it again and agree to carry on.';

  @override
  String get setupTitle => 'About you';

  @override
  String get setupIntro => 'Two numbers are enough to start.';

  @override
  String get weightLabel => 'Body weight (kg)';

  @override
  String get weightHelp =>
      'Used to estimate your energy use and to check your sweat test.';

  @override
  String get birthYearLabel => 'Birth year';

  @override
  String get birthYearHelp => 'Only used to check that you are 18 or older.';

  @override
  String get experienceLabel => 'Long rides';

  @override
  String get experienceBeginner => 'New to long rides';

  @override
  String get experienceIntermediate => 'I ride long regularly';

  @override
  String get languageLabel => 'Language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTagalog => 'Tagalog';

  @override
  String get setupFinish => 'Start using FuelCue';

  @override
  String get navHome => 'Home';

  @override
  String get navBaon => 'Baon';

  @override
  String get navRides => 'Rides';

  @override
  String get navProfile => 'Profile';

  @override
  String get navSettings => 'Settings';

  @override
  String get homePlanRide => 'Plan a ride';

  @override
  String get homePlanRideHint =>
      'Tell FuelCue the ride. It works out what to eat and drink, and when.';

  @override
  String get homePlanRideBusy =>
      'Finish the ride in progress before you plan the next one.';

  @override
  String get homeSavedPlans => 'Saved plans';

  @override
  String get homeResumeTitle => 'You have a ride in progress';

  @override
  String homeResumeBody(String when) {
    return 'Started $when.';
  }

  @override
  String get homeResume => 'Resume';

  @override
  String get homeEndRide => 'End it';

  @override
  String homeStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fully fueled rides in a row',
      one: '1 fully fueled ride in a row',
    );
    return '$_temp0';
  }

  @override
  String get homeNoRides => 'No rides yet. Plan your first one.';

  @override
  String get homeLastRides => 'Recent rides';

  @override
  String get homeSweatPrompt =>
      'Your drinking target is an estimate. A sweat test makes it yours.';

  @override
  String get homeSweatPromptAction => 'Run a sweat test';

  @override
  String get homeUnderFueling =>
      'On your last three rides you ate under half your carb target. Eating enough is what gets you home strong.';

  @override
  String get homeHighCarbOffer =>
      'You have handled 60 g per hour well three times. You can allow up to 90 g per hour for long, hard rides in Profile.';

  @override
  String get weightTrendTitle => 'Weight, 7-day average';

  @override
  String get weightTrendEmpty =>
      'Log your morning weight to see a trend. Single readings swing with water.';

  @override
  String get weightLogToday => 'Log today\'s weight';

  @override
  String weightValue(String kg) {
    return '$kg kg';
  }

  @override
  String get planTitle => 'Plan a ride';

  @override
  String get planName => 'Ride name';

  @override
  String get planNameDefault => 'My ride';

  @override
  String get planDistance => 'Distance (km)';

  @override
  String get planClimb => 'Climbing (m)';

  @override
  String get planDuration => 'Planned riding time';

  @override
  String get planHours => 'Hours';

  @override
  String get planMinutes => 'Minutes';

  @override
  String get planDurationError =>
      'Plan a ride between 15 minutes and 12 hours.';

  @override
  String get planStart => 'Start time';

  @override
  String get planIntensity => 'How hard will it feel?';

  @override
  String get intensityEasy => 'Easy';

  @override
  String get intensityModerate => 'Steady';

  @override
  String get intensityHard => 'Hard';

  @override
  String get planBottles => 'Bottles';

  @override
  String get planBottleSize => 'Bottle size (mL)';

  @override
  String get planRoute => 'Route';

  @override
  String get planImportGpx => 'Import a GPX file';

  @override
  String planGpxLoaded(String km, String climb) {
    return '$km km with $climb m of climbing';
  }

  @override
  String planGpxTooLong(String max) {
    return 'FuelCue plans rides up to $max km, so this plan uses $max km.';
  }

  @override
  String get planGpxFailed => 'FuelCue could not read that GPX file.';

  @override
  String get planGpxPrivacy =>
      'Only distance and elevation are kept from the file. The coordinates are not.';

  @override
  String get planHeat => 'Heat';

  @override
  String get planHeatFetch => 'Check the forecast';

  @override
  String get planHeatPrivacy =>
      'Sends your location rounded to about 11 km, once, to ask for the forecast. Nothing else is sent.';

  @override
  String get planHeatFailed =>
      'No forecast right now. The plan will assume a normal warm day.';

  @override
  String get planHeatNoLocation =>
      'FuelCue could not get your location. Enter the heat index yourself, or leave it blank.';

  @override
  String get planHeatStale =>
      'You changed the start time or the length of the ride, so the forecast no longer fits. Check the forecast again.';

  @override
  String get planHeatManual => 'Heat index (°C), if you know it';

  @override
  String planHeatLoaded(String c) {
    return 'Forecast loaded: up to $c°C';
  }

  @override
  String get planPack => 'What are you bringing?';

  @override
  String get planPackHint =>
      'Optional. If you tell FuelCue, the cues name your food.';

  @override
  String get planSeeBrief => 'See my plan';

  @override
  String get bandNone => 'Not hot';

  @override
  String get bandCaution => 'Caution';

  @override
  String get bandExtremeCaution => 'Extreme caution';

  @override
  String get bandDanger => 'Danger';

  @override
  String get bandExtremeDanger => 'Extreme danger';

  @override
  String get briefTitle => 'Pre-ride brief';

  @override
  String briefHeatUpTo(String c) {
    return 'Heat index up to $c°C';
  }

  @override
  String get briefHeatAssumed =>
      'No forecast. Planned as a normal warm day, about 30°C.';

  @override
  String get briefHeatMoved =>
      'You are starting at a different time from the plan, and the forecast does not cover the ride from now, so FuelCue dropped it. For a new forecast, go back, set the start time to now, and tap Check the forecast. Or start without it.';

  @override
  String get briefEatTitle => 'Eat';

  @override
  String briefEatPerHour(String g) {
    return '$g g of carbs per hour';
  }

  @override
  String briefEatRhythm(String g, String min) {
    return '$g g every $min minutes. First bite at minute $min.';
  }

  @override
  String get briefNoEat => 'Under an hour: water is enough.';

  @override
  String get briefRaisedForClimbing =>
      'Planned one step harder because of the climbing.';

  @override
  String get briefDrinkTitle => 'Drink';

  @override
  String briefDrinkPerHour(String ml) {
    return 'About $ml mL per hour';
  }

  @override
  String briefDrinkRhythm(String min) {
    return 'A sip check every $min minutes.';
  }

  @override
  String briefDrinkRises(String ml) {
    return 'Rises to $ml mL per hour as it gets hotter.';
  }

  @override
  String get briefSweatEstimate => 'Estimate. A sweat test makes it yours.';

  @override
  String briefSweatMeasured(String rate, String test) {
    return 'About $rate L of sweat an hour in this heat, from your sweat test on $test.';
  }

  @override
  String briefSweatMeasuredTwo(String rate, String first, String second) {
    return 'About $rate L of sweat an hour in this heat, the average of your sweat tests on $first and $second.';
  }

  @override
  String briefSweatMeasuredUnnamed(String rate) {
    return 'About $rate L of sweat an hour in this heat, from your sweat tests.';
  }

  @override
  String briefSweatTestHeat(String date, String heat) {
    return '$date at a heat index of $heat °C';
  }

  @override
  String get briefPackTitle => 'Pack';

  @override
  String briefPackBottles(int count, String ml) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bottles',
      one: '1 bottle',
      zero: 'No bottles',
    );
    return '$_temp0 ($ml mL in total)';
  }

  @override
  String briefPackFluidTotal(String ml) {
    return 'You will drink about $ml mL.';
  }

  @override
  String briefPackCarbs(String g) {
    return '$g g of carbs to eat in total';
  }

  @override
  String briefPackShort(String packed, String missing) {
    return 'You packed $packed g. Bring $missing g more.';
  }

  @override
  String get briefPackEnough => 'That covers the plan.';

  @override
  String briefPackMore(String food) {
    return 'Not quite enough for this plan. Also bring $food.';
  }

  @override
  String get briefPackSuggested =>
      'You did not choose food in the planner, so this is FuelCue\'s suggestion. The cues will name these foods.';

  @override
  String briefPackElectrolytes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count electrolyte servings',
      one: '1 electrolyte serving',
    );
    return '$_temp0';
  }

  @override
  String briefRefill(String time, String km) {
    return 'Refill around $time, near km $km';
  }

  @override
  String briefEnergy(String low, String high) {
    return 'About $low to $high kcal';
  }

  @override
  String get briefEnergyNote =>
      'A range, because wind and drafting cannot be seen.';

  @override
  String get briefScheduleTitle => 'What the ride will tell you';

  @override
  String get briefWarnDanger =>
      'It will be dangerously hot. Start earlier if you can, ride easier, and plan your shade stops.';

  @override
  String get briefWarnExtremeDanger =>
      'Extreme danger heat. FuelCue advises against riding at this time.';

  @override
  String briefWarnEarlierStart(int count, String c) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Starting $count hours earlier',
      one: 'Starting 1 hour earlier',
    );
    return '$_temp0 keeps the ride at $c°C or below.';
  }

  @override
  String get briefWarnBodyMass =>
      'Even drinking to plan, you may sweat out more than 2% of your body weight. Ride easier or shorter if you can.';

  @override
  String get briefWarnPlainWater =>
      'Over 4 hours: do not drink only plain water. Add electrolytes or eat something salty.';

  @override
  String get briefWarnHighCarb =>
      '90 g per hour is a lot for the stomach. Mix your sources: a carb drink plus food.';

  @override
  String get briefWarnNoBottles =>
      'No bottles entered, so FuelCue cannot warn you when water runs low.';

  @override
  String get briefStart => 'Start ride';

  @override
  String get briefSave => 'Save for later';

  @override
  String get briefSaved => 'Plan saved.';

  @override
  String get briefBatteryTitle => 'Battery';

  @override
  String briefBatteryUse(String low, String high) {
    return 'This ride may use about $low–$high% of a full charge.';
  }

  @override
  String get briefBatteryUseFull =>
      'This ride may need more than a full charge.';

  @override
  String get briefBatteryScreenOn =>
      'The screen stays on for the whole ride, which uses the most battery. You can turn that off in Settings: voice and vibration still work.';

  @override
  String briefBatteryLow(String level) {
    return 'Your phone is at $level%. That may not last the ride: charge it first, or bring a power bank.';
  }

  @override
  String get briefBatteryNote =>
      'A rough guess, not a measurement. Older phones and a bright screen use more.';

  @override
  String get rideTime => 'Ride time';

  @override
  String get rideDistance => 'Distance';

  @override
  String get rideFuel => 'Fuel';

  @override
  String get rideWater => 'Water';

  @override
  String get ridePaused => 'Stopped';

  @override
  String get rideHold => 'Going downhill. Cues wait until it is safe.';

  @override
  String get rideNoGps => 'No GPS. Running as a timer.';

  @override
  String get rideGpsOff => 'Location is off. Running as a timer.';

  @override
  String get rideGpsApproximate =>
      'Only approximate location. Running as a timer.';

  @override
  String get rideGpsRefused => 'Location not allowed. Running as a timer.';

  @override
  String get rideWaiting => 'Nothing to do right now. Keep riding.';

  @override
  String get rideNextEat => 'Next bite';

  @override
  String get rideNextDrink => 'Next sips';

  @override
  String get rideFuelNote => 'A picture to learn from, not a measurement.';

  @override
  String rideFuelLevel(String level) {
    String _temp0 = intl.Intl.selectLogic(level, {
      'empty': 'nearly empty',
      'quarter': 'about a quarter full',
      'half': 'about half full',
      'threeQuarters': 'about three quarters full',
      'other': 'nearly full',
    });
    return '$_temp0';
  }

  @override
  String rideDrunk(String drunk, String plan) {
    return 'Drunk $drunk of $plan mL';
  }

  @override
  String get rideIAte => 'I ate';

  @override
  String get rideIDrank => 'I drank';

  @override
  String get rideRefilled => 'Refilled';

  @override
  String get rideSymptom => 'Cramps or dizzy';

  @override
  String get rideEnd => 'End ride';

  @override
  String get rideEndTitle => 'End this ride?';

  @override
  String get rideEndSave => 'End and review';

  @override
  String get rideEndDiscard => 'Discard this ride';

  @override
  String get rideKeepGoing => 'Keep riding';

  @override
  String get rideExtremeBanner =>
      'Extreme danger heat. Stop riding and get to shade.';

  @override
  String get rideLogFoodTitle => 'What did you eat?';

  @override
  String get rideLogCarbs => 'Carbs (g)';

  @override
  String get rideLogDrinkTitle => 'How much did you drink?';

  @override
  String get rideNotificationTitle => 'FuelCue is coaching your ride';

  @override
  String get rideNotificationBody => 'Cues will come by voice and vibration.';

  @override
  String get rideChannelName => 'Ride in progress';

  @override
  String get rideChannelDescription =>
      'Shows while FuelCue is coaching a ride, so the coaching keeps going with the screen off.';

  @override
  String get cueChannelName => 'Ride cues';

  @override
  String get cueChannelDescription => 'When to eat, drink and cool down.';

  @override
  String get ridePermissionLocation =>
      'Without location, FuelCue runs as a timer: no distance, no descent hold, no auto-pause.';

  @override
  String get checkTitle => 'Before you ride';

  @override
  String get checkIntro =>
      'A few things on your phone help FuelCue coach you. You can still ride without them.';

  @override
  String get checkLocationTitle => 'Location';

  @override
  String get checkLocationReady =>
      'Location is on. FuelCue measures distance and climbing, and pauses when you stop.';

  @override
  String get checkLocationNotAsked =>
      'FuelCue uses your location only during a ride, and it stays on this phone.';

  @override
  String get checkLocationAllow => 'Allow location';

  @override
  String get checkLocationOff => 'Location is switched off on this phone.';

  @override
  String get checkLocationTurnOn => 'Turn on location';

  @override
  String get checkLocationBlocked =>
      'Location is blocked for FuelCue. In Settings, open Permissions, then Location, and choose \"Allow only while using the app\".';

  @override
  String get checkLocationApproximate =>
      'FuelCue only has your approximate location, which is too rough to measure a ride. Turn on \"Use precise location\".';

  @override
  String get checkLocationPrecise => 'Allow precise location';

  @override
  String get checkLocationUnavailable =>
      'This phone cannot give FuelCue a location.';

  @override
  String get checkOpenSettings => 'Open Settings';

  @override
  String get checkNotificationsTitle => 'Notifications';

  @override
  String get checkNotificationsReady =>
      'Cues also show on the lock screen, with buttons to answer them.';

  @override
  String get checkNotificationsOff =>
      'Notifications are off. Cues will not show on the lock screen, and you cannot answer them there. Voice and vibration still work.';

  @override
  String get checkNotificationsAllow => 'Allow notifications';

  @override
  String get checkBatteryTitle => 'Battery';

  @override
  String get checkBatteryBody =>
      'Some phones stop apps in the background to save battery, even in the middle of a ride. Then the cues stop. To keep them coming with the screen off, let FuelCue run without battery limits.';

  @override
  String get checkBatterySteps =>
      'On the next screen, find FuelCue and choose \"Don\'t optimise\" or \"Unrestricted\". Some phones call it \"No restrictions\".';

  @override
  String get checkBatteryOpen => 'Open battery settings';

  @override
  String get checkBatteryOnce =>
      'You only see this once. It is also in Settings.';

  @override
  String get checkBatteryReady => 'FuelCue may run in the background.';

  @override
  String get checkStart => 'Start ride';

  @override
  String get checkStartTimer => 'Start as a timer';

  @override
  String get catchUpTitle => 'While you are stopped';

  @override
  String get catchUpRefill => 'Refill your bottles';

  @override
  String catchUpDrink(String ml, String sips) {
    return 'Drink $ml mL, about $sips';
  }

  @override
  String catchUpEat(String what) {
    return 'Eat $what';
  }

  @override
  String get catchUpElectrolytes => 'Add electrolytes to your bottle';

  @override
  String get catchUpCoolDown => 'Cool down in the shade';

  @override
  String catchUpSpoken(String items) {
    return 'While you are stopped: $items';
  }

  @override
  String get catchUpAllDone => 'All done';

  @override
  String get cueTitleDrink => 'Drink';

  @override
  String get cueTitleEat => 'Eat';

  @override
  String get cueTitleDrinkEat => 'Drink and eat';

  @override
  String get cueTitleHeat => 'Heat warning';

  @override
  String get cueTitleCoolDown => 'Stop and cool down';

  @override
  String get cueTitleShade => 'Shade stop';

  @override
  String get cueTitleRefill => 'Refill';

  @override
  String get cueTitleInfo => 'Heads up';

  @override
  String cueDrink(String sips) {
    return 'Sip check. $sips.';
  }

  @override
  String get sipsOne => '1 big sip';

  @override
  String sipsMany(String sips) {
    return '$sips big sips';
  }

  @override
  String get cueElectrolytes => 'Add electrolytes to your next bottle.';

  @override
  String cueEat(String what) {
    return 'Eat now: $what.';
  }

  @override
  String cueFirstBite(String what) {
    return 'First bite. $what now, so you are not empty at hour two.';
  }

  @override
  String cueClimbAhead(String what) {
    return 'Climb ahead. Eat now while it is still flat: $what.';
  }

  @override
  String cueTankLow(String what) {
    return 'You are running low. Eat now: $what.';
  }

  @override
  String cueDrinkAndEat(String sips, String what) {
    return 'Drink and eat. $sips, then $what.';
  }

  @override
  String cueReminder(String text) {
    return 'Reminder. $text';
  }

  @override
  String get cueRefill =>
      'You are nearly out of water. Refill at the next store.';

  @override
  String cueRefillKm(String km) {
    return 'You are nearly out of water with $km km to go. Refill at the next store.';
  }

  @override
  String get cueRefillEmpty =>
      'Your bottles are empty. Stop and refill before you ride on.';

  @override
  String get cueHeatDanger =>
      'It is very hot. Slow down, find shade in the next 10 minutes.';

  @override
  String get cueHeatExtreme =>
      'Extreme danger heat. Stop riding and get to shade now.';

  @override
  String get cueCoolDown =>
      'Stop and cool down. Get into shade, drink, and pour water on your head and neck. If you do not feel better in a few minutes, get help.';

  @override
  String get cueShade =>
      'Shade stop. Find shade and cool down for a few minutes.';

  @override
  String get cueMissedMeals =>
      'You have missed two. Eat at the next safe spot or the last hour will hurt.';

  @override
  String get cuePlainWater =>
      'Four hours in. Do not drink only plain water: add electrolytes or eat something salty.';

  @override
  String get cueWatchdog =>
      'FuelCue was paused by your phone and is back. Check where you are on your plan.';

  @override
  String cueWhatGrams(String g) {
    return 'about $g g of carbs';
  }

  @override
  String portionHalf(String an, String food) {
    String _temp0 = intl.Intl.selectLogic(an, {
      'yes': 'half an $food',
      'other': 'half a $food',
    });
    return '$_temp0';
  }

  @override
  String portionOne(String food) {
    return 'one $food';
  }

  @override
  String portionOneAndHalf(String foods) {
    return 'one and a half $foods';
  }

  @override
  String portionMany(String n, String foods) {
    return '$n $foods';
  }

  @override
  String portionManyAndHalf(String n, String foods) {
    return '$n and a half $foods';
  }

  @override
  String portionUnitOf(String unit, String food) {
    return '$unit of $food';
  }

  @override
  String get portionServing => 'serving';

  @override
  String get portionSelfUnits => 'piece, pc, medium, small, large, whole, item';

  @override
  String get portionNamesAsTheyAre =>
      'suman, pandesal, puto, biko, turon, hopia, kamote, bibingka, kakanin, kutsinta, palitaw, maruya, ensaymada, lumpia, siopao, ginataan, champorado';

  @override
  String get reviewTitle => 'Ride review';

  @override
  String get reviewScore => 'Fueling score';

  @override
  String get reviewFullyFueled => 'Fully fueled';

  @override
  String get reviewCarbs => 'Carbs';

  @override
  String get reviewFluid => 'Fluid';

  @override
  String get reviewCues => 'Cues done';

  @override
  String reviewOf(String actual, String plan) {
    return '$actual of $plan';
  }

  @override
  String get reviewEnergy => 'Energy used';

  @override
  String get reviewLessonTitle => 'One thing to take from this ride';

  @override
  String get reviewRecoveryTitle => 'Now eat a proper meal';

  @override
  String get reviewRecoveryBody =>
      'Within the next hour, have a normal meal: rice or bread, something with protein such as egg, chicken, fish or tofu, and keep drinking until your thirst settles. After a long ride is not the time to cut food.';

  @override
  String get lessonHeatSymptoms =>
      'You reported cramps or dizziness. Next time start earlier, ride easier in the heat, and drink from the first cue.';

  @override
  String get lessonRanDry =>
      'Your bottles ran dry with riding still to do. Carry more, or plan a refill stop.';

  @override
  String get lessonSkippedFirstBite =>
      'You skipped the first bite. Eating early is what keeps the last hour strong.';

  @override
  String get lessonAteTooLittle =>
      'You ate less than half your target. Pack food you like, and eat at every cue.';

  @override
  String get lessonDrankTooLittle =>
      'You drank well under your plan. Take the sips even before you feel thirsty.';

  @override
  String get lessonDrankTooMuch =>
      'You drank far more than planned. More is not better: drink to the cues.';

  @override
  String get lessonFadedLate =>
      'You fueled well early, then stopped. The second half is when it matters most.';

  @override
  String get lessonFullyFueled =>
      'Fully fueled. That is how you finish strong.';

  @override
  String get lessonAlmostThere =>
      'Close. A few more cues done and this ride is fully fueled.';

  @override
  String get reviewAskEnergy => 'Did you run out of energy?';

  @override
  String get reviewAskStomach => 'Any stomach trouble?';

  @override
  String get reviewFinish => 'Done';

  @override
  String get reviewTimeline => 'What happened';

  @override
  String get statusDone => 'Done';

  @override
  String get statusAssumed => 'Counted as done';

  @override
  String get statusLater => 'Later';

  @override
  String get statusSkipped => 'Skipped';

  @override
  String get statusMissed => 'Missed';

  @override
  String get statusPending => 'Open';

  @override
  String get baonTitle => 'Baon library';

  @override
  String get baonApproximate =>
      'These values are approximate. Check the label of what you actually buy.';

  @override
  String get baonMine => 'Your own';

  @override
  String get baonBuiltIn => 'Common ride food';

  @override
  String get baonAdd => 'Add your own';

  @override
  String get baonEdit => 'Edit food';

  @override
  String get baonName => 'Name';

  @override
  String get baonPortion => 'One portion is (for example: 1 piece)';

  @override
  String get baonCarbs => 'Carbs in one portion (g)';

  @override
  String get baonSodium => 'Sodium in one portion (mg)';

  @override
  String get baonFluid => 'Fluid in one portion (mL)';

  @override
  String get baonIsDrink => 'This is a drink';

  @override
  String baonCarbsLine(String g, String portion) {
    return '$g g carbs per $portion';
  }

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileMaxHr => 'Max heart rate (optional)';

  @override
  String get profileHighCarb => 'Allow up to 90 g per hour';

  @override
  String get profileHighCarbLocked =>
      'Unlocks after three rides at 60 g per hour with no stomach trouble.';

  @override
  String get profileHighCarbNote => 'Only used on hard rides over three hours.';

  @override
  String get sweatTitle => 'Sweat tests';

  @override
  String get sweatNone =>
      'No sweat test yet. FuelCue is guessing from the heat.';

  @override
  String get sweatRun => 'Run a sweat test';

  @override
  String get sweatStep1 =>
      'Weigh yourself right before the ride, wearing as little as you can.';

  @override
  String get sweatStep2 =>
      'Ride for about an hour. Keep track of how much you drink.';

  @override
  String get sweatStep3 =>
      'Dry off and weigh yourself again, wearing the same.';

  @override
  String get sweatBefore => 'Weight before (kg)';

  @override
  String get sweatAfter => 'Weight after (kg)';

  @override
  String get sweatDrunk => 'Fluid drunk (mL)';

  @override
  String get sweatUrine => 'Urine passed (mL), if any';

  @override
  String get sweatDuration => 'Riding time (minutes)';

  @override
  String get sweatHeat => 'Heat index during the ride (°C), if you know it';

  @override
  String sweatResult(String rate) {
    return 'Your sweat rate: $rate L per hour';
  }

  @override
  String sweatLoss(String pct) {
    return 'You finished $pct% lighter than you started.';
  }

  @override
  String sweatImplausible(String rate) {
    return '$rate L per hour does not look right. Check the numbers and try again.';
  }

  @override
  String get sweatTooShort => 'Ride at least 30 minutes for a useful test.';

  @override
  String sweatRateLine(String rate) {
    return '$rate L/h';
  }

  @override
  String get historyTitle => 'Rides';

  @override
  String get historyEmpty => 'Finished rides appear here.';

  @override
  String historyScore(String score) {
    return 'Score $score';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsCues => 'Cues';

  @override
  String get settingsConfirm => 'When I do not tap a cue';

  @override
  String get settingsConfirmAssume => 'Count it as done after 3 minutes';

  @override
  String get settingsConfirmTap => 'Only count it if I tap Done';

  @override
  String get settingsVoice => 'Voice';

  @override
  String get settingsVibration => 'Vibration';

  @override
  String get settingsKeepScreenOn => 'Keep the screen on during a ride';

  @override
  String get settingsKeepScreenOnNote =>
      'Off saves battery. Voice and vibration still work with the screen off.';

  @override
  String get settingsBattery => 'Run in the background during a ride';

  @override
  String get settingsBatteryOk =>
      'Allowed. Your phone should not stop FuelCue mid-ride.';

  @override
  String get settingsBatteryLimited =>
      'Your phone may stop FuelCue in the background during a ride. Tap to change it.';

  @override
  String get settingsPrivacy => 'Your data';

  @override
  String get settingsRouteBackup => 'Back up my GPS routes to my account';

  @override
  String get settingsRouteBackupNote =>
      'Off: your routes never leave this phone.';

  @override
  String get settingsExport => 'Export my data';

  @override
  String get settingsDelete => 'Delete my data';

  @override
  String get settingsDeleteTitle => 'Delete everything?';

  @override
  String get settingsDeleteBody =>
      'This permanently deletes everything FuelCue holds about you on this phone and, if you are signed in, in your account. It cannot be undone.';

  @override
  String get settingsDeleteConfirm => 'Delete everything';

  @override
  String get settingsDeleted => 'Your data has been deleted.';

  @override
  String get settingsDeleteFailed =>
      'The account could not be deleted right now, so nothing was removed. Check your connection and try again.';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsAccountOff =>
      'Backup is not set up in this build. Everything still works on this phone.';

  @override
  String get settingsSignInIntro =>
      'Sign in to back up your data and get it back on a new phone. FuelCue works fully without it.';

  @override
  String get settingsEmail => 'Email';

  @override
  String get settingsSendCode => 'Email me a code';

  @override
  String get settingsCode => 'Code from the email';

  @override
  String get settingsVerify => 'Sign in';

  @override
  String settingsSignedIn(String email) {
    return 'Signed in as $email';
  }

  @override
  String get settingsSyncNow => 'Back up now';

  @override
  String get settingsSyncOk => 'Backed up.';

  @override
  String get settingsSyncFailed =>
      'Backup did not finish. Your data is safe on this phone and will be sent next time.';

  @override
  String get settingsSignOut => 'Sign out';

  @override
  String get settingsAuthFailed =>
      'That did not work. Check the email or the code and try again.';

  @override
  String get settingsOtherAccountTitle =>
      'This phone has another account\'s data';

  @override
  String get settingsOtherAccountBody =>
      'The rides, plans and health data on this phone were backed up to a different account. Nothing is sent to this account until you choose what to do with them.';

  @override
  String get settingsOtherAccountKeep => 'Add it to this account';

  @override
  String settingsOtherAccountKeepTitle(String email) {
    return 'Add this phone\'s data to $email?';
  }

  @override
  String get settingsOtherAccountKeepBody =>
      'Everything on this phone, including what was recorded for the other account, will be backed up to this account. Only do this if it is all yours.';

  @override
  String get settingsOtherAccountKeepConfirm => 'Add it';

  @override
  String get settingsOtherAccountRemove => 'Remove this phone\'s data';

  @override
  String get settingsRemoveTitle => 'Remove this phone\'s data?';

  @override
  String get settingsRemoveBody =>
      'Your profile, rides, plans, foods and weight are deleted from this phone. Backups stay in their accounts. This account\'s backup then comes down to this phone.';

  @override
  String get settingsRemoveConfirm => 'Remove';

  @override
  String get settingsSignOutTitle => 'Sign out?';

  @override
  String get settingsSignOutBody => 'Your backup stays in your account.';

  @override
  String get settingsSignOutRemove => 'Also remove this phone\'s data';

  @override
  String get settingsSignOutRemoveNote =>
      'Do this if someone else will use this phone.';

  @override
  String get settingsSignOutFailed =>
      'You could not be signed out right now, so nothing was removed. Check your connection and try again.';

  @override
  String get settingsSignOutRemoveFailed =>
      'You are signed out, but this phone\'s data could not be removed. Tap Delete my data to try again.';

  @override
  String get settingsOtherAccountRideOpen =>
      'Finish your ride first. Then you can add this phone\'s data to this account.';

  @override
  String get settingsRideEnds =>
      'You have a ride in progress. It will be ended and deleted, and it is not in any backup.';

  @override
  String get settingsRemoveFailed =>
      'This phone\'s data could not all be removed. Tap Remove this phone\'s data to try again.';

  @override
  String settingsSyncRefused(String items) {
    return 'Backed up, except what the server would not accept. It stays on this phone: $items.';
  }

  @override
  String settingsSyncHeldBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count items are kept only on this phone: the server would not accept them.',
      one: '1 item is kept only on this phone: the server would not accept it.',
    );
    return '$_temp0';
  }

  @override
  String get syncItemProfile => 'profile';

  @override
  String get syncItemSweatTest => 'sweat test';

  @override
  String get syncItemFood => 'food';

  @override
  String get syncItemPlan => 'ride plan';

  @override
  String get syncItemPlanItem => 'packed food';

  @override
  String get syncItemRide => 'ride';

  @override
  String get syncItemCue => 'reminder';

  @override
  String get syncItemIntake => 'eating or drinking log';

  @override
  String get syncItemWeight => 'weight';

  @override
  String get syncItemRoute => 'GPS route';

  @override
  String get settingsAbout => 'About FuelCue';

  @override
  String get settingsSources =>
      'Targets follow published sports nutrition guidance (Jeukendrup 2014; NATA 2017) and PAGASA heat index bands. They are conservative starting points, not a prescription.';
}
