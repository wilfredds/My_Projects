import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

/// How numbers, times and durations are written, in one place so every
/// screen writes them the same way.
abstract final class Fmt {
  /// 1:05:09 or 5:09. For the running ride clock.
  static String clock(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '${d.inMinutes}:$s';
  }

  /// "2 h 30 min" or "45 min".
  static String duration(L10n l10n, Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return h > 0
        ? l10n.unitHoursMinutes(h.toString(), m.toString())
        : l10n.unitMinutes(m.toString());
  }

  /// A whole number, or one decimal when it has one: 23, 0.5, 67.5.
  static String number(num value) {
    final rounded = (value * 10).round() / 10;
    return rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : rounded.toStringAsFixed(1);
  }

  static String whole(num value) => value.round().toString();

  /// "6:30 AM" in the phone's time zone.
  static String timeOfDay(DateTime at, String locale) =>
      DateFormat.jm(locale).format(at.toLocal());

  /// "May 10, 6:30 AM".
  static String dayAndTime(DateTime at, String locale) =>
      DateFormat.MMMd(locale).add_jm().format(at.toLocal());

  /// "Sun, May 10".
  static String day(DateTime at, String locale) =>
      DateFormat.MMMEd(locale).format(at.toLocal());

  /// Reads a number typed with either a dot or a comma.
  static double? parse(String? text) {
    if (text == null) return null;
    final cleaned = text.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    final value = double.tryParse(cleaned);
    return value == null || !value.isFinite ? null : value;
  }
}
