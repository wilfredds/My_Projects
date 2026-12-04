// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tagalog (`tl`).
class L10nTl extends L10n {
  L10nTl([String locale = 'tl']) : super(locale);

  @override
  String get appName => 'FuelCue';

  @override
  String get tagline =>
      'Sasabihin ng phone mo kung kailan kakain at iinom, para matapos mo nang malakas ang long ride.';

  @override
  String get actionContinue => 'Magpatuloy';

  @override
  String get actionSave => 'I-save';

  @override
  String get actionCancel => 'Kanselahin';

  @override
  String get actionDelete => 'Burahin';

  @override
  String get actionAdd => 'Idagdag';

  @override
  String get actionClose => 'Isara';

  @override
  String get actionRetry => 'Subukan ulit';

  @override
  String get actionYes => 'Oo';

  @override
  String get actionNo => 'Hindi';

  @override
  String get actionDone => 'Tapos';

  @override
  String get actionLater => 'Mamaya';

  @override
  String get actionSkip => 'Laktaw';

  @override
  String get fieldRequired => 'Kailangan ito';

  @override
  String get fieldNumber => 'Maglagay ng numero';

  @override
  String fieldRange(String min, String max) {
    return 'Maglagay ng halaga mula $min hanggang $max';
  }

  @override
  String fieldDecimals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hanggang $count numero lang pagkatapos ng tuldok',
    );
    return '$_temp0';
  }

  @override
  String get fieldNoAngleBrackets => 'Huwag gamitin ang < at >';

  @override
  String unitMinutes(String n) {
    return '$n min';
  }

  @override
  String unitHoursMinutes(String h, String m) {
    return '$h oras $m min';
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
  String get consentTitle => 'Bago ka pumadyak';

  @override
  String get disclaimerTitle => 'Hindi ito payong medikal';

  @override
  String get disclaimerBody =>
      'Pangkalahatang gabay sa sports nutrition ang ibinibigay ng FuelCue, hindi payong medikal. Kung may diabetes ka, sakit sa bato o puso, o buntis ka, ang doktor mo ang kasama mong magtakda ng plano.';

  @override
  String get privacyTitle => 'Ano ang itinatago ng FuelCue, at bakit';

  @override
  String get privacyPoint1 =>
      'Ang timbang mo, mga sweat test, plano ng ride, kung ano ang kinain at ininom mo, at ang maximum heart rate mo kung ilalagay mo. Dito nakabatay ang coaching.';

  @override
  String get privacyBirthYear =>
      'Ang taon ng kapanganakan mo, para lang matiyak na 18 ka na o higit pa.';

  @override
  String get privacyPoint2 =>
      'Naka-encrypt itong nakatago sa phone na ito, at gumagana ang buong app kahit walang signal.';

  @override
  String get privacyPoint3 =>
      'Nananatili sa phone na ito ang GPS track mo maliban kung i-on mo ang route backup.';

  @override
  String get privacyPoint4 =>
      'Kapag nag-sign in ka, kinokopya ang data mo sa account mo para maibalik mo ito. Puwede mo itong i-export o burahin lahat sa Settings kahit kailan.';

  @override
  String get consentAdult => '18 taong gulang na ako o higit pa';

  @override
  String get consentAgree =>
      'Naiintindihan ko, at pumapayag akong itago ng FuelCue ang data na ito';

  @override
  String get consentRenewIntro =>
      'Mas marami nang sinasabi ang FuelCue tungkol sa itinatago nito. Basahin ulit at pumayag para makapagpatuloy.';

  @override
  String get setupTitle => 'Tungkol sa iyo';

  @override
  String get setupIntro => 'Dalawang numero lang, puwede nang magsimula.';

  @override
  String get weightLabel => 'Timbang (kg)';

  @override
  String get weightHelp =>
      'Ginagamit para tantiyahin ang enerhiyang nagagamit mo at para suriin ang sweat test mo.';

  @override
  String get birthYearLabel => 'Taon ng kapanganakan';

  @override
  String get birthYearHelp => 'Para lang matiyak na 18 ka na o higit pa.';

  @override
  String get experienceLabel => 'Mga long ride';

  @override
  String get experienceBeginner => 'Bago pa lang sa long ride';

  @override
  String get experienceIntermediate => 'Regular na akong nagla-long ride';

  @override
  String get languageLabel => 'Wika';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTagalog => 'Tagalog';

  @override
  String get setupFinish => 'Simulan ang FuelCue';

  @override
  String get navHome => 'Home';

  @override
  String get navBaon => 'Baon';

  @override
  String get navRides => 'Mga ride';

  @override
  String get navProfile => 'Profile';

  @override
  String get navSettings => 'Settings';

  @override
  String get homePlanRide => 'Magplano ng ride';

  @override
  String get homePlanRideHint =>
      'Sabihin sa FuelCue ang ride. Ito na ang bahala kung ano ang kakainin at iinumin, at kung kailan.';

  @override
  String get homePlanRideBusy =>
      'Tapusin muna ang ride na hindi pa tapos bago magplano ng bago.';

  @override
  String get homeSavedPlans => 'Mga naka-save na plano';

  @override
  String get homeResumeTitle => 'May ride kang hindi pa tapos';

  @override
  String homeResumeBody(String when) {
    return 'Nagsimula $when.';
  }

  @override
  String get homeResume => 'Ituloy';

  @override
  String get homeEndRide => 'Tapusin';

  @override
  String homeStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sunod-sunod na ride na kumpleto ang fuel: $count',
    );
    return '$_temp0';
  }

  @override
  String get homeNoRides => 'Wala pang ride. Planuhin na ang una mo.';

  @override
  String get homeLastRides => 'Mga huling ride';

  @override
  String get homeSweatPrompt =>
      'Tantiya pa lang ang target mong inumin. Mag-sweat test para maging sa iyo talaga.';

  @override
  String get homeSweatPromptAction => 'Mag-sweat test';

  @override
  String get homeUnderFueling =>
      'Sa huling tatlong ride mo, wala pa sa kalahati ng target na carbs ang nakain mo. Sapat na kain ang magpapauwi sa iyo nang malakas.';

  @override
  String get homeHighCarbOffer =>
      'Tatlong beses mo nang nakaya ang 60 g kada oras. Puwede mo nang payagan ang hanggang 90 g kada oras para sa mahaba at mahirap na ride sa Profile.';

  @override
  String get weightTrendTitle => 'Timbang, average sa 7 araw';

  @override
  String get weightTrendEmpty =>
      'I-log ang timbang mo tuwing umaga para makita ang trend. Paiba-iba ang isahang timbang dahil sa tubig.';

  @override
  String get weightLogToday => 'I-log ang timbang ngayon';

  @override
  String weightValue(String kg) {
    return '$kg kg';
  }

  @override
  String get planTitle => 'Magplano ng ride';

  @override
  String get planName => 'Pangalan ng ride';

  @override
  String get planNameDefault => 'Ride ko';

  @override
  String get planDistance => 'Layo (km)';

  @override
  String get planClimb => 'Ahon (m)';

  @override
  String get planDuration => 'Planong tagal ng padyak';

  @override
  String get planHours => 'Oras';

  @override
  String get planMinutes => 'Minuto';

  @override
  String get planDurationError =>
      'Magplano ng ride na 15 minuto hanggang 12 oras.';

  @override
  String get planStart => 'Oras ng simula';

  @override
  String get planIntensity => 'Gaano kahirap ito?';

  @override
  String get intensityEasy => 'Magaan';

  @override
  String get intensityModerate => 'Katamtaman';

  @override
  String get intensityHard => 'Mahirap';

  @override
  String get planBottles => 'Mga bote';

  @override
  String get planBottleSize => 'Laki ng bote (mL)';

  @override
  String get planRoute => 'Ruta';

  @override
  String get planImportGpx => 'Mag-import ng GPX file';

  @override
  String planGpxLoaded(String km, String climb) {
    return '$km km na may $climb m na ahon';
  }

  @override
  String planGpxTooLong(String max) {
    return 'Hanggang $max km lang ang kayang i-plano ng FuelCue, kaya $max km ang gamit ng plan na ito.';
  }

  @override
  String get planGpxFailed => 'Hindi mabasa ng FuelCue ang GPX file na iyan.';

  @override
  String get planGpxPrivacy =>
      'Layo at taas lang ang kinukuha mula sa file. Hindi itinatago ang mga coordinate.';

  @override
  String get planHeat => 'Init';

  @override
  String get planHeatFetch => 'Tingnan ang forecast';

  @override
  String get planHeatPrivacy =>
      'Ipinapadala ang lokasyon mo na ni-round sa mga 11 km, isang beses, para hingin ang forecast. Wala nang iba.';

  @override
  String get planHeatFailed =>
      'Walang forecast ngayon. Ipagpapalagay ng plano na karaniwang mainit na araw.';

  @override
  String get planHeatNoLocation =>
      'Hindi makuha ng FuelCue ang lokasyon mo. Ilagay mo na lang ang heat index, o iwanang blangko.';

  @override
  String get planHeatStale =>
      'Binago mo ang oras ng simula o ang haba ng ride, kaya hindi na tugma ang forecast. I-check ulit ang forecast.';

  @override
  String get planHeatManual => 'Heat index (°C), kung alam mo';

  @override
  String planHeatLoaded(String c) {
    return 'May forecast na: hanggang $c°C';
  }

  @override
  String get planPack => 'Ano ang baon mo?';

  @override
  String get planPackHint =>
      'Opsyonal. Kapag sinabi mo sa FuelCue, babanggitin ng mga paalala ang baon mo.';

  @override
  String get planSeeBrief => 'Tingnan ang plano ko';

  @override
  String get bandNone => 'Hindi mainit';

  @override
  String get bandCaution => 'Mag-ingat';

  @override
  String get bandExtremeCaution => 'Lubos na pag-iingat';

  @override
  String get bandDanger => 'Mapanganib';

  @override
  String get bandExtremeDanger => 'Lubhang mapanganib';

  @override
  String get briefTitle => 'Bago umalis';

  @override
  String briefHeatUpTo(String c) {
    return 'Heat index hanggang $c°C';
  }

  @override
  String get briefHeatAssumed =>
      'Walang forecast. Pinlano bilang karaniwang mainit na araw, mga 30°C.';

  @override
  String get briefHeatMoved =>
      'Iba ang oras ng simula mo sa plano, at hindi na sakop ng forecast ang ride mula ngayon, kaya tinanggal ito ng FuelCue. Para sa bagong forecast, bumalik, gawing ngayon ang Oras ng simula, at i-tap ang Tingnan ang forecast. O magsimula nang wala ito.';

  @override
  String get briefEatTitle => 'Kain';

  @override
  String briefEatPerHour(String g) {
    return '$g g na carbs kada oras';
  }

  @override
  String briefEatRhythm(String g, String min) {
    return '$g g kada $min minuto. Unang kagat sa minuto $min.';
  }

  @override
  String get briefNoEat => 'Wala pang isang oras: tubig lang, sapat na.';

  @override
  String get briefRaisedForClimbing =>
      'Itinaas nang isang antas dahil sa ahon.';

  @override
  String get briefDrinkTitle => 'Inom';

  @override
  String briefDrinkPerHour(String ml) {
    return 'Mga $ml mL kada oras';
  }

  @override
  String briefDrinkRhythm(String min) {
    return 'Inom-check kada $min minuto.';
  }

  @override
  String briefDrinkRises(String ml) {
    return 'Aabot sa $ml mL kada oras habang umiinit.';
  }

  @override
  String get briefSweatEstimate =>
      'Tantiya. Mag-sweat test para maging sa iyo.';

  @override
  String briefSweatMeasured(String rate, String test) {
    return 'Mga $rate L na pawis kada oras sa init na ito, mula sa sweat test mo noong $test.';
  }

  @override
  String briefSweatMeasuredTwo(String rate, String first, String second) {
    return 'Mga $rate L na pawis kada oras sa init na ito, average ng mga sweat test mo noong $first at noong $second.';
  }

  @override
  String briefSweatMeasuredUnnamed(String rate) {
    return 'Mga $rate L na pawis kada oras sa init na ito, mula sa mga sweat test mo.';
  }

  @override
  String briefSweatTestHeat(String date, String heat) {
    return '$date, sa heat index na $heat °C';
  }

  @override
  String get briefPackTitle => 'Dalhin';

  @override
  String briefPackBottles(int count, String ml) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bote',
      zero: 'Walang bote',
    );
    return '$_temp0 ($ml mL lahat)';
  }

  @override
  String briefPackFluidTotal(String ml) {
    return 'Mga $ml mL ang maiinom mo.';
  }

  @override
  String briefPackCarbs(String g) {
    return '$g g na carbs ang kakainin lahat';
  }

  @override
  String briefPackShort(String packed, String missing) {
    return '$packed g ang baon mo. Magdala pa ng $missing g.';
  }

  @override
  String get briefPackEnough => 'Sapat na iyan para sa plano.';

  @override
  String briefPackMore(String food) {
    return 'Kulang pa para sa plano. Magdala pa ng $food.';
  }

  @override
  String get briefPackSuggested =>
      'Wala kang piniling pagkain sa planner, kaya ito ang mungkahi ng FuelCue. Ito ang mga pagkaing babanggitin ng mga cue.';

  @override
  String briefPackElectrolytes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serving ng electrolytes',
    );
    return '$_temp0';
  }

  @override
  String briefRefill(String time, String km) {
    return 'Mag-refill bandang $time, malapit sa km $km';
  }

  @override
  String briefEnergy(String low, String high) {
    return 'Mga $low hanggang $high kcal';
  }

  @override
  String get briefEnergyNote =>
      'Saklaw lang, dahil hindi nakikita ang hangin at drafting.';

  @override
  String get briefScheduleTitle => 'Ang sasabihin sa iyo ng ride';

  @override
  String get briefWarnDanger =>
      'Mapanganib ang init. Umalis nang mas maaga kung kaya, magdahan-dahan, at planuhin ang mga pagsilong.';

  @override
  String get briefWarnExtremeDanger =>
      'Lubhang mapanganib ang init. Hindi ipinapayo ng FuelCue na mag-ride sa oras na ito.';

  @override
  String briefWarnEarlierStart(int count, String c) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kung aalis ka nang $count oras na mas maaga',
    );
    return '$_temp0, hanggang $c°C lang ang ride.';
  }

  @override
  String get briefWarnBodyMass =>
      'Kahit sundin ang plano sa inom, baka higit 2% ng timbang mo ang mawala sa pawis. Magdahan-dahan o paikliin ang ride kung kaya.';

  @override
  String get briefWarnPlainWater =>
      'Lampas 4 na oras: huwag puro tubig lang. Maglagay ng electrolytes o kumain ng maalat.';

  @override
  String get briefWarnHighCarb =>
      'Mabigat sa tiyan ang 90 g kada oras. Paghaluin: carb drink at pagkain.';

  @override
  String get briefWarnNoBottles =>
      'Walang nakalagay na bote, kaya hindi ka mababalaan ng FuelCue kapag paubos na ang tubig.';

  @override
  String get briefStart => 'Simulan ang ride';

  @override
  String get briefSave => 'I-save muna';

  @override
  String get briefSaved => 'Na-save ang plano.';

  @override
  String get briefBatteryTitle => 'Baterya';

  @override
  String briefBatteryUse(String low, String high) {
    return 'Mga $low–$high% ng full charge ang posibleng magamit sa ride na ito.';
  }

  @override
  String get briefBatteryUseFull =>
      'Posibleng kulangin ang isang full charge para sa ride na ito.';

  @override
  String get briefBatteryScreenOn =>
      'Bukas ang screen buong ride, at iyon ang pinakamalakas kumain ng baterya. Puwede mo itong i-off sa Settings: gagana pa rin ang boses at vibration.';

  @override
  String briefBatteryLow(String level) {
    return '$level% na lang ang baterya mo. Baka hindi umabot hanggang matapos ang ride: i-charge muna, o magdala ng power bank.';
  }

  @override
  String get briefBatteryNote =>
      'Tantiya lang ito, hindi sukat. Mas malakas kumain ng baterya ang lumang phone at maliwanag na screen.';

  @override
  String get rideTime => 'Oras ng padyak';

  @override
  String get rideDistance => 'Layo';

  @override
  String get rideFuel => 'Lakas';

  @override
  String get rideWater => 'Tubig';

  @override
  String get ridePaused => 'Nakahinto';

  @override
  String get rideHold =>
      'Pababa ka. Maghihintay ang paalala hanggang ligtas na.';

  @override
  String get rideNoGps => 'Walang GPS. Timer muna.';

  @override
  String get rideGpsOff => 'Naka-off ang lokasyon. Timer muna.';

  @override
  String get rideGpsApproximate => 'Tantiyang lokasyon lang. Timer muna.';

  @override
  String get rideGpsRefused => 'Hindi pinayagan ang lokasyon. Timer muna.';

  @override
  String get rideWaiting => 'Wala munang gagawin. Padyak lang.';

  @override
  String get rideNextEat => 'Susunod na kain';

  @override
  String get rideNextDrink => 'Susunod na inom';

  @override
  String get rideFuelNote =>
      'Larawan lang ito para matuto ka, hindi eksaktong sukat.';

  @override
  String rideFuelLevel(String level) {
    String _temp0 = intl.Intl.selectLogic(level, {
      'empty': 'halos ubos na',
      'quarter': 'mga one-fourth ang laman',
      'half': 'mga kalahati ang laman',
      'threeQuarters': 'mga three-fourths ang laman',
      'other': 'halos puno',
    });
    return '$_temp0';
  }

  @override
  String rideDrunk(String drunk, String plan) {
    return 'Nainom: $drunk sa $plan mL';
  }

  @override
  String get rideIAte => 'Kumain ako';

  @override
  String get rideIDrank => 'Uminom ako';

  @override
  String get rideRefilled => 'Nag-refill';

  @override
  String get rideSymptom => 'Pulikat o hilo';

  @override
  String get rideEnd => 'Tapusin';

  @override
  String get rideEndTitle => 'Tapusin na ang ride?';

  @override
  String get rideEndSave => 'Tapusin at balikan';

  @override
  String get rideEndDiscard => 'Huwag i-save ang ride';

  @override
  String get rideKeepGoing => 'Tuloy pa';

  @override
  String get rideExtremeBanner =>
      'Lubhang mapanganib ang init. Huminto at sumilong.';

  @override
  String get rideLogFoodTitle => 'Ano ang kinain mo?';

  @override
  String get rideLogCarbs => 'Carbs (g)';

  @override
  String get rideLogDrinkTitle => 'Gaano karami ang ininom mo?';

  @override
  String get rideNotificationTitle => 'Kino-coach ng FuelCue ang ride mo';

  @override
  String get rideNotificationBody =>
      'Darating ang mga paalala sa boses at vibration.';

  @override
  String get rideChannelName => 'Ride na tumatakbo';

  @override
  String get rideChannelDescription =>
      'Lumalabas habang kino-coach ng FuelCue ang ride mo, para tuloy ang coaching kahit patay ang screen.';

  @override
  String get cueChannelName => 'Mga paalala sa ride';

  @override
  String get cueChannelDescription =>
      'Kung kailan kakain, iinom at magpapalamig.';

  @override
  String get ridePermissionLocation =>
      'Kung walang lokasyon, timer lang ang FuelCue: walang layo, walang hintay sa pababa, walang auto-pause.';

  @override
  String get checkTitle => 'Bago ka mag-ride';

  @override
  String get checkIntro =>
      'May ilang setting sa phone mo na tumutulong sa FuelCue. Puwede ka pa ring mag-ride kahit wala ang mga ito.';

  @override
  String get checkLocationTitle => 'Lokasyon';

  @override
  String get checkLocationReady =>
      'Bukas ang lokasyon. Masusukat ng FuelCue ang layo at akyat, at magpa-pause ito kapag huminto ka.';

  @override
  String get checkLocationNotAsked =>
      'Habang nagra-ride ka lang ginagamit ng FuelCue ang lokasyon mo, at sa phone na ito lang ito nakatago.';

  @override
  String get checkLocationAllow => 'Payagan ang lokasyon';

  @override
  String get checkLocationOff => 'Naka-off ang lokasyon sa phone na ito.';

  @override
  String get checkLocationTurnOn => 'Buksan ang lokasyon';

  @override
  String get checkLocationBlocked =>
      'Naka-block ang lokasyon para sa FuelCue. Sa Settings, buksan ang Permissions, tapos Location, at piliin ang \"Allow only while using the app\".';

  @override
  String get checkLocationApproximate =>
      'Tantiyang lokasyon lang ang nakukuha ng FuelCue, kaya hindi masusukat nang tama ang ride. I-on ang \"Use precise location\".';

  @override
  String get checkLocationPrecise => 'Payagan ang eksaktong lokasyon';

  @override
  String get checkLocationUnavailable =>
      'Hindi makapagbigay ng lokasyon sa FuelCue ang phone na ito.';

  @override
  String get checkOpenSettings => 'Buksan ang Settings';

  @override
  String get checkNotificationsTitle => 'Mga notification';

  @override
  String get checkNotificationsReady =>
      'Lalabas din ang mga paalala sa lock screen, may mga button para sagutin.';

  @override
  String get checkNotificationsOff =>
      'Naka-off ang notifications. Hindi lalabas ang mga paalala sa lock screen, at hindi mo masasagot doon. Gagana pa rin ang boses at vibration.';

  @override
  String get checkNotificationsAllow => 'Payagan ang notifications';

  @override
  String get checkBatteryTitle => 'Baterya';

  @override
  String get checkBatteryBody =>
      'May mga phone na pinapatay ang app sa background para makatipid sa baterya, kahit nasa gitna ka ng ride. Doon titigil ang mga paalala. Para tuloy-tuloy ang paalala kahit patay ang screen, hayaang tumakbo ang FuelCue nang walang limit sa baterya.';

  @override
  String get checkBatterySteps =>
      'Sa susunod na screen, hanapin ang FuelCue at piliin ang \"Don\'t optimise\" o \"Unrestricted\". Sa ibang phone, \"No restrictions\" ang tawag dito.';

  @override
  String get checkBatteryOpen => 'Buksan ang battery settings';

  @override
  String get checkBatteryOnce =>
      'Isang beses lang ito lalabas. Nasa Settings din ito.';

  @override
  String get checkBatteryReady => 'Puwedeng tumakbo ang FuelCue sa background.';

  @override
  String get checkStart => 'Simulan ang ride';

  @override
  String get checkStartTimer => 'Simulan bilang timer';

  @override
  String get catchUpTitle => 'Habang nakahinto ka';

  @override
  String get catchUpRefill => 'Punuin ang mga bote';

  @override
  String catchUpDrink(String ml, String sips) {
    return 'Uminom ng $ml mL, mga $sips';
  }

  @override
  String catchUpEat(String what) {
    return 'Kumain ng $what';
  }

  @override
  String get catchUpElectrolytes => 'Lagyan ng electrolytes ang bote mo';

  @override
  String get catchUpCoolDown => 'Magpalamig sa lilim';

  @override
  String catchUpSpoken(String items) {
    return 'Habang nakahinto ka: $items';
  }

  @override
  String get catchUpAllDone => 'Tapos na lahat';

  @override
  String get cueTitleDrink => 'Inom';

  @override
  String get cueTitleEat => 'Kain';

  @override
  String get cueTitleDrinkEat => 'Inom at kain';

  @override
  String get cueTitleHeat => 'Babala sa init';

  @override
  String get cueTitleCoolDown => 'Huminto at magpalamig';

  @override
  String get cueTitleShade => 'Silong muna';

  @override
  String get cueTitleRefill => 'Mag-refill';

  @override
  String get cueTitleInfo => 'Paalala';

  @override
  String cueDrink(String sips) {
    return 'Inom muna. $sips.';
  }

  @override
  String get sipsOne => '1 malaking lagok';

  @override
  String sipsMany(String sips) {
    return '$sips malalaking lagok';
  }

  @override
  String get cueElectrolytes => 'Lagyan ng electrolytes ang susunod mong bote.';

  @override
  String cueEat(String what) {
    return 'Kain na: $what.';
  }

  @override
  String cueFirstBite(String what) {
    return 'Unang kagat. $what na ngayon, para hindi ka maubusan sa ikalawang oras.';
  }

  @override
  String cueClimbAhead(String what) {
    return 'May ahon sa unahan. Kumain na habang patag pa: $what.';
  }

  @override
  String cueTankLow(String what) {
    return 'Paubos na ang lakas mo. Kain na: $what.';
  }

  @override
  String cueDrinkAndEat(String sips, String what) {
    return 'Inom at kain. $sips, tapos $what.';
  }

  @override
  String cueReminder(String text) {
    return 'Paalala. $text';
  }

  @override
  String get cueRefill =>
      'Paubos na ang tubig mo. Mag-refill sa susunod na tindahan.';

  @override
  String cueRefillKm(String km) {
    return 'Paubos na ang tubig mo at $km km pa. Mag-refill sa susunod na tindahan.';
  }

  @override
  String get cueRefillEmpty =>
      'Ubos na ang tubig mo. Huminto at mag-refill bago tumuloy.';

  @override
  String get cueHeatDanger =>
      'Sobrang init. Bagalan, humanap ng lilim sa loob ng 10 minuto.';

  @override
  String get cueHeatExtreme =>
      'Lubhang mapanganib ang init. Huminto at sumilong na ngayon.';

  @override
  String get cueCoolDown =>
      'Huminto at magpalamig. Sumilong, uminom, at buhusan ng tubig ang ulo at batok. Kung hindi bumuti ang pakiramdam mo sa loob ng ilang minuto, humingi ng tulong.';

  @override
  String get cueShade =>
      'Silong muna. Humanap ng lilim at magpalamig nang ilang minuto.';

  @override
  String get cueMissedMeals =>
      'Dalawa na ang nalaktawan mo. Kumain sa susunod na ligtas na lugar, kundi mahihirapan ka sa huling oras.';

  @override
  String get cuePlainWater =>
      'Apat na oras na. Huwag puro tubig lang: maglagay ng electrolytes o kumain ng maalat.';

  @override
  String get cueWatchdog =>
      'Na-pause ng phone mo ang FuelCue at bumalik na. Tingnan kung nasaan ka na sa plano.';

  @override
  String cueWhatGrams(String g) {
    return 'mga $g g na carbs';
  }

  @override
  String portionHalf(String an, String food) {
    return 'kalahating $food';
  }

  @override
  String portionOne(String food) {
    return 'isang $food';
  }

  @override
  String portionOneAndHalf(String foods) {
    return 'isa\'t kalahating $foods';
  }

  @override
  String portionMany(String n, String foods) {
    return '$n $foods';
  }

  @override
  String portionManyAndHalf(String n, String foods) {
    return '$n at kalahating $foods';
  }

  @override
  String portionUnitOf(String unit, String food) {
    return '$unit ng $food';
  }

  @override
  String get portionServing => 'serving';

  @override
  String get portionSelfUnits => 'piraso, pc, katamtaman, maliit, malaki, buo';

  @override
  String get portionNamesAsTheyAre =>
      'suman, pandesal, puto, biko, turon, hopia, kamote, bibingka, kakanin, kutsinta, palitaw, maruya, ensaymada, lumpia, siopao, ginataan, champorado';

  @override
  String get reviewTitle => 'Balikan ang ride';

  @override
  String get reviewScore => 'Iskor sa fuel';

  @override
  String get reviewFullyFueled => 'Kumpleto ang fuel';

  @override
  String get reviewCarbs => 'Carbs';

  @override
  String get reviewFluid => 'Inumin';

  @override
  String get reviewCues => 'Mga nagawang paalala';

  @override
  String reviewOf(String actual, String plan) {
    return '$actual sa $plan';
  }

  @override
  String get reviewEnergy => 'Nagamit na enerhiya';

  @override
  String get reviewLessonTitle => 'Isang aral mula sa ride na ito';

  @override
  String get reviewRecoveryTitle => 'Ngayon, kumain nang maayos';

  @override
  String get reviewRecoveryBody =>
      'Sa loob ng isang oras, kumain ng normal na pagkain: kanin o tinapay, ulam na may protina gaya ng itlog, manok, isda o tokwa, at uminom hanggang mawala ang uhaw. Hindi ito ang oras para magtipid sa pagkain pagkatapos ng mahabang ride.';

  @override
  String get lessonHeatSymptoms =>
      'Nag-ulat ka ng pulikat o hilo. Sa susunod, umalis nang mas maaga, magdahan-dahan sa init, at uminom mula sa unang paalala.';

  @override
  String get lessonRanDry =>
      'Naubos ang tubig mo habang may padyak pa. Magdala ng mas marami, o magplano ng refill.';

  @override
  String get lessonSkippedFirstBite =>
      'Nilaktawan mo ang unang kagat. Ang maagang kain ang nagpapalakas sa huling oras.';

  @override
  String get lessonAteTooLittle =>
      'Wala pa sa kalahati ng target ang nakain mo. Magbaon ng gusto mong pagkain, at kumain sa bawat paalala.';

  @override
  String get lessonDrankTooLittle =>
      'Kulang na kulang ang nainom mo. Uminom kahit hindi ka pa nauuhaw.';

  @override
  String get lessonDrankTooMuch =>
      'Sobra-sobra ang nainom mo kaysa plano. Hindi mas mabuti ang mas marami: sundin ang mga paalala.';

  @override
  String get lessonFadedLate =>
      'Maganda ang fuel mo sa simula, tapos tumigil ka. Sa ikalawang hati ito pinakamahalaga.';

  @override
  String get lessonFullyFueled =>
      'Kumpleto ang fuel. Ganyan matapos nang malakas.';

  @override
  String get lessonAlmostThere =>
      'Malapit na. Ilang paalala pa at kumpleto na ang fuel ng ride na ito.';

  @override
  String get reviewAskEnergy => 'Naubusan ka ba ng lakas?';

  @override
  String get reviewAskStomach => 'Sumakit ba ang tiyan mo?';

  @override
  String get reviewFinish => 'Tapos';

  @override
  String get reviewTimeline => 'Ang nangyari';

  @override
  String get statusDone => 'Nagawa';

  @override
  String get statusAssumed => 'Ibinilang na nagawa';

  @override
  String get statusLater => 'Ipinagpaliban';

  @override
  String get statusSkipped => 'Nilaktawan';

  @override
  String get statusMissed => 'Hindi nasagot';

  @override
  String get statusPending => 'Bukas pa';

  @override
  String get baonTitle => 'Mga baon';

  @override
  String get baonApproximate =>
      'Tantiya lang ang mga numerong ito. Tingnan ang label ng mismong bibilhin mo.';

  @override
  String get baonMine => 'Sarili mo';

  @override
  String get baonBuiltIn => 'Karaniwang baon sa ride';

  @override
  String get baonAdd => 'Magdagdag ng sarili';

  @override
  String get baonEdit => 'I-edit ang pagkain';

  @override
  String get baonName => 'Pangalan';

  @override
  String get baonPortion => 'Ang isang portion ay (halimbawa: 1 piraso)';

  @override
  String get baonCarbs => 'Carbs sa isang portion (g)';

  @override
  String get baonSodium => 'Sodium sa isang portion (mg)';

  @override
  String get baonFluid => 'Likido sa isang portion (mL)';

  @override
  String get baonIsDrink => 'Inumin ito';

  @override
  String baonCarbsLine(String g, String portion) {
    return '$g g carbs kada $portion';
  }

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileMaxHr => 'Max heart rate (opsyonal)';

  @override
  String get profileHighCarb => 'Payagan ang hanggang 90 g kada oras';

  @override
  String get profileHighCarbLocked =>
      'Mabubuksan pagkatapos ng tatlong ride sa 60 g kada oras na walang sakit ng tiyan.';

  @override
  String get profileHighCarbNote =>
      'Para lang sa mahirap na ride na lampas tatlong oras.';

  @override
  String get sweatTitle => 'Mga sweat test';

  @override
  String get sweatNone =>
      'Wala pang sweat test. Hinuhulaan pa lang ng FuelCue mula sa init.';

  @override
  String get sweatRun => 'Mag-sweat test';

  @override
  String get sweatStep1 =>
      'Magtimbang bago mismo mag-ride, na kaunti lang ang suot.';

  @override
  String get sweatStep2 =>
      'Mag-ride nang mga isang oras. Tandaan kung gaano karami ang nainom mo.';

  @override
  String get sweatStep3 => 'Magpunas at magtimbang ulit, parehong suot.';

  @override
  String get sweatBefore => 'Timbang bago (kg)';

  @override
  String get sweatAfter => 'Timbang pagkatapos (kg)';

  @override
  String get sweatDrunk => 'Nainom (mL)';

  @override
  String get sweatUrine => 'Naihi (mL), kung mayroon';

  @override
  String get sweatDuration => 'Tagal ng padyak (minuto)';

  @override
  String get sweatHeat => 'Heat index habang nagra-ride (°C), kung alam mo';

  @override
  String sweatResult(String rate) {
    return 'Bilis ng pawis mo: $rate L kada oras';
  }

  @override
  String sweatLoss(String pct) {
    return '$pct% ang ibinaba ng timbang mo pagkatapos.';
  }

  @override
  String sweatImplausible(String rate) {
    return 'Mukhang mali ang $rate L kada oras. Tingnan ang mga numero at subukan ulit.';
  }

  @override
  String get sweatTooShort =>
      'Mag-ride nang hindi bababa sa 30 minuto para may silbi ang test.';

  @override
  String sweatRateLine(String rate) {
    return '$rate L/h';
  }

  @override
  String get historyTitle => 'Mga ride';

  @override
  String get historyEmpty => 'Dito lalabas ang mga natapos na ride.';

  @override
  String historyScore(String score) {
    return 'Iskor $score';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsCues => 'Mga paalala';

  @override
  String get settingsConfirm => 'Kapag hindi ko na-tap ang paalala';

  @override
  String get settingsConfirmAssume =>
      'Ibilang na nagawa pagkalipas ng 3 minuto';

  @override
  String get settingsConfirmTap => 'Ibilang lang kapag na-tap ko ang Tapos';

  @override
  String get settingsVoice => 'Boses';

  @override
  String get settingsVibration => 'Vibration';

  @override
  String get settingsKeepScreenOn =>
      'Panatilihing bukas ang screen habang nagra-ride';

  @override
  String get settingsKeepScreenOnNote =>
      'Tipid sa baterya kapag naka-off. Gagana pa rin ang boses at vibration kahit patay ang screen.';

  @override
  String get settingsBattery => 'Tumakbo sa background habang nagra-ride';

  @override
  String get settingsBatteryOk =>
      'Pinayagan na. Hindi dapat patayin ng phone mo ang FuelCue sa gitna ng ride.';

  @override
  String get settingsBatteryLimited =>
      'Baka patayin ng phone mo ang FuelCue sa background habang nagra-ride. I-tap para baguhin.';

  @override
  String get settingsPrivacy => 'Ang data mo';

  @override
  String get settingsRouteBackup =>
      'I-backup ang mga GPS route ko sa account ko';

  @override
  String get settingsRouteBackupNote =>
      'Naka-off: hindi aalis sa phone na ito ang mga ruta mo.';

  @override
  String get settingsExport => 'I-export ang data ko';

  @override
  String get settingsDelete => 'Burahin ang data ko';

  @override
  String get settingsDeleteTitle => 'Burahin lahat?';

  @override
  String get settingsDeleteBody =>
      'Permanente nitong buburahin ang lahat ng hawak ng FuelCue tungkol sa iyo sa phone na ito at, kung naka-sign in ka, sa account mo. Hindi na ito maibabalik.';

  @override
  String get settingsDeleteConfirm => 'Burahin lahat';

  @override
  String get settingsDeleted => 'Nabura na ang data mo.';

  @override
  String get settingsDeleteFailed =>
      'Hindi mabura ang account ngayon, kaya walang inalis. Tingnan ang koneksyon at subukan ulit.';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsAccountOff =>
      'Hindi naka-set up ang backup sa build na ito. Gumagana pa rin ang lahat sa phone na ito.';

  @override
  String get settingsSignInIntro =>
      'Mag-sign in para ma-backup ang data mo at maibalik sa bagong phone. Buo pa ring gumagana ang FuelCue kahit wala nito.';

  @override
  String get settingsEmail => 'Email';

  @override
  String get settingsSendCode => 'I-email sa akin ang code';

  @override
  String get settingsCode => 'Code mula sa email';

  @override
  String get settingsVerify => 'Mag-sign in';

  @override
  String settingsSignedIn(String email) {
    return 'Naka-sign in bilang $email';
  }

  @override
  String get settingsSyncNow => 'Mag-backup ngayon';

  @override
  String get settingsSyncOk => 'Na-backup na.';

  @override
  String get settingsSyncFailed =>
      'Hindi natapos ang backup. Ligtas ang data mo sa phone na ito at ipapadala sa susunod.';

  @override
  String get settingsSignOut => 'Mag-sign out';

  @override
  String get settingsAuthFailed =>
      'Hindi gumana. Tingnan ang email o ang code at subukan ulit.';

  @override
  String get settingsOtherAccountTitle =>
      'May data ng ibang account sa phone na ito';

  @override
  String get settingsOtherAccountBody =>
      'Naka-backup sa ibang account ang mga ride, plano at health data sa phone na ito. Walang ipapadala sa account na ito hangga\'t hindi ka pumipili kung ano ang gagawin sa mga ito.';

  @override
  String get settingsOtherAccountKeep => 'Idagdag sa account na ito';

  @override
  String settingsOtherAccountKeepTitle(String email) {
    return 'Idagdag ang data ng phone na ito sa $email?';
  }

  @override
  String get settingsOtherAccountKeepBody =>
      'Ib-backup sa account na ito ang lahat ng nasa phone na ito, pati ang naitala para sa ibang account. Gawin lang ito kung sa iyo lahat ng ito.';

  @override
  String get settingsOtherAccountKeepConfirm => 'Idagdag';

  @override
  String get settingsOtherAccountRemove => 'Burahin ang data sa phone na ito';

  @override
  String get settingsRemoveTitle => 'Burahin ang data sa phone na ito?';

  @override
  String get settingsRemoveBody =>
      'Mabubura sa phone na ito ang profile, mga ride, plano, pagkain at timbang mo. Mananatili ang mga backup sa kani-kanilang account. Pagkatapos, ida-download sa phone na ito ang backup ng account na ito.';

  @override
  String get settingsRemoveConfirm => 'Burahin';

  @override
  String get settingsSignOutTitle => 'Mag-sign out?';

  @override
  String get settingsSignOutBody => 'Mananatili ang backup mo sa account mo.';

  @override
  String get settingsSignOutRemove => 'Burahin din ang data sa phone na ito';

  @override
  String get settingsSignOutRemoveNote =>
      'Gawin ito kung may ibang gagamit ng phone na ito.';

  @override
  String get settingsSignOutFailed =>
      'Hindi ka ma-sign out ngayon, kaya walang binura. Tingnan ang koneksyon at subukan ulit.';

  @override
  String get settingsSignOutRemoveFailed =>
      'Naka-sign out ka na, pero hindi nabura ang data sa phone na ito. Pindutin ang Burahin ang data ko para subukan ulit.';

  @override
  String get settingsOtherAccountRideOpen =>
      'Tapusin muna ang ride mo. Pagkatapos, puwede mo nang idagdag sa account na ito ang data ng phone na ito.';

  @override
  String get settingsRideEnds =>
      'May ride kang hindi pa tapos. Ihihinto ito at buburahin, at wala ito sa anumang backup.';

  @override
  String get settingsRemoveFailed =>
      'Hindi nabura nang buo ang data sa phone na ito. Pindutin ang Burahin ang data sa phone na ito para subukan ulit.';

  @override
  String settingsSyncRefused(String items) {
    return 'Na-backup na, maliban sa hindi tinanggap ng server. Nasa phone na ito lang iyon: $items.';
  }

  @override
  String settingsSyncHeldBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'May $count item na nasa phone na ito lang: hindi ito tinanggap ng server.',
    );
    return '$_temp0';
  }

  @override
  String get syncItemProfile => 'profile';

  @override
  String get syncItemSweatTest => 'sweat test';

  @override
  String get syncItemFood => 'pagkain';

  @override
  String get syncItemPlan => 'plano ng ride';

  @override
  String get syncItemPlanItem => 'baong pagkain';

  @override
  String get syncItemRide => 'ride';

  @override
  String get syncItemCue => 'paalala';

  @override
  String get syncItemIntake => 'tala ng kinain o ininom';

  @override
  String get syncItemWeight => 'timbang';

  @override
  String get syncItemRoute => 'GPS route';

  @override
  String get settingsAbout => 'Tungkol sa FuelCue';

  @override
  String get settingsSources =>
      'Sumusunod ang mga target sa nalathalang gabay sa sports nutrition (Jeukendrup 2014; NATA 2017) at sa heat index bands ng PAGASA. Maingat na panimula ang mga ito, hindi reseta.';
}
