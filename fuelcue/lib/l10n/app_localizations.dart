import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tl'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'FuelCue'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Your phone tells you when to eat and drink, so you finish the long ride strong.'**
  String get tagline;

  /// No description provided for @actionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @actionAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get actionAdd;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionRetry;

  /// No description provided for @actionYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get actionYes;

  /// No description provided for @actionNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get actionNo;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @actionLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get actionLater;

  /// No description provided for @actionSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get actionSkip;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get fieldRequired;

  /// No description provided for @fieldNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get fieldNumber;

  /// No description provided for @fieldRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a value from {min} to {max}'**
  String fieldRange(String min, String max);

  /// No description provided for @fieldDecimals.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Use at most 1 digit after the point} other{Use at most {count} digits after the point}}'**
  String fieldDecimals(int count);

  /// No description provided for @fieldNoAngleBrackets.
  ///
  /// In en, this message translates to:
  /// **'Leave out the < and > signs'**
  String get fieldNoAngleBrackets;

  /// No description provided for @unitMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String unitMinutes(String n);

  /// No description provided for @unitHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{h} h {m} min'**
  String unitHoursMinutes(String h, String m);

  /// No description provided for @unitKm.
  ///
  /// In en, this message translates to:
  /// **'{n} km'**
  String unitKm(String n);

  /// No description provided for @unitMl.
  ///
  /// In en, this message translates to:
  /// **'{n} mL'**
  String unitMl(String n);

  /// No description provided for @unitGrams.
  ///
  /// In en, this message translates to:
  /// **'{n} g'**
  String unitGrams(String n);

  /// No description provided for @consentTitle.
  ///
  /// In en, this message translates to:
  /// **'Before you ride'**
  String get consentTitle;

  /// No description provided for @disclaimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Not medical advice'**
  String get disclaimerTitle;

  /// No description provided for @disclaimerBody.
  ///
  /// In en, this message translates to:
  /// **'FuelCue gives general sports nutrition guidance, not medical advice. If you have diabetes, a kidney or heart condition, or are pregnant, set your plan with your doctor.'**
  String get disclaimerBody;

  /// No description provided for @privacyTitle.
  ///
  /// In en, this message translates to:
  /// **'What FuelCue keeps, and why'**
  String get privacyTitle;

  /// No description provided for @privacyPoint1.
  ///
  /// In en, this message translates to:
  /// **'Your weight, sweat tests, ride plans and what you ate and drank, and your maximum heart rate if you add it. That is what the coaching is built from.'**
  String get privacyPoint1;

  /// No description provided for @privacyBirthYear.
  ///
  /// In en, this message translates to:
  /// **'Your birth year, only to check that you are 18 or older.'**
  String get privacyBirthYear;

  /// No description provided for @privacyPoint2.
  ///
  /// In en, this message translates to:
  /// **'It is stored encrypted on this phone, and the whole app works with no signal.'**
  String get privacyPoint2;

  /// No description provided for @privacyPoint3.
  ///
  /// In en, this message translates to:
  /// **'Your GPS track stays on this phone unless you turn on route backup.'**
  String get privacyPoint3;

  /// No description provided for @privacyPoint4.
  ///
  /// In en, this message translates to:
  /// **'If you sign in, your data is copied to your account so you can get it back. You can export or delete all of it in Settings at any time.'**
  String get privacyPoint4;

  /// No description provided for @consentAdult.
  ///
  /// In en, this message translates to:
  /// **'I am 18 or older'**
  String get consentAdult;

  /// No description provided for @consentAgree.
  ///
  /// In en, this message translates to:
  /// **'I understand, and I agree to FuelCue keeping this data'**
  String get consentAgree;

  /// No description provided for @consentRenewIntro.
  ///
  /// In en, this message translates to:
  /// **'FuelCue now tells you more about what it keeps. Please read it again and agree to carry on.'**
  String get consentRenewIntro;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'About you'**
  String get setupTitle;

  /// No description provided for @setupIntro.
  ///
  /// In en, this message translates to:
  /// **'Two numbers are enough to start.'**
  String get setupIntro;

  /// No description provided for @weightLabel.
  ///
  /// In en, this message translates to:
  /// **'Body weight (kg)'**
  String get weightLabel;

  /// No description provided for @weightHelp.
  ///
  /// In en, this message translates to:
  /// **'Used to estimate your energy use and to check your sweat test.'**
  String get weightHelp;

  /// No description provided for @birthYearLabel.
  ///
  /// In en, this message translates to:
  /// **'Birth year'**
  String get birthYearLabel;

  /// No description provided for @birthYearHelp.
  ///
  /// In en, this message translates to:
  /// **'Only used to check that you are 18 or older.'**
  String get birthYearHelp;

  /// No description provided for @experienceLabel.
  ///
  /// In en, this message translates to:
  /// **'Long rides'**
  String get experienceLabel;

  /// No description provided for @experienceBeginner.
  ///
  /// In en, this message translates to:
  /// **'New to long rides'**
  String get experienceBeginner;

  /// No description provided for @experienceIntermediate.
  ///
  /// In en, this message translates to:
  /// **'I ride long regularly'**
  String get experienceIntermediate;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageTagalog.
  ///
  /// In en, this message translates to:
  /// **'Tagalog'**
  String get languageTagalog;

  /// No description provided for @setupFinish.
  ///
  /// In en, this message translates to:
  /// **'Start using FuelCue'**
  String get setupFinish;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navBaon.
  ///
  /// In en, this message translates to:
  /// **'Baon'**
  String get navBaon;

  /// No description provided for @navRides.
  ///
  /// In en, this message translates to:
  /// **'Rides'**
  String get navRides;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @homePlanRide.
  ///
  /// In en, this message translates to:
  /// **'Plan a ride'**
  String get homePlanRide;

  /// No description provided for @homePlanRideHint.
  ///
  /// In en, this message translates to:
  /// **'Tell FuelCue the ride. It works out what to eat and drink, and when.'**
  String get homePlanRideHint;

  /// No description provided for @homePlanRideBusy.
  ///
  /// In en, this message translates to:
  /// **'Finish the ride in progress before you plan the next one.'**
  String get homePlanRideBusy;

  /// No description provided for @homeSavedPlans.
  ///
  /// In en, this message translates to:
  /// **'Saved plans'**
  String get homeSavedPlans;

  /// No description provided for @homeResumeTitle.
  ///
  /// In en, this message translates to:
  /// **'You have a ride in progress'**
  String get homeResumeTitle;

  /// No description provided for @homeResumeBody.
  ///
  /// In en, this message translates to:
  /// **'Started {when}.'**
  String homeResumeBody(String when);

  /// No description provided for @homeResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get homeResume;

  /// No description provided for @homeEndRide.
  ///
  /// In en, this message translates to:
  /// **'End it'**
  String get homeEndRide;

  /// No description provided for @homeStreak.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 fully fueled ride in a row} other{{count} fully fueled rides in a row}}'**
  String homeStreak(int count);

  /// No description provided for @homeNoRides.
  ///
  /// In en, this message translates to:
  /// **'No rides yet. Plan your first one.'**
  String get homeNoRides;

  /// No description provided for @homeLastRides.
  ///
  /// In en, this message translates to:
  /// **'Recent rides'**
  String get homeLastRides;

  /// No description provided for @homeSweatPrompt.
  ///
  /// In en, this message translates to:
  /// **'Your drinking target is an estimate. A sweat test makes it yours.'**
  String get homeSweatPrompt;

  /// No description provided for @homeSweatPromptAction.
  ///
  /// In en, this message translates to:
  /// **'Run a sweat test'**
  String get homeSweatPromptAction;

  /// No description provided for @homeUnderFueling.
  ///
  /// In en, this message translates to:
  /// **'On your last three rides you ate under half your carb target. Eating enough is what gets you home strong.'**
  String get homeUnderFueling;

  /// No description provided for @homeHighCarbOffer.
  ///
  /// In en, this message translates to:
  /// **'You have handled 60 g per hour well three times. You can allow up to 90 g per hour for long, hard rides in Profile.'**
  String get homeHighCarbOffer;

  /// No description provided for @weightTrendTitle.
  ///
  /// In en, this message translates to:
  /// **'Weight, 7-day average'**
  String get weightTrendTitle;

  /// No description provided for @weightTrendEmpty.
  ///
  /// In en, this message translates to:
  /// **'Log your morning weight to see a trend. Single readings swing with water.'**
  String get weightTrendEmpty;

  /// No description provided for @weightLogToday.
  ///
  /// In en, this message translates to:
  /// **'Log today\'s weight'**
  String get weightLogToday;

  /// No description provided for @weightValue.
  ///
  /// In en, this message translates to:
  /// **'{kg} kg'**
  String weightValue(String kg);

  /// No description provided for @planTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan a ride'**
  String get planTitle;

  /// No description provided for @planName.
  ///
  /// In en, this message translates to:
  /// **'Ride name'**
  String get planName;

  /// No description provided for @planNameDefault.
  ///
  /// In en, this message translates to:
  /// **'My ride'**
  String get planNameDefault;

  /// No description provided for @planDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance (km)'**
  String get planDistance;

  /// No description provided for @planClimb.
  ///
  /// In en, this message translates to:
  /// **'Climbing (m)'**
  String get planClimb;

  /// No description provided for @planDuration.
  ///
  /// In en, this message translates to:
  /// **'Planned riding time'**
  String get planDuration;

  /// No description provided for @planHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get planHours;

  /// No description provided for @planMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get planMinutes;

  /// No description provided for @planDurationError.
  ///
  /// In en, this message translates to:
  /// **'Plan a ride between 15 minutes and 12 hours.'**
  String get planDurationError;

  /// No description provided for @planStart.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get planStart;

  /// No description provided for @planIntensity.
  ///
  /// In en, this message translates to:
  /// **'How hard will it feel?'**
  String get planIntensity;

  /// No description provided for @intensityEasy.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get intensityEasy;

  /// No description provided for @intensityModerate.
  ///
  /// In en, this message translates to:
  /// **'Steady'**
  String get intensityModerate;

  /// No description provided for @intensityHard.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get intensityHard;

  /// No description provided for @planBottles.
  ///
  /// In en, this message translates to:
  /// **'Bottles'**
  String get planBottles;

  /// No description provided for @planBottleSize.
  ///
  /// In en, this message translates to:
  /// **'Bottle size (mL)'**
  String get planBottleSize;

  /// No description provided for @planRoute.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get planRoute;

  /// No description provided for @planImportGpx.
  ///
  /// In en, this message translates to:
  /// **'Import a GPX file'**
  String get planImportGpx;

  /// No description provided for @planGpxLoaded.
  ///
  /// In en, this message translates to:
  /// **'{km} km with {climb} m of climbing'**
  String planGpxLoaded(String km, String climb);

  /// No description provided for @planGpxTooLong.
  ///
  /// In en, this message translates to:
  /// **'FuelCue plans rides up to {max} km, so this plan uses {max} km.'**
  String planGpxTooLong(String max);

  /// No description provided for @planGpxFailed.
  ///
  /// In en, this message translates to:
  /// **'FuelCue could not read that GPX file.'**
  String get planGpxFailed;

  /// No description provided for @planGpxPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Only distance and elevation are kept from the file. The coordinates are not.'**
  String get planGpxPrivacy;

  /// No description provided for @planHeat.
  ///
  /// In en, this message translates to:
  /// **'Heat'**
  String get planHeat;

  /// No description provided for @planHeatFetch.
  ///
  /// In en, this message translates to:
  /// **'Check the forecast'**
  String get planHeatFetch;

  /// No description provided for @planHeatPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Sends your location rounded to about 11 km, once, to ask for the forecast. Nothing else is sent.'**
  String get planHeatPrivacy;

  /// No description provided for @planHeatFailed.
  ///
  /// In en, this message translates to:
  /// **'No forecast right now. The plan will assume a normal warm day.'**
  String get planHeatFailed;

  /// No description provided for @planHeatNoLocation.
  ///
  /// In en, this message translates to:
  /// **'FuelCue could not get your location. Enter the heat index yourself, or leave it blank.'**
  String get planHeatNoLocation;

  /// No description provided for @planHeatStale.
  ///
  /// In en, this message translates to:
  /// **'You changed the start time or the length of the ride, so the forecast no longer fits. Check the forecast again.'**
  String get planHeatStale;

  /// No description provided for @planHeatManual.
  ///
  /// In en, this message translates to:
  /// **'Heat index (°C), if you know it'**
  String get planHeatManual;

  /// No description provided for @planHeatLoaded.
  ///
  /// In en, this message translates to:
  /// **'Forecast loaded: up to {c}°C'**
  String planHeatLoaded(String c);

  /// No description provided for @planPack.
  ///
  /// In en, this message translates to:
  /// **'What are you bringing?'**
  String get planPack;

  /// No description provided for @planPackHint.
  ///
  /// In en, this message translates to:
  /// **'Optional. If you tell FuelCue, the cues name your food.'**
  String get planPackHint;

  /// No description provided for @planSeeBrief.
  ///
  /// In en, this message translates to:
  /// **'See my plan'**
  String get planSeeBrief;

  /// No description provided for @bandNone.
  ///
  /// In en, this message translates to:
  /// **'Not hot'**
  String get bandNone;

  /// No description provided for @bandCaution.
  ///
  /// In en, this message translates to:
  /// **'Caution'**
  String get bandCaution;

  /// No description provided for @bandExtremeCaution.
  ///
  /// In en, this message translates to:
  /// **'Extreme caution'**
  String get bandExtremeCaution;

  /// No description provided for @bandDanger.
  ///
  /// In en, this message translates to:
  /// **'Danger'**
  String get bandDanger;

  /// No description provided for @bandExtremeDanger.
  ///
  /// In en, this message translates to:
  /// **'Extreme danger'**
  String get bandExtremeDanger;

  /// No description provided for @briefTitle.
  ///
  /// In en, this message translates to:
  /// **'Pre-ride brief'**
  String get briefTitle;

  /// No description provided for @briefHeatUpTo.
  ///
  /// In en, this message translates to:
  /// **'Heat index up to {c}°C'**
  String briefHeatUpTo(String c);

  /// No description provided for @briefHeatAssumed.
  ///
  /// In en, this message translates to:
  /// **'No forecast. Planned as a normal warm day, about 30°C.'**
  String get briefHeatAssumed;

  /// No description provided for @briefHeatMoved.
  ///
  /// In en, this message translates to:
  /// **'You are starting at a different time from the plan, and the forecast does not cover the ride from now, so FuelCue dropped it. For a new forecast, go back, set the start time to now, and tap Check the forecast. Or start without it.'**
  String get briefHeatMoved;

  /// No description provided for @briefEatTitle.
  ///
  /// In en, this message translates to:
  /// **'Eat'**
  String get briefEatTitle;

  /// No description provided for @briefEatPerHour.
  ///
  /// In en, this message translates to:
  /// **'{g} g of carbs per hour'**
  String briefEatPerHour(String g);

  /// No description provided for @briefEatRhythm.
  ///
  /// In en, this message translates to:
  /// **'{g} g every {min} minutes. First bite at minute {min}.'**
  String briefEatRhythm(String g, String min);

  /// No description provided for @briefNoEat.
  ///
  /// In en, this message translates to:
  /// **'Under an hour: water is enough.'**
  String get briefNoEat;

  /// No description provided for @briefRaisedForClimbing.
  ///
  /// In en, this message translates to:
  /// **'Planned one step harder because of the climbing.'**
  String get briefRaisedForClimbing;

  /// No description provided for @briefDrinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Drink'**
  String get briefDrinkTitle;

  /// No description provided for @briefDrinkPerHour.
  ///
  /// In en, this message translates to:
  /// **'About {ml} mL per hour'**
  String briefDrinkPerHour(String ml);

  /// No description provided for @briefDrinkRhythm.
  ///
  /// In en, this message translates to:
  /// **'A sip check every {min} minutes.'**
  String briefDrinkRhythm(String min);

  /// No description provided for @briefDrinkRises.
  ///
  /// In en, this message translates to:
  /// **'Rises to {ml} mL per hour as it gets hotter.'**
  String briefDrinkRises(String ml);

  /// No description provided for @briefSweatEstimate.
  ///
  /// In en, this message translates to:
  /// **'Estimate. A sweat test makes it yours.'**
  String get briefSweatEstimate;

  /// No description provided for @briefSweatMeasured.
  ///
  /// In en, this message translates to:
  /// **'About {rate} L of sweat an hour in this heat, from your sweat test on {test}.'**
  String briefSweatMeasured(String rate, String test);

  /// No description provided for @briefSweatMeasuredTwo.
  ///
  /// In en, this message translates to:
  /// **'About {rate} L of sweat an hour in this heat, the average of your sweat tests on {first} and {second}.'**
  String briefSweatMeasuredTwo(String rate, String first, String second);

  /// No description provided for @briefSweatMeasuredUnnamed.
  ///
  /// In en, this message translates to:
  /// **'About {rate} L of sweat an hour in this heat, from your sweat tests.'**
  String briefSweatMeasuredUnnamed(String rate);

  /// No description provided for @briefSweatTestHeat.
  ///
  /// In en, this message translates to:
  /// **'{date} at a heat index of {heat} °C'**
  String briefSweatTestHeat(String date, String heat);

  /// No description provided for @briefPackTitle.
  ///
  /// In en, this message translates to:
  /// **'Pack'**
  String get briefPackTitle;

  /// No description provided for @briefPackBottles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No bottles} =1{1 bottle} other{{count} bottles}} ({ml} mL in total)'**
  String briefPackBottles(int count, String ml);

  /// No description provided for @briefPackFluidTotal.
  ///
  /// In en, this message translates to:
  /// **'You will drink about {ml} mL.'**
  String briefPackFluidTotal(String ml);

  /// No description provided for @briefPackCarbs.
  ///
  /// In en, this message translates to:
  /// **'{g} g of carbs to eat in total'**
  String briefPackCarbs(String g);

  /// No description provided for @briefPackShort.
  ///
  /// In en, this message translates to:
  /// **'You packed {packed} g. Bring {missing} g more.'**
  String briefPackShort(String packed, String missing);

  /// No description provided for @briefPackEnough.
  ///
  /// In en, this message translates to:
  /// **'That covers the plan.'**
  String get briefPackEnough;

  /// No description provided for @briefPackMore.
  ///
  /// In en, this message translates to:
  /// **'Not quite enough for this plan. Also bring {food}.'**
  String briefPackMore(String food);

  /// No description provided for @briefPackSuggested.
  ///
  /// In en, this message translates to:
  /// **'You did not choose food in the planner, so this is FuelCue\'s suggestion. The cues will name these foods.'**
  String get briefPackSuggested;

  /// No description provided for @briefPackElectrolytes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 electrolyte serving} other{{count} electrolyte servings}}'**
  String briefPackElectrolytes(int count);

  /// No description provided for @briefRefill.
  ///
  /// In en, this message translates to:
  /// **'Refill around {time}, near km {km}'**
  String briefRefill(String time, String km);

  /// No description provided for @briefEnergy.
  ///
  /// In en, this message translates to:
  /// **'About {low} to {high} kcal'**
  String briefEnergy(String low, String high);

  /// No description provided for @briefEnergyNote.
  ///
  /// In en, this message translates to:
  /// **'A range, because wind and drafting cannot be seen.'**
  String get briefEnergyNote;

  /// No description provided for @briefScheduleTitle.
  ///
  /// In en, this message translates to:
  /// **'What the ride will tell you'**
  String get briefScheduleTitle;

  /// No description provided for @briefWarnDanger.
  ///
  /// In en, this message translates to:
  /// **'It will be dangerously hot. Start earlier if you can, ride easier, and plan your shade stops.'**
  String get briefWarnDanger;

  /// No description provided for @briefWarnExtremeDanger.
  ///
  /// In en, this message translates to:
  /// **'Extreme danger heat. FuelCue advises against riding at this time.'**
  String get briefWarnExtremeDanger;

  /// No description provided for @briefWarnEarlierStart.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Starting 1 hour earlier} other{Starting {count} hours earlier}} keeps the ride at {c}°C or below.'**
  String briefWarnEarlierStart(int count, String c);

  /// No description provided for @briefWarnBodyMass.
  ///
  /// In en, this message translates to:
  /// **'Even drinking to plan, you may sweat out more than 2% of your body weight. Ride easier or shorter if you can.'**
  String get briefWarnBodyMass;

  /// No description provided for @briefWarnPlainWater.
  ///
  /// In en, this message translates to:
  /// **'Over 4 hours: do not drink only plain water. Add electrolytes or eat something salty.'**
  String get briefWarnPlainWater;

  /// No description provided for @briefWarnHighCarb.
  ///
  /// In en, this message translates to:
  /// **'90 g per hour is a lot for the stomach. Mix your sources: a carb drink plus food.'**
  String get briefWarnHighCarb;

  /// No description provided for @briefWarnNoBottles.
  ///
  /// In en, this message translates to:
  /// **'No bottles entered, so FuelCue cannot warn you when water runs low.'**
  String get briefWarnNoBottles;

  /// No description provided for @briefStart.
  ///
  /// In en, this message translates to:
  /// **'Start ride'**
  String get briefStart;

  /// No description provided for @briefSave.
  ///
  /// In en, this message translates to:
  /// **'Save for later'**
  String get briefSave;

  /// No description provided for @briefSaved.
  ///
  /// In en, this message translates to:
  /// **'Plan saved.'**
  String get briefSaved;

  /// No description provided for @briefBatteryTitle.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get briefBatteryTitle;

  /// No description provided for @briefBatteryUse.
  ///
  /// In en, this message translates to:
  /// **'This ride may use about {low}–{high}% of a full charge.'**
  String briefBatteryUse(String low, String high);

  /// No description provided for @briefBatteryUseFull.
  ///
  /// In en, this message translates to:
  /// **'This ride may need more than a full charge.'**
  String get briefBatteryUseFull;

  /// No description provided for @briefBatteryScreenOn.
  ///
  /// In en, this message translates to:
  /// **'The screen stays on for the whole ride, which uses the most battery. You can turn that off in Settings: voice and vibration still work.'**
  String get briefBatteryScreenOn;

  /// No description provided for @briefBatteryLow.
  ///
  /// In en, this message translates to:
  /// **'Your phone is at {level}%. That may not last the ride: charge it first, or bring a power bank.'**
  String briefBatteryLow(String level);

  /// No description provided for @briefBatteryNote.
  ///
  /// In en, this message translates to:
  /// **'A rough guess, not a measurement. Older phones and a bright screen use more.'**
  String get briefBatteryNote;

  /// No description provided for @rideTime.
  ///
  /// In en, this message translates to:
  /// **'Ride time'**
  String get rideTime;

  /// No description provided for @rideDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get rideDistance;

  /// No description provided for @rideFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get rideFuel;

  /// No description provided for @rideWater.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get rideWater;

  /// No description provided for @ridePaused.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get ridePaused;

  /// No description provided for @rideHold.
  ///
  /// In en, this message translates to:
  /// **'Going downhill. Cues wait until it is safe.'**
  String get rideHold;

  /// No description provided for @rideNoGps.
  ///
  /// In en, this message translates to:
  /// **'No GPS. Running as a timer.'**
  String get rideNoGps;

  /// No description provided for @rideGpsOff.
  ///
  /// In en, this message translates to:
  /// **'Location is off. Running as a timer.'**
  String get rideGpsOff;

  /// No description provided for @rideGpsApproximate.
  ///
  /// In en, this message translates to:
  /// **'Only approximate location. Running as a timer.'**
  String get rideGpsApproximate;

  /// No description provided for @rideGpsRefused.
  ///
  /// In en, this message translates to:
  /// **'Location not allowed. Running as a timer.'**
  String get rideGpsRefused;

  /// No description provided for @rideWaiting.
  ///
  /// In en, this message translates to:
  /// **'Nothing to do right now. Keep riding.'**
  String get rideWaiting;

  /// No description provided for @rideNextEat.
  ///
  /// In en, this message translates to:
  /// **'Next bite'**
  String get rideNextEat;

  /// No description provided for @rideNextDrink.
  ///
  /// In en, this message translates to:
  /// **'Next sips'**
  String get rideNextDrink;

  /// No description provided for @rideFuelNote.
  ///
  /// In en, this message translates to:
  /// **'A picture to learn from, not a measurement.'**
  String get rideFuelNote;

  /// No description provided for @rideFuelLevel.
  ///
  /// In en, this message translates to:
  /// **'{level, select, empty{nearly empty} quarter{about a quarter full} half{about half full} threeQuarters{about three quarters full} other{nearly full}}'**
  String rideFuelLevel(String level);

  /// No description provided for @rideDrunk.
  ///
  /// In en, this message translates to:
  /// **'Drunk {drunk} of {plan} mL'**
  String rideDrunk(String drunk, String plan);

  /// No description provided for @rideIAte.
  ///
  /// In en, this message translates to:
  /// **'I ate'**
  String get rideIAte;

  /// No description provided for @rideIDrank.
  ///
  /// In en, this message translates to:
  /// **'I drank'**
  String get rideIDrank;

  /// No description provided for @rideRefilled.
  ///
  /// In en, this message translates to:
  /// **'Refilled'**
  String get rideRefilled;

  /// No description provided for @rideSymptom.
  ///
  /// In en, this message translates to:
  /// **'Cramps or dizzy'**
  String get rideSymptom;

  /// No description provided for @rideEnd.
  ///
  /// In en, this message translates to:
  /// **'End ride'**
  String get rideEnd;

  /// No description provided for @rideEndTitle.
  ///
  /// In en, this message translates to:
  /// **'End this ride?'**
  String get rideEndTitle;

  /// No description provided for @rideEndSave.
  ///
  /// In en, this message translates to:
  /// **'End and review'**
  String get rideEndSave;

  /// No description provided for @rideEndDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard this ride'**
  String get rideEndDiscard;

  /// No description provided for @rideKeepGoing.
  ///
  /// In en, this message translates to:
  /// **'Keep riding'**
  String get rideKeepGoing;

  /// No description provided for @rideExtremeBanner.
  ///
  /// In en, this message translates to:
  /// **'Extreme danger heat. Stop riding and get to shade.'**
  String get rideExtremeBanner;

  /// No description provided for @rideLogFoodTitle.
  ///
  /// In en, this message translates to:
  /// **'What did you eat?'**
  String get rideLogFoodTitle;

  /// No description provided for @rideLogCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbs (g)'**
  String get rideLogCarbs;

  /// No description provided for @rideLogDrinkTitle.
  ///
  /// In en, this message translates to:
  /// **'How much did you drink?'**
  String get rideLogDrinkTitle;

  /// No description provided for @rideNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'FuelCue is coaching your ride'**
  String get rideNotificationTitle;

  /// No description provided for @rideNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'Cues will come by voice and vibration.'**
  String get rideNotificationBody;

  /// No description provided for @rideChannelName.
  ///
  /// In en, this message translates to:
  /// **'Ride in progress'**
  String get rideChannelName;

  /// No description provided for @rideChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Shows while FuelCue is coaching a ride, so the coaching keeps going with the screen off.'**
  String get rideChannelDescription;

  /// No description provided for @cueChannelName.
  ///
  /// In en, this message translates to:
  /// **'Ride cues'**
  String get cueChannelName;

  /// No description provided for @cueChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'When to eat, drink and cool down.'**
  String get cueChannelDescription;

  /// No description provided for @ridePermissionLocation.
  ///
  /// In en, this message translates to:
  /// **'Without location, FuelCue runs as a timer: no distance, no descent hold, no auto-pause.'**
  String get ridePermissionLocation;

  /// No description provided for @checkTitle.
  ///
  /// In en, this message translates to:
  /// **'Before you ride'**
  String get checkTitle;

  /// No description provided for @checkIntro.
  ///
  /// In en, this message translates to:
  /// **'A few things on your phone help FuelCue coach you. You can still ride without them.'**
  String get checkIntro;

  /// No description provided for @checkLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get checkLocationTitle;

  /// No description provided for @checkLocationReady.
  ///
  /// In en, this message translates to:
  /// **'Location is on. FuelCue measures distance and climbing, and pauses when you stop.'**
  String get checkLocationReady;

  /// No description provided for @checkLocationNotAsked.
  ///
  /// In en, this message translates to:
  /// **'FuelCue uses your location only during a ride, and it stays on this phone.'**
  String get checkLocationNotAsked;

  /// No description provided for @checkLocationAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow location'**
  String get checkLocationAllow;

  /// No description provided for @checkLocationOff.
  ///
  /// In en, this message translates to:
  /// **'Location is switched off on this phone.'**
  String get checkLocationOff;

  /// No description provided for @checkLocationTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on location'**
  String get checkLocationTurnOn;

  /// No description provided for @checkLocationBlocked.
  ///
  /// In en, this message translates to:
  /// **'Location is blocked for FuelCue. In Settings, open Permissions, then Location, and choose \"Allow only while using the app\".'**
  String get checkLocationBlocked;

  /// No description provided for @checkLocationApproximate.
  ///
  /// In en, this message translates to:
  /// **'FuelCue only has your approximate location, which is too rough to measure a ride. Turn on \"Use precise location\".'**
  String get checkLocationApproximate;

  /// No description provided for @checkLocationPrecise.
  ///
  /// In en, this message translates to:
  /// **'Allow precise location'**
  String get checkLocationPrecise;

  /// No description provided for @checkLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This phone cannot give FuelCue a location.'**
  String get checkLocationUnavailable;

  /// No description provided for @checkOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get checkOpenSettings;

  /// No description provided for @checkNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get checkNotificationsTitle;

  /// No description provided for @checkNotificationsReady.
  ///
  /// In en, this message translates to:
  /// **'Cues also show on the lock screen, with buttons to answer them.'**
  String get checkNotificationsReady;

  /// No description provided for @checkNotificationsOff.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off. Cues will not show on the lock screen, and you cannot answer them there. Voice and vibration still work.'**
  String get checkNotificationsOff;

  /// No description provided for @checkNotificationsAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get checkNotificationsAllow;

  /// No description provided for @checkBatteryTitle.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get checkBatteryTitle;

  /// No description provided for @checkBatteryBody.
  ///
  /// In en, this message translates to:
  /// **'Some phones stop apps in the background to save battery, even in the middle of a ride. Then the cues stop. To keep them coming with the screen off, let FuelCue run without battery limits.'**
  String get checkBatteryBody;

  /// No description provided for @checkBatterySteps.
  ///
  /// In en, this message translates to:
  /// **'On the next screen, find FuelCue and choose \"Don\'t optimise\" or \"Unrestricted\". Some phones call it \"No restrictions\".'**
  String get checkBatterySteps;

  /// No description provided for @checkBatteryOpen.
  ///
  /// In en, this message translates to:
  /// **'Open battery settings'**
  String get checkBatteryOpen;

  /// No description provided for @checkBatteryOnce.
  ///
  /// In en, this message translates to:
  /// **'You only see this once. It is also in Settings.'**
  String get checkBatteryOnce;

  /// No description provided for @checkBatteryReady.
  ///
  /// In en, this message translates to:
  /// **'FuelCue may run in the background.'**
  String get checkBatteryReady;

  /// No description provided for @checkStart.
  ///
  /// In en, this message translates to:
  /// **'Start ride'**
  String get checkStart;

  /// No description provided for @checkStartTimer.
  ///
  /// In en, this message translates to:
  /// **'Start as a timer'**
  String get checkStartTimer;

  /// No description provided for @catchUpTitle.
  ///
  /// In en, this message translates to:
  /// **'While you are stopped'**
  String get catchUpTitle;

  /// No description provided for @catchUpRefill.
  ///
  /// In en, this message translates to:
  /// **'Refill your bottles'**
  String get catchUpRefill;

  /// No description provided for @catchUpDrink.
  ///
  /// In en, this message translates to:
  /// **'Drink {ml} mL, about {sips}'**
  String catchUpDrink(String ml, String sips);

  /// No description provided for @catchUpEat.
  ///
  /// In en, this message translates to:
  /// **'Eat {what}'**
  String catchUpEat(String what);

  /// No description provided for @catchUpElectrolytes.
  ///
  /// In en, this message translates to:
  /// **'Add electrolytes to your bottle'**
  String get catchUpElectrolytes;

  /// No description provided for @catchUpCoolDown.
  ///
  /// In en, this message translates to:
  /// **'Cool down in the shade'**
  String get catchUpCoolDown;

  /// Spoken and shown in the notification when the stop card opens. items is the card's lines, each ending with a full stop.
  ///
  /// In en, this message translates to:
  /// **'While you are stopped: {items}'**
  String catchUpSpoken(String items);

  /// No description provided for @catchUpAllDone.
  ///
  /// In en, this message translates to:
  /// **'All done'**
  String get catchUpAllDone;

  /// No description provided for @cueTitleDrink.
  ///
  /// In en, this message translates to:
  /// **'Drink'**
  String get cueTitleDrink;

  /// No description provided for @cueTitleEat.
  ///
  /// In en, this message translates to:
  /// **'Eat'**
  String get cueTitleEat;

  /// No description provided for @cueTitleDrinkEat.
  ///
  /// In en, this message translates to:
  /// **'Drink and eat'**
  String get cueTitleDrinkEat;

  /// No description provided for @cueTitleHeat.
  ///
  /// In en, this message translates to:
  /// **'Heat warning'**
  String get cueTitleHeat;

  /// No description provided for @cueTitleCoolDown.
  ///
  /// In en, this message translates to:
  /// **'Stop and cool down'**
  String get cueTitleCoolDown;

  /// No description provided for @cueTitleShade.
  ///
  /// In en, this message translates to:
  /// **'Shade stop'**
  String get cueTitleShade;

  /// No description provided for @cueTitleRefill.
  ///
  /// In en, this message translates to:
  /// **'Refill'**
  String get cueTitleRefill;

  /// No description provided for @cueTitleInfo.
  ///
  /// In en, this message translates to:
  /// **'Heads up'**
  String get cueTitleInfo;

  /// No description provided for @cueDrink.
  ///
  /// In en, this message translates to:
  /// **'Sip check. {sips}.'**
  String cueDrink(String sips);

  /// No description provided for @sipsOne.
  ///
  /// In en, this message translates to:
  /// **'1 big sip'**
  String get sipsOne;

  /// No description provided for @sipsMany.
  ///
  /// In en, this message translates to:
  /// **'{sips} big sips'**
  String sipsMany(String sips);

  /// No description provided for @cueElectrolytes.
  ///
  /// In en, this message translates to:
  /// **'Add electrolytes to your next bottle.'**
  String get cueElectrolytes;

  /// No description provided for @cueEat.
  ///
  /// In en, this message translates to:
  /// **'Eat now: {what}.'**
  String cueEat(String what);

  /// No description provided for @cueFirstBite.
  ///
  /// In en, this message translates to:
  /// **'First bite. {what} now, so you are not empty at hour two.'**
  String cueFirstBite(String what);

  /// No description provided for @cueClimbAhead.
  ///
  /// In en, this message translates to:
  /// **'Climb ahead. Eat now while it is still flat: {what}.'**
  String cueClimbAhead(String what);

  /// No description provided for @cueTankLow.
  ///
  /// In en, this message translates to:
  /// **'You are running low. Eat now: {what}.'**
  String cueTankLow(String what);

  /// No description provided for @cueDrinkAndEat.
  ///
  /// In en, this message translates to:
  /// **'Drink and eat. {sips}, then {what}.'**
  String cueDrinkAndEat(String sips, String what);

  /// No description provided for @cueReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder. {text}'**
  String cueReminder(String text);

  /// No description provided for @cueRefill.
  ///
  /// In en, this message translates to:
  /// **'You are nearly out of water. Refill at the next store.'**
  String get cueRefill;

  /// No description provided for @cueRefillKm.
  ///
  /// In en, this message translates to:
  /// **'You are nearly out of water with {km} km to go. Refill at the next store.'**
  String cueRefillKm(String km);

  /// No description provided for @cueRefillEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your bottles are empty. Stop and refill before you ride on.'**
  String get cueRefillEmpty;

  /// No description provided for @cueHeatDanger.
  ///
  /// In en, this message translates to:
  /// **'It is very hot. Slow down, find shade in the next 10 minutes.'**
  String get cueHeatDanger;

  /// No description provided for @cueHeatExtreme.
  ///
  /// In en, this message translates to:
  /// **'Extreme danger heat. Stop riding and get to shade now.'**
  String get cueHeatExtreme;

  /// No description provided for @cueCoolDown.
  ///
  /// In en, this message translates to:
  /// **'Stop and cool down. Get into shade, drink, and pour water on your head and neck. If you do not feel better in a few minutes, get help.'**
  String get cueCoolDown;

  /// No description provided for @cueShade.
  ///
  /// In en, this message translates to:
  /// **'Shade stop. Find shade and cool down for a few minutes.'**
  String get cueShade;

  /// No description provided for @cueMissedMeals.
  ///
  /// In en, this message translates to:
  /// **'You have missed two. Eat at the next safe spot or the last hour will hurt.'**
  String get cueMissedMeals;

  /// No description provided for @cuePlainWater.
  ///
  /// In en, this message translates to:
  /// **'Four hours in. Do not drink only plain water: add electrolytes or eat something salty.'**
  String get cuePlainWater;

  /// No description provided for @cueWatchdog.
  ///
  /// In en, this message translates to:
  /// **'FuelCue was paused by your phone and is back. Check where you are on your plan.'**
  String get cueWatchdog;

  /// No description provided for @cueWhatGrams.
  ///
  /// In en, this message translates to:
  /// **'about {g} g of carbs'**
  String cueWhatGrams(String g);

  /// No description provided for @portionHalf.
  ///
  /// In en, this message translates to:
  /// **'{an, select, yes{half an {food}} other{half a {food}}}'**
  String portionHalf(String an, String food);

  /// No description provided for @portionOne.
  ///
  /// In en, this message translates to:
  /// **'one {food}'**
  String portionOne(String food);

  /// No description provided for @portionOneAndHalf.
  ///
  /// In en, this message translates to:
  /// **'one and a half {foods}'**
  String portionOneAndHalf(String foods);

  /// No description provided for @portionMany.
  ///
  /// In en, this message translates to:
  /// **'{n} {foods}'**
  String portionMany(String n, String foods);

  /// No description provided for @portionManyAndHalf.
  ///
  /// In en, this message translates to:
  /// **'{n} and a half {foods}'**
  String portionManyAndHalf(String n, String foods);

  /// No description provided for @portionUnitOf.
  ///
  /// In en, this message translates to:
  /// **'{unit} of {food}'**
  String portionUnitOf(String unit, String food);

  /// The unit used when a food's portion label cannot be read, as in 'one serving of trail mix (a handful)'.
  ///
  /// In en, this message translates to:
  /// **'serving'**
  String get portionServing;

  /// Not shown. Comma-separated words that, in a portion label such as '1 piece' or '1 medium', mean one of the food itself, so the cue says 'one banana' rather than 'one piece of banana'.
  ///
  /// In en, this message translates to:
  /// **'piece, pc, medium, small, large, whole, item'**
  String get portionSelfUnits;

  /// Not shown. Comma-separated food names (the last word of a food's name) that keep the same form for any amount, as Filipino food names do in Philippine English: '2 suman', not '2 sumans'. Other English names take a plural ('2 bananas').
  ///
  /// In en, this message translates to:
  /// **'suman, pandesal, puto, biko, turon, hopia, kamote, bibingka, kakanin, kutsinta, palitaw, maruya, ensaymada, lumpia, siopao, ginataan, champorado'**
  String get portionNamesAsTheyAre;

  /// No description provided for @reviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Ride review'**
  String get reviewTitle;

  /// No description provided for @reviewScore.
  ///
  /// In en, this message translates to:
  /// **'Fueling score'**
  String get reviewScore;

  /// No description provided for @reviewFullyFueled.
  ///
  /// In en, this message translates to:
  /// **'Fully fueled'**
  String get reviewFullyFueled;

  /// No description provided for @reviewCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get reviewCarbs;

  /// No description provided for @reviewFluid.
  ///
  /// In en, this message translates to:
  /// **'Fluid'**
  String get reviewFluid;

  /// No description provided for @reviewCues.
  ///
  /// In en, this message translates to:
  /// **'Cues done'**
  String get reviewCues;

  /// No description provided for @reviewOf.
  ///
  /// In en, this message translates to:
  /// **'{actual} of {plan}'**
  String reviewOf(String actual, String plan);

  /// No description provided for @reviewEnergy.
  ///
  /// In en, this message translates to:
  /// **'Energy used'**
  String get reviewEnergy;

  /// No description provided for @reviewLessonTitle.
  ///
  /// In en, this message translates to:
  /// **'One thing to take from this ride'**
  String get reviewLessonTitle;

  /// No description provided for @reviewRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Now eat a proper meal'**
  String get reviewRecoveryTitle;

  /// No description provided for @reviewRecoveryBody.
  ///
  /// In en, this message translates to:
  /// **'Within the next hour, have a normal meal: rice or bread, something with protein such as egg, chicken, fish or tofu, and keep drinking until your thirst settles. After a long ride is not the time to cut food.'**
  String get reviewRecoveryBody;

  /// No description provided for @lessonHeatSymptoms.
  ///
  /// In en, this message translates to:
  /// **'You reported cramps or dizziness. Next time start earlier, ride easier in the heat, and drink from the first cue.'**
  String get lessonHeatSymptoms;

  /// No description provided for @lessonRanDry.
  ///
  /// In en, this message translates to:
  /// **'Your bottles ran dry with riding still to do. Carry more, or plan a refill stop.'**
  String get lessonRanDry;

  /// No description provided for @lessonSkippedFirstBite.
  ///
  /// In en, this message translates to:
  /// **'You skipped the first bite. Eating early is what keeps the last hour strong.'**
  String get lessonSkippedFirstBite;

  /// No description provided for @lessonAteTooLittle.
  ///
  /// In en, this message translates to:
  /// **'You ate less than half your target. Pack food you like, and eat at every cue.'**
  String get lessonAteTooLittle;

  /// No description provided for @lessonDrankTooLittle.
  ///
  /// In en, this message translates to:
  /// **'You drank well under your plan. Take the sips even before you feel thirsty.'**
  String get lessonDrankTooLittle;

  /// No description provided for @lessonDrankTooMuch.
  ///
  /// In en, this message translates to:
  /// **'You drank far more than planned. More is not better: drink to the cues.'**
  String get lessonDrankTooMuch;

  /// No description provided for @lessonFadedLate.
  ///
  /// In en, this message translates to:
  /// **'You fueled well early, then stopped. The second half is when it matters most.'**
  String get lessonFadedLate;

  /// No description provided for @lessonFullyFueled.
  ///
  /// In en, this message translates to:
  /// **'Fully fueled. That is how you finish strong.'**
  String get lessonFullyFueled;

  /// No description provided for @lessonAlmostThere.
  ///
  /// In en, this message translates to:
  /// **'Close. A few more cues done and this ride is fully fueled.'**
  String get lessonAlmostThere;

  /// No description provided for @reviewAskEnergy.
  ///
  /// In en, this message translates to:
  /// **'Did you run out of energy?'**
  String get reviewAskEnergy;

  /// No description provided for @reviewAskStomach.
  ///
  /// In en, this message translates to:
  /// **'Any stomach trouble?'**
  String get reviewAskStomach;

  /// No description provided for @reviewFinish.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get reviewFinish;

  /// No description provided for @reviewTimeline.
  ///
  /// In en, this message translates to:
  /// **'What happened'**
  String get reviewTimeline;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusDone;

  /// No description provided for @statusAssumed.
  ///
  /// In en, this message translates to:
  /// **'Counted as done'**
  String get statusAssumed;

  /// No description provided for @statusLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get statusLater;

  /// No description provided for @statusSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get statusSkipped;

  /// No description provided for @statusMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get statusMissed;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get statusPending;

  /// No description provided for @baonTitle.
  ///
  /// In en, this message translates to:
  /// **'Baon library'**
  String get baonTitle;

  /// No description provided for @baonApproximate.
  ///
  /// In en, this message translates to:
  /// **'These values are approximate. Check the label of what you actually buy.'**
  String get baonApproximate;

  /// No description provided for @baonMine.
  ///
  /// In en, this message translates to:
  /// **'Your own'**
  String get baonMine;

  /// No description provided for @baonBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Common ride food'**
  String get baonBuiltIn;

  /// No description provided for @baonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add your own'**
  String get baonAdd;

  /// No description provided for @baonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit food'**
  String get baonEdit;

  /// No description provided for @baonName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get baonName;

  /// No description provided for @baonPortion.
  ///
  /// In en, this message translates to:
  /// **'One portion is (for example: 1 piece)'**
  String get baonPortion;

  /// No description provided for @baonCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbs in one portion (g)'**
  String get baonCarbs;

  /// No description provided for @baonSodium.
  ///
  /// In en, this message translates to:
  /// **'Sodium in one portion (mg)'**
  String get baonSodium;

  /// No description provided for @baonFluid.
  ///
  /// In en, this message translates to:
  /// **'Fluid in one portion (mL)'**
  String get baonFluid;

  /// No description provided for @baonIsDrink.
  ///
  /// In en, this message translates to:
  /// **'This is a drink'**
  String get baonIsDrink;

  /// No description provided for @baonCarbsLine.
  ///
  /// In en, this message translates to:
  /// **'{g} g carbs per {portion}'**
  String baonCarbsLine(String g, String portion);

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileMaxHr.
  ///
  /// In en, this message translates to:
  /// **'Max heart rate (optional)'**
  String get profileMaxHr;

  /// No description provided for @profileHighCarb.
  ///
  /// In en, this message translates to:
  /// **'Allow up to 90 g per hour'**
  String get profileHighCarb;

  /// No description provided for @profileHighCarbLocked.
  ///
  /// In en, this message translates to:
  /// **'Unlocks after three rides at 60 g per hour with no stomach trouble.'**
  String get profileHighCarbLocked;

  /// No description provided for @profileHighCarbNote.
  ///
  /// In en, this message translates to:
  /// **'Only used on hard rides over three hours.'**
  String get profileHighCarbNote;

  /// No description provided for @sweatTitle.
  ///
  /// In en, this message translates to:
  /// **'Sweat tests'**
  String get sweatTitle;

  /// No description provided for @sweatNone.
  ///
  /// In en, this message translates to:
  /// **'No sweat test yet. FuelCue is guessing from the heat.'**
  String get sweatNone;

  /// No description provided for @sweatRun.
  ///
  /// In en, this message translates to:
  /// **'Run a sweat test'**
  String get sweatRun;

  /// No description provided for @sweatStep1.
  ///
  /// In en, this message translates to:
  /// **'Weigh yourself right before the ride, wearing as little as you can.'**
  String get sweatStep1;

  /// No description provided for @sweatStep2.
  ///
  /// In en, this message translates to:
  /// **'Ride for about an hour. Keep track of how much you drink.'**
  String get sweatStep2;

  /// No description provided for @sweatStep3.
  ///
  /// In en, this message translates to:
  /// **'Dry off and weigh yourself again, wearing the same.'**
  String get sweatStep3;

  /// No description provided for @sweatBefore.
  ///
  /// In en, this message translates to:
  /// **'Weight before (kg)'**
  String get sweatBefore;

  /// No description provided for @sweatAfter.
  ///
  /// In en, this message translates to:
  /// **'Weight after (kg)'**
  String get sweatAfter;

  /// No description provided for @sweatDrunk.
  ///
  /// In en, this message translates to:
  /// **'Fluid drunk (mL)'**
  String get sweatDrunk;

  /// No description provided for @sweatUrine.
  ///
  /// In en, this message translates to:
  /// **'Urine passed (mL), if any'**
  String get sweatUrine;

  /// No description provided for @sweatDuration.
  ///
  /// In en, this message translates to:
  /// **'Riding time (minutes)'**
  String get sweatDuration;

  /// No description provided for @sweatHeat.
  ///
  /// In en, this message translates to:
  /// **'Heat index during the ride (°C), if you know it'**
  String get sweatHeat;

  /// No description provided for @sweatResult.
  ///
  /// In en, this message translates to:
  /// **'Your sweat rate: {rate} L per hour'**
  String sweatResult(String rate);

  /// No description provided for @sweatLoss.
  ///
  /// In en, this message translates to:
  /// **'You finished {pct}% lighter than you started.'**
  String sweatLoss(String pct);

  /// No description provided for @sweatImplausible.
  ///
  /// In en, this message translates to:
  /// **'{rate} L per hour does not look right. Check the numbers and try again.'**
  String sweatImplausible(String rate);

  /// No description provided for @sweatTooShort.
  ///
  /// In en, this message translates to:
  /// **'Ride at least 30 minutes for a useful test.'**
  String get sweatTooShort;

  /// No description provided for @sweatRateLine.
  ///
  /// In en, this message translates to:
  /// **'{rate} L/h'**
  String sweatRateLine(String rate);

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Rides'**
  String get historyTitle;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'Finished rides appear here.'**
  String get historyEmpty;

  /// No description provided for @historyScore.
  ///
  /// In en, this message translates to:
  /// **'Score {score}'**
  String historyScore(String score);

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsCues.
  ///
  /// In en, this message translates to:
  /// **'Cues'**
  String get settingsCues;

  /// No description provided for @settingsConfirm.
  ///
  /// In en, this message translates to:
  /// **'When I do not tap a cue'**
  String get settingsConfirm;

  /// No description provided for @settingsConfirmAssume.
  ///
  /// In en, this message translates to:
  /// **'Count it as done after 3 minutes'**
  String get settingsConfirmAssume;

  /// No description provided for @settingsConfirmTap.
  ///
  /// In en, this message translates to:
  /// **'Only count it if I tap Done'**
  String get settingsConfirmTap;

  /// No description provided for @settingsVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get settingsVoice;

  /// No description provided for @settingsVibration.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get settingsVibration;

  /// No description provided for @settingsKeepScreenOn.
  ///
  /// In en, this message translates to:
  /// **'Keep the screen on during a ride'**
  String get settingsKeepScreenOn;

  /// No description provided for @settingsKeepScreenOnNote.
  ///
  /// In en, this message translates to:
  /// **'Off saves battery. Voice and vibration still work with the screen off.'**
  String get settingsKeepScreenOnNote;

  /// No description provided for @settingsBattery.
  ///
  /// In en, this message translates to:
  /// **'Run in the background during a ride'**
  String get settingsBattery;

  /// No description provided for @settingsBatteryOk.
  ///
  /// In en, this message translates to:
  /// **'Allowed. Your phone should not stop FuelCue mid-ride.'**
  String get settingsBatteryOk;

  /// No description provided for @settingsBatteryLimited.
  ///
  /// In en, this message translates to:
  /// **'Your phone may stop FuelCue in the background during a ride. Tap to change it.'**
  String get settingsBatteryLimited;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get settingsPrivacy;

  /// No description provided for @settingsRouteBackup.
  ///
  /// In en, this message translates to:
  /// **'Back up my GPS routes to my account'**
  String get settingsRouteBackup;

  /// No description provided for @settingsRouteBackupNote.
  ///
  /// In en, this message translates to:
  /// **'Off: your routes never leave this phone.'**
  String get settingsRouteBackupNote;

  /// No description provided for @settingsExport.
  ///
  /// In en, this message translates to:
  /// **'Export my data'**
  String get settingsExport;

  /// No description provided for @settingsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete my data'**
  String get settingsDelete;

  /// No description provided for @settingsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete everything?'**
  String get settingsDeleteTitle;

  /// No description provided for @settingsDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes everything FuelCue holds about you on this phone and, if you are signed in, in your account. It cannot be undone.'**
  String get settingsDeleteBody;

  /// No description provided for @settingsDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete everything'**
  String get settingsDeleteConfirm;

  /// No description provided for @settingsDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your data has been deleted.'**
  String get settingsDeleted;

  /// No description provided for @settingsDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'The account could not be deleted right now, so nothing was removed. Check your connection and try again.'**
  String get settingsDeleteFailed;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsAccountOff.
  ///
  /// In en, this message translates to:
  /// **'Backup is not set up in this build. Everything still works on this phone.'**
  String get settingsAccountOff;

  /// No description provided for @settingsSignInIntro.
  ///
  /// In en, this message translates to:
  /// **'Sign in to back up your data and get it back on a new phone. FuelCue works fully without it.'**
  String get settingsSignInIntro;

  /// No description provided for @settingsEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get settingsEmail;

  /// No description provided for @settingsSendCode.
  ///
  /// In en, this message translates to:
  /// **'Email me a code'**
  String get settingsSendCode;

  /// No description provided for @settingsCode.
  ///
  /// In en, this message translates to:
  /// **'Code from the email'**
  String get settingsCode;

  /// No description provided for @settingsVerify.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get settingsVerify;

  /// No description provided for @settingsSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String settingsSignedIn(String email);

  /// No description provided for @settingsSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get settingsSyncNow;

  /// No description provided for @settingsSyncOk.
  ///
  /// In en, this message translates to:
  /// **'Backed up.'**
  String get settingsSyncOk;

  /// No description provided for @settingsSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup did not finish. Your data is safe on this phone and will be sent next time.'**
  String get settingsSyncFailed;

  /// No description provided for @settingsSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get settingsSignOut;

  /// No description provided for @settingsAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'That did not work. Check the email or the code and try again.'**
  String get settingsAuthFailed;

  /// No description provided for @settingsOtherAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'This phone has another account\'s data'**
  String get settingsOtherAccountTitle;

  /// No description provided for @settingsOtherAccountBody.
  ///
  /// In en, this message translates to:
  /// **'The rides, plans and health data on this phone were backed up to a different account. Nothing is sent to this account until you choose what to do with them.'**
  String get settingsOtherAccountBody;

  /// No description provided for @settingsOtherAccountKeep.
  ///
  /// In en, this message translates to:
  /// **'Add it to this account'**
  String get settingsOtherAccountKeep;

  /// No description provided for @settingsOtherAccountKeepTitle.
  ///
  /// In en, this message translates to:
  /// **'Add this phone\'s data to {email}?'**
  String settingsOtherAccountKeepTitle(String email);

  /// No description provided for @settingsOtherAccountKeepBody.
  ///
  /// In en, this message translates to:
  /// **'Everything on this phone, including what was recorded for the other account, will be backed up to this account. Only do this if it is all yours.'**
  String get settingsOtherAccountKeepBody;

  /// No description provided for @settingsOtherAccountKeepConfirm.
  ///
  /// In en, this message translates to:
  /// **'Add it'**
  String get settingsOtherAccountKeepConfirm;

  /// No description provided for @settingsOtherAccountRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove this phone\'s data'**
  String get settingsOtherAccountRemove;

  /// No description provided for @settingsRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this phone\'s data?'**
  String get settingsRemoveTitle;

  /// No description provided for @settingsRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'Your profile, rides, plans, foods and weight are deleted from this phone. Backups stay in their accounts. This account\'s backup then comes down to this phone.'**
  String get settingsRemoveBody;

  /// No description provided for @settingsRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get settingsRemoveConfirm;

  /// No description provided for @settingsSignOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get settingsSignOutTitle;

  /// No description provided for @settingsSignOutBody.
  ///
  /// In en, this message translates to:
  /// **'Your backup stays in your account.'**
  String get settingsSignOutBody;

  /// No description provided for @settingsSignOutRemove.
  ///
  /// In en, this message translates to:
  /// **'Also remove this phone\'s data'**
  String get settingsSignOutRemove;

  /// No description provided for @settingsSignOutRemoveNote.
  ///
  /// In en, this message translates to:
  /// **'Do this if someone else will use this phone.'**
  String get settingsSignOutRemoveNote;

  /// No description provided for @settingsSignOutFailed.
  ///
  /// In en, this message translates to:
  /// **'You could not be signed out right now, so nothing was removed. Check your connection and try again.'**
  String get settingsSignOutFailed;

  /// No description provided for @settingsSignOutRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'You are signed out, but this phone\'s data could not be removed. Tap Delete my data to try again.'**
  String get settingsSignOutRemoveFailed;

  /// No description provided for @settingsOtherAccountRideOpen.
  ///
  /// In en, this message translates to:
  /// **'Finish your ride first. Then you can add this phone\'s data to this account.'**
  String get settingsOtherAccountRideOpen;

  /// No description provided for @settingsRideEnds.
  ///
  /// In en, this message translates to:
  /// **'You have a ride in progress. It will be ended and deleted, and it is not in any backup.'**
  String get settingsRideEnds;

  /// No description provided for @settingsRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'This phone\'s data could not all be removed. Tap Remove this phone\'s data to try again.'**
  String get settingsRemoveFailed;

  /// No description provided for @settingsSyncRefused.
  ///
  /// In en, this message translates to:
  /// **'Backed up, except what the server would not accept. It stays on this phone: {items}.'**
  String settingsSyncRefused(String items);

  /// No description provided for @settingsSyncHeldBack.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item is kept only on this phone: the server would not accept it.} other{{count} items are kept only on this phone: the server would not accept them.}}'**
  String settingsSyncHeldBack(int count);

  /// No description provided for @syncItemProfile.
  ///
  /// In en, this message translates to:
  /// **'profile'**
  String get syncItemProfile;

  /// No description provided for @syncItemSweatTest.
  ///
  /// In en, this message translates to:
  /// **'sweat test'**
  String get syncItemSweatTest;

  /// No description provided for @syncItemFood.
  ///
  /// In en, this message translates to:
  /// **'food'**
  String get syncItemFood;

  /// No description provided for @syncItemPlan.
  ///
  /// In en, this message translates to:
  /// **'ride plan'**
  String get syncItemPlan;

  /// No description provided for @syncItemPlanItem.
  ///
  /// In en, this message translates to:
  /// **'packed food'**
  String get syncItemPlanItem;

  /// No description provided for @syncItemRide.
  ///
  /// In en, this message translates to:
  /// **'ride'**
  String get syncItemRide;

  /// No description provided for @syncItemCue.
  ///
  /// In en, this message translates to:
  /// **'reminder'**
  String get syncItemCue;

  /// No description provided for @syncItemIntake.
  ///
  /// In en, this message translates to:
  /// **'eating or drinking log'**
  String get syncItemIntake;

  /// No description provided for @syncItemWeight.
  ///
  /// In en, this message translates to:
  /// **'weight'**
  String get syncItemWeight;

  /// No description provided for @syncItemRoute.
  ///
  /// In en, this message translates to:
  /// **'GPS route'**
  String get syncItemRoute;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About FuelCue'**
  String get settingsAbout;

  /// No description provided for @settingsSources.
  ///
  /// In en, this message translates to:
  /// **'Targets follow published sports nutrition guidance (Jeukendrup 2014; NATA 2017) and PAGASA heat index bands. They are conservative starting points, not a prescription.'**
  String get settingsSources;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tl'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return L10nEn();
    case 'tl':
      return L10nTl();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
