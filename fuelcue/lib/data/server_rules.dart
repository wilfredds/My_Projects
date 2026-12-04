/// What the server's CHECK constraints accept, mirrored on the phone.
///
/// supabase/migrations/ is the source of truth. Everything here is a copy of
/// it, and `test/data/server_rules_test.dart` reads the migrations and fails
/// if the two disagree in any way: a range, a stored precision, a
/// text length, an allowed word, or a CHECK this file does not know about.
///
/// Two things use it:
///
///  * the limits in `repository.dart`, which the forms validate against, so
///    that what a rider can type is what the server stores;
///  * [ServerRules.serverSafe], which the sync applies to every row it sends.
///    A row saved by an older version of the app (before these limits were
///    right) is brought inside the rules on its way up instead of being
///    refused for ever, which used to stop every later sync at that table.
library;

/// A number column's CHECK range and the precision the server keeps.
final class NumberRule {
  const NumberRule(this.min, this.max, {this.minExclusive = false, this.scale});

  final num min;
  final num max;

  /// True for `x > min` rather than `x >= min`.
  final bool minExclusive;

  /// Decimal places of a `numeric(p, s)` column, which the server rounds to
  /// before it checks. Null for integers and floating-point columns.
  final int? scale;

  /// [value] rounded as the server will round it, then moved inside the
  /// range.
  num clean(num value) {
    final s = scale;
    final rounded = s == null ? value : roundTo(value, s);
    final lowest = minExclusive ? min + (s == null ? 1 : 1 / _pow10(s)) : min;
    final clamped = rounded < lowest
        ? lowest
        : rounded > max
        ? max
        : rounded;
    // A numeric column stays a decimal; an integer column stays whole.
    if (s != null || value is! int) return clamped.toDouble();
    return clamped.round();
  }

  bool allows(num value) {
    final s = scale;
    final stored = s == null ? value : roundTo(value, s);
    return (minExclusive ? stored > min : stored >= min) && stored <= max;
  }

  @override
  bool operator ==(Object other) =>
      other is NumberRule &&
      other.min == min &&
      other.max == max &&
      other.minExclusive == minExclusive &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(min, max, minExclusive, scale);

  @override
  String toString() =>
      'NumberRule(${minExclusive ? '>' : '>='} $min, <= $max'
      '${scale == null ? '' : ', scale $scale'})';
}

/// [value] rounded to [places] decimal places, half away from zero, as
/// Postgres rounds a `numeric`.
double roundTo(num value, int places) {
  final factor = _pow10(places);
  // Through the decimal text, so 2.675 (really 2.67499...) is not pulled down.
  final shifted = num.parse((value * factor).toStringAsFixed(6));
  return shifted.round() / factor;
}

double _pow10(int places) {
  var factor = 1.0;
  for (var i = 0; i < places; i++) {
    factor *= 10;
  }
  return factor;
}

/// Characters no stored text may contain. The server refuses `<`, `>` and
/// anything Postgres counts as a control character (`[:cntrl:]`: U+0000 to
/// U+001F, U+007F to U+009F, and the line and paragraph separators). The
/// zero-width and direction-changing characters are allowed there but are
/// removed too, because they can make a name read differently from what it
/// is. A lone half of a surrogate pair cannot be sent as JSON text at all.
final _unsafeText = RegExp(
  r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u2028\u2029\u202A-\u202E'
  r'\u2066-\u2069<>]'
  r'|[\uD800-\uDBFF](?![\uDC00-\uDFFF])'
  r'|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]',
);

/// Whether [text] has a character the server refuses in free text.
bool hasRefusedCharacters(String text) => text.contains(RegExp('[<>]'));

/// Trims, collapses whitespace and replaces every character the server
/// refuses (see [_unsafeText]) with a space, then cuts to [max] characters.
/// Every free-text field passes through this.
///
/// The server counts characters as Unicode code points; Dart counts UTF-16
/// units, never fewer. Cutting at [max] units therefore always fits, and the
/// cut never splits an emoji in half.
String cleanText(String input, {required int max}) {
  final collapsed = input
      .replaceAll(_unsafeText, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (collapsed.length <= max) return collapsed;
  var end = max;
  final last = collapsed.codeUnitAt(end - 1);
  if (last >= 0xD800 && last <= 0xDBFF) end--;
  return collapsed.substring(0, end).trim();
}

abstract final class ServerRules {
  /// Table -> column -> range, for every numeric CHECK in the migration.
  static const numbers = <String, Map<String, NumberRule>>{
    'profiles': {
      'weight_kg': NumberRule(30, 250, scale: 2),
      'birth_year': NumberRule(1900, 2100),
      'max_heart_rate': NumberRule(100, 230),
    },
    'sweat_tests': {
      'weight_before_kg': NumberRule(30, 250, scale: 2),
      'weight_after_kg': NumberRule(30, 250, scale: 2),
      'fluid_drunk_ml': NumberRule(0, 5000),
      'urine_ml': NumberRule(0, 3000),
      'duration_min': NumberRule(20, 360),
      'heat_index_c': NumberRule(-10, 70, scale: 1),
      'sweat_rate_l_per_h': NumberRule(0, 5, scale: 2),
    },
    'foods': {
      'carbs_g': NumberRule(0, 200, scale: 1),
      'sodium_mg': NumberRule(0, 5000),
      'fluid_ml': NumberRule(0, 2000),
    },
    'ride_plans': {
      'distance_km': NumberRule(0, 600, minExclusive: true, scale: 2),
      'climb_m': NumberRule(0, 15000),
      'planned_duration_min': NumberRule(10, 1440),
      'bottles': NumberRule(0, 10),
      'bottle_ml': NumberRule(250, 1500),
      'heat_index_c': NumberRule(-10, 70, scale: 1),
      'carb_target_g_per_h': NumberRule(0, 90),
      'fluid_target_ml_per_h': NumberRule(0, 1000),
      'weather_lat': NumberRule(-90, 90, scale: 1),
      'weather_lon': NumberRule(-180, 180, scale: 1),
    },
    'plan_items': {'quantity': NumberRule(0, 50, minExclusive: true, scale: 1)},
    'rides': {
      'moving_seconds': NumberRule(0, 172800),
      'distance_km': NumberRule(0, 1000, scale: 2),
      'climb_m': NumberRule(0, 20000),
      'energy_kcal_low': NumberRule(0, 30000),
      'energy_kcal_high': NumberRule(0, 40000),
      'carb_target_g': NumberRule(0, 2200),
      'fluid_target_ml': NumberRule(0, 24000),
      'fueling_score': NumberRule(0, 100),
      // 0003_ride_results.sql
      'carbs_g': NumberRule(0, 10000, scale: 1),
      'fluid_ml': NumberRule(0, 50000, scale: 1),
      'carb_g_per_h': NumberRule(0, 300),
    },
    'cues': {
      'ride_clock_s': NumberRule(0, 172800),
      'carbs_g': NumberRule(0, 90, scale: 1),
      'fluid_ml': NumberRule(0, 1000),
    },
    'intake_logs': {
      'ride_clock_s': NumberRule(0, 172800),
      'carbs_g': NumberRule(0, 300, scale: 1),
      'fluid_ml': NumberRule(0, 3000),
      'sodium_mg': NumberRule(0, 10000),
    },
    'weight_logs': {'weight_kg': NumberRule(30, 250, scale: 2)},
    'ride_samples': {
      't_s': NumberRule(0, 172800),
      'lat': NumberRule(-90, 90),
      'lon': NumberRule(-180, 180),
      'speed_mps': NumberRule(0, 40),
      'heart_rate': NumberRule(30, 240),
    },
  };

  /// Table -> column -> longest allowed text, for every free-text column. All
  /// of them must also be non-blank and free of [hasRefusedCharacters] and
  /// control characters.
  static const texts = <String, Map<String, int>>{
    'foods': {
      'name': 60,
      'name_tl': 60,
      'portion_label': 40,
      'portion_label_tl': 40,
    },
    'ride_plans': {'name': 80},
    'rides': {'name': 80},
    'cues': {'text': 300},
  };

  /// The free-text columns of [texts] that may be NULL. One that is blank
  /// once cleaned is sent as NULL rather than as [blankText].
  static const optionalTexts = <String, Set<String>>{
    'foods': {'name_tl', 'portion_label_tl'},
    'rides': {'name'},
  };

  /// Table -> column -> the only words allowed.
  static const choices = <String, Map<String, Set<String>>>{
    'profiles': {
      'experience_level': {'beginner', 'intermediate'},
      'units': {'metric', 'imperial'},
      'language': {'en', 'tl'},
      'cue_confirmation': {'assume_done', 'tap_required'},
    },
    'ride_plans': {
      'intensity': {'easy', 'moderate', 'hard'},
      'heat_band': _heatBands,
    },
    'rides': {
      'heat_band': _heatBands,
      'status': {'active', 'finished', 'discarded'},
    },
    'cues': {
      'priority': {'heat', 'drink', 'eat', 'info'},
      'status': {'pending', 'done', 'later', 'skipped', 'missed'},
    },
    'intake_logs': {
      'source': {'cue', 'manual', 'catch_up'},
    },
  };

  static const _heatBands = {
    'none',
    'caution',
    'extreme_caution',
    'danger',
    'extreme_danger',
  };

  /// Table -> column -> the pattern an app-made identifier must match.
  static const patterns = <String, Map<String, String>>{
    'rides': {'lesson': r'^[a-z_]{1,40}$'},
    'cues': {'kind': r'^[a-z_]{1,32}$'},
  };

  /// Table -> column -> the most characters its JSON text may have. Both are
  /// JSON arrays.
  static const jsonArrays = <String, Map<String, int>>{
    'ride_plans': {'heat_forecast': 20000, 'route_profile': 200000},
  };

  /// The CHECKs that compare columns with each other, by constraint name.
  /// [serverSafe] keeps each of them.
  static const acrossColumns = {
    // The stored sweat rate must agree with its own inputs to 0.01 L/h.
    'sweat_tests_rate_matches_inputs',
    'rides_ended_after_started',
    'rides_energy_range_ordered',
    // Built-in food ids start with f00d0000-; the phone's ids are random
    // version-4 uuids and never do.
    'foods_builtin_id_reserved',
  };

  /// How far the stored sweat rate may be from the one the server works out
  /// again from the stored inputs.
  static const sweatRateTolerance = 0.01;

  /// Text put in place of a required text that is blank once cleaned (it
  /// held nothing but refused characters), so the row can still be saved.
  static const blankText = '-';

  /// A payload row for [table] (server column names, JSON values) brought
  /// inside every rule above. A row already inside them comes back
  /// unchanged.
  static Map<String, Object?> serverSafe(
    String table,
    Map<String, Object?> row,
  ) {
    final out = {...row};
    for (final MapEntry(key: column, value: rule)
        in (numbers[table] ?? const <String, NumberRule>{}).entries) {
      final value = out[column];
      if (value is num && value.isFinite) out[column] = rule.clean(value);
    }
    for (final MapEntry(key: column, value: max)
        in (texts[table] ?? const <String, int>{}).entries) {
      final value = out[column];
      if (value is! String) continue;
      final cleaned = cleanText(value, max: max);
      out[column] = cleaned.isNotEmpty
          ? cleaned
          : (optionalTexts[table]?.contains(column) ?? false)
          ? null
          : blankText;
    }
    switch (table) {
      case 'sweat_tests':
        _sweatRate(out);
      case 'rides':
        _rideOrder(out);
    }
    return out;
  }

  /// Works the rate out again from the inputs exactly as they will be
  /// stored, so it agrees with the server's own sum.
  static void _sweatRate(Map<String, Object?> row) {
    final before = row['weight_before_kg'];
    final after = row['weight_after_kg'];
    final drunk = row['fluid_drunk_ml'];
    final urine = row['urine_ml'] ?? 0;
    final minutes = row['duration_min'];
    if (before is! num ||
        after is! num ||
        drunk is! num ||
        urine is! num ||
        minutes is! num ||
        minutes <= 0) {
      return;
    }
    final rate = ((before - after) + (drunk - urine) / 1000) / (minutes / 60);
    final rule = numbers['sweat_tests']!['sweat_rate_l_per_h']!;
    // A rate outside 0 to 5 L/h cannot be stored honestly; it is left for
    // the server to refuse rather than changed into a different test.
    if (rule.allows(rate)) row['sweat_rate_l_per_h'] = rule.clean(rate);
  }

  static void _rideOrder(Map<String, Object?> row) {
    final started = DateTime.tryParse('${row['started_at']}');
    final ended = DateTime.tryParse('${row['ended_at']}');
    if (started != null && ended != null && ended.isBefore(started)) {
      // A phone clock set back mid-ride.
      row['ended_at'] = row['started_at'];
    }
    final low = row['energy_kcal_low'];
    final high = row['energy_kcal_high'];
    if (low is num && high is num && high < low) {
      row['energy_kcal_high'] = low;
    }
  }
}
