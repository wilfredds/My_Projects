/// How much of a full charge a ride may use: a rough guess for the brief.
///
/// [BLUEPRINT] "Battery | GPS for 5 hours drains older phones | Screen-off
/// voice mode, lower GPS sampling, battery estimate in the pre-ride brief".
///
/// THESE NUMBERS ARE ROUGH. None of them has been measured with FuelCue on
/// a phone (see README, "What is and is not verified"). They are typical
/// figures for ride-recording apps: percent of a full charge per hour, as a
/// range from a newer phone (low) to an older one (high). Measure them on
/// the first real rides, as the blueprint asks, and change them here: this
/// is the only place they live.
abstract final class BatteryDrain {
  /// The app itself: the ride's partial wake lock and one-second timer,
  /// spoken cues, vibration and notifications.
  static const appPerHour = (low: 1.0, high: 3.0);

  /// GPS at high accuracy, one fix every 3 s (`PhoneSensors.gpsInterval`),
  /// with the screen off. Screen-off recording apps commonly report about
  /// 3 to 8 percent an hour.
  static const gpsPerHour = (low: 3.0, high: 8.0);

  /// The screen held on outdoors, where it runs bright. Usually the largest
  /// single drain on a phone.
  static const screenOnPerHour = (low: 10.0, high: 20.0);

  /// Charge the rider should still have at the end of the ride, for a call
  /// or a map home.
  static const reservePercent = 20;
}

/// The guess for one ride, in whole percent of a full charge.
typedef BatteryGuess = ({int lowPercent, int highPercent, bool mayRunOut});

/// The guess for a ride of [duration], with GPS on or off and the screen
/// held on or not. With the phone's charge ([levelPercent]) known,
/// [BatteryGuess.mayRunOut] says whether the high end would leave less than
/// [BatteryDrain.reservePercent] at the finish.
BatteryGuess estimateBattery({
  required Duration duration,
  required bool gps,
  required bool screenOn,
  int? levelPercent,
}) {
  final hours = duration.inSeconds / Duration.secondsPerHour;
  var low = BatteryDrain.appPerHour.low;
  var high = BatteryDrain.appPerHour.high;
  if (gps) {
    low += BatteryDrain.gpsPerHour.low;
    high += BatteryDrain.gpsPerHour.high;
  }
  if (screenOn) {
    low += BatteryDrain.screenOnPerHour.low;
    high += BatteryDrain.screenOnPerHour.high;
  }
  // Rounded outwards to 5 %: anything finer would claim a precision these
  // numbers do not have.
  final lowPercent = ((low * hours) / 5).floor() * 5;
  final highPercent = ((high * hours) / 5).ceil() * 5;
  final level = levelPercent;
  return (
    lowPercent: lowPercent,
    highPercent: highPercent,
    mayRunOut:
        level != null && highPercent > level - BatteryDrain.reservePercent,
  );
}
