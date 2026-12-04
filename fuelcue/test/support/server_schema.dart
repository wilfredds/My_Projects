import 'dart:convert';
import 'dart:io';

// The server's schema, read from the real migrations
// (supabase/migrations/*.sql, in order): every table's columns, and every
// CHECK constraint, parsed into a form a fake server can enforce and a test
// can compare with the app's own copy (lib/data/server_rules.dart).
//
// The parser is deliberately strict: a CHECK whose shape it does not
// recognise throws, so a new kind of rule cannot slip past the tests
// unnoticed.

enum PgType {
  uuid,
  text,
  date,
  timestamptz,
  numeric,
  integer,
  float,
  boolean,
  jsonb,
}

class ServerColumn {
  ServerColumn(this.name, this.type, {this.scale, required this.notNull});

  final String name;
  final PgType type;

  /// Decimal places of a `numeric(p,s)`.
  final int? scale;
  final bool notNull;
}

/// One CHECK constraint, in one of the shapes the migration uses.
sealed class ServerCheck {
  const ServerCheck(this.table, this.name);

  final String table;

  /// The constraint's name, or null for an unnamed column CHECK.
  final String? name;
}

/// `col between min and max`, or `col > min and col <= max`.
final class RangeCheck extends ServerCheck {
  const RangeCheck(
    super.table,
    super.name, {
    required this.column,
    required this.min,
    required this.max,
    required this.minExclusive,
  });

  final String column;
  final num min;
  final num max;
  final bool minExclusive;
}

/// `char_length(col) <= n and char_length(btrim(col)) >= 1 and col !~ '[<>[:cntrl:]]'`.
final class TextCheck extends ServerCheck {
  const TextCheck(
    super.table,
    super.name, {
    required this.column,
    required this.max,
  });

  final String column;
  final int max;
}

/// `col in ('a', 'b')`.
final class ChoiceCheck extends ServerCheck {
  const ChoiceCheck(
    super.table,
    super.name, {
    required this.column,
    required this.allowed,
  });

  final String column;
  final Set<String> allowed;
}

/// `col ~ 'pattern'`.
final class PatternCheck extends ServerCheck {
  const PatternCheck(
    super.table,
    super.name, {
    required this.column,
    required this.pattern,
  });

  final String column;
  final String pattern;
}

/// `jsonb_typeof(col) = 'array' and char_length(col::text) < n`.
final class JsonArrayCheck extends ServerCheck {
  const JsonArrayCheck(
    super.table,
    super.name, {
    required this.column,
    required this.maxChars,
  });

  final String column;

  /// Strictly fewer characters than this.
  final int maxChars;
}

/// Anything comparing columns with each other. Always named.
final class AcrossColumnsCheck extends ServerCheck {
  const AcrossColumnsCheck(super.table, String super.name, this.expression);

  final String expression;
}

/// Everything parsed out of one migration.
class ServerSchema {
  ServerSchema(this.columns, this.checks);

  /// Table → column → definition, for every `create table public.x (...)`.
  final Map<String, Map<String, ServerColumn>> columns;
  final List<ServerCheck> checks;

  Iterable<ServerCheck> checksOn(String table) =>
      checks.where((check) => check.table == table);
}

ServerSchema parseServerSchema(String sql) {
  final tables = <String, Map<String, ServerColumn>>{};
  final checks = <ServerCheck>[];
  final createTable = RegExp(
    r'^create table public\.(\w+) \(\n(.*?)\n\);',
    multiLine: true,
    dotAll: true,
  );
  for (final match in createTable.allMatches(sql)) {
    final table = match.group(1)!;
    final columns = <String, ServerColumn>{};
    for (final piece in _splitTopLevel(_withoutComments(match.group(2)!))) {
      _definition(table, piece, columns, checks);
    }
    tables[table] = columns;
  }
  // Later migrations: `alter table public.x` on a line of its own, then one
  // `add column ...` or `add constraint ... check (...)` per comma.
  final alterTable = RegExp(
    r'^alter table public\.(\w+)\n(.*?);',
    multiLine: true,
    dotAll: true,
  );
  for (final match in alterTable.allMatches(sql)) {
    final table = match.group(1)!;
    final columns = tables[table];
    if (columns == null) {
      throw StateError('alter table of an unknown table: $table');
    }
    for (final piece in _splitTopLevel(_withoutComments(match.group(2)!))) {
      final definition = piece.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (definition.isEmpty) continue;
      final lower = definition.toLowerCase();
      if (lower.startsWith('add column ')) {
        _definition(table, definition.substring(11), columns, checks);
      } else if (lower.startsWith('add constraint ')) {
        _definition(table, definition.substring(4), columns, checks);
      } else {
        throw StateError('unrecognised alter table in $table: $definition');
      }
    }
  }
  return ServerSchema(tables, checks);
}

String _withoutComments(String body) => body
    .split('\n')
    .map((line) => line.replaceFirst(RegExp(r'--.*$'), ''))
    .join('\n');

/// One column or table constraint of [table], added to [columns] and
/// [checks].
void _definition(
  String table,
  String piece,
  Map<String, ServerColumn> columns,
  List<ServerCheck> checks,
) {
  final definition = piece.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (definition.isEmpty) return;
  final space = definition.indexOf(' ');
  final first = definition.substring(0, space).toLowerCase();
  if (first == 'constraint') {
    final named = RegExp(r'^constraint (\w+) check \((.*)\)$')
        .firstMatch(definition);
    if (named != null) {
      checks.add(_check(table, named.group(1), named.group(2)!.trim()));
    }
    return;
  }
  if (const {'primary', 'unique', 'foreign', 'check'}.contains(first)) {
    if (first == 'check') {
      throw StateError('unnamed table CHECK in $table: $definition');
    }
    return;
  }
  final name = first.replaceAll('"', '');
  final rest = definition.substring(space + 1).toLowerCase();
  final numeric = RegExp(r'^numeric\(\d+,(\d+)\)').firstMatch(rest);
  final type = switch (rest) {
    _ when numeric != null => PgType.numeric,
    _ when rest.startsWith('uuid') => PgType.uuid,
    _ when rest.startsWith('text') => PgType.text,
    _ when rest.startsWith('timestamptz') => PgType.timestamptz,
    _ when rest.startsWith('date') => PgType.date,
    _ when rest.startsWith('smallint') || rest.startsWith('integer') =>
      PgType.integer,
    _ when rest.startsWith('double precision') || rest.startsWith('real') =>
      PgType.float,
    _ when rest.startsWith('boolean') => PgType.boolean,
    _ when rest.startsWith('jsonb') => PgType.jsonb,
    _ => throw StateError('unrecognised column type in $table: $definition'),
  };
  if (columns.containsKey(name)) {
    throw StateError('$table.$name is defined twice');
  }
  columns[name] = ServerColumn(
    name,
    type,
    scale: numeric == null ? null : int.parse(numeric.group(1)!),
    notNull: rest.contains('not null') || rest.contains('primary key'),
  );
  // A column CHECK: `... check (expr)`, possibly followed by nothing.
  final original = definition.substring(space + 1);
  final at = original.toLowerCase().indexOf('check (');
  if (at >= 0) {
    final open = at + 'check '.length;
    final close = _closing(original, open);
    checks.add(_check(table, null, original.substring(open + 1, close).trim()));
  }
}

/// Every migration, in the order they are applied (by file name), as one
/// text.
String migrationsSql() {
  final files =
      Directory('supabase/migrations')
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.sql'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return [for (final file in files) file.readAsStringSync()].join('\n');
}

final ServerSchema serverSchemaFile = parseServerSchema(migrationsSql());

ServerCheck _check(String table, String? name, String expression) {
  const number = r'(-?\d+(?:\.\d+)?)';
  final between = RegExp('^"?(\\w+)"? between $number and $number\$')
      .firstMatch(expression);
  if (between != null) {
    return RangeCheck(
      table,
      name,
      column: between.group(1)!,
      min: num.parse(between.group(2)!),
      max: num.parse(between.group(3)!),
      minExclusive: false,
    );
  }
  final openRange = RegExp('^"?(\\w+)"? > $number and "?(\\w+)"? <= $number\$')
      .firstMatch(expression);
  if (openRange != null && openRange.group(1) == openRange.group(3)) {
    return RangeCheck(
      table,
      name,
      column: openRange.group(1)!,
      min: num.parse(openRange.group(2)!),
      max: num.parse(openRange.group(4)!),
      minExclusive: true,
    );
  }
  final text = RegExp(
    r'^char_length\("?(\w+)"?\) <= (\d+) '
    r'and char_length\(btrim\("?(\w+)"?\)\) >= 1 '
    r'and "?(\w+)"? !~ '
    "'"
    r'\[<>\[:cntrl:\]\]'
    "'"
    r'$',
  ).firstMatch(expression);
  if (text != null &&
      text.group(1) == text.group(3) &&
      text.group(1) == text.group(4)) {
    return TextCheck(
      table,
      name,
      column: text.group(1)!,
      max: int.parse(text.group(2)!),
    );
  }
  final choice = RegExp(r"^(\w+) in \(((?:'[a-z_]+'(?:, )?)+)\)$")
      .firstMatch(expression);
  if (choice != null) {
    return ChoiceCheck(
      table,
      name,
      column: choice.group(1)!,
      allowed: {
        for (final word in RegExp(r"'([a-z_]+)'").allMatches(choice.group(2)!))
          word.group(1)!,
      },
    );
  }
  final pattern = RegExp(r"^(\w+) ~ '([^']*)'$").firstMatch(expression);
  if (pattern != null) {
    return PatternCheck(
      table,
      name,
      column: pattern.group(1)!,
      pattern: pattern.group(2)!,
    );
  }
  final json = RegExp(
    r"^jsonb_typeof\((\w+)\) = 'array' and char_length\((\w+)::text\) < (\d+)$",
  ).firstMatch(expression);
  if (json != null && json.group(1) == json.group(2)) {
    return JsonArrayCheck(
      table,
      name,
      column: json.group(1)!,
      maxChars: int.parse(json.group(3)!),
    );
  }
  if (name == null) {
    throw StateError('unrecognised column CHECK in $table: $expression');
  }
  return AcrossColumnsCheck(table, name, expression);
}

/// The index of the `)` that closes the `(` at [open].
int _closing(String text, int open) {
  var depth = 0;
  var inString = false;
  for (var i = open; i < text.length; i++) {
    final char = text[i];
    if (char == "'") inString = !inString;
    if (inString) continue;
    if (char == '(') depth++;
    if (char == ')' && --depth == 0) return i;
  }
  throw StateError('unbalanced parentheses: $text');
}

/// Splits on commas that are outside parentheses and string literals.
List<String> _splitTopLevel(String body) {
  final pieces = <String>[];
  final current = StringBuffer();
  var depth = 0;
  var inString = false;
  for (final char in body.split('')) {
    if (char == "'") inString = !inString;
    if (!inString) {
      if (char == '(') depth++;
      if (char == ')') depth--;
      if (char == ',' && depth == 0) {
        pieces.add(current.toString());
        current.clear();
        continue;
      }
    }
    current.write(char);
  }
  pieces.add(current.toString());
  return pieces;
}

/// [value] as Postgres stores it in a `numeric(p, scale)`: it reads the
/// number's JSON text, which is exact decimal, and rounds half away from
/// zero. (70.255 becomes 70.26, although the double nearest 70.255 is a
/// little below it and `toStringAsFixed(2)` gives 70.25.)
double pgNumeric(num value, int scale) {
  final text = value.toString();
  if (text.contains('e') || text.contains('E')) {
    return double.parse(value.toStringAsFixed(scale));
  }
  final negative = text.startsWith('-');
  final parts = (negative ? text.substring(1) : text).split('.');
  final fraction = parts.length > 1 ? parts[1] : '';
  if (fraction.length <= scale) return value.toDouble();
  var digits = BigInt.parse(parts[0] + fraction.substring(0, scale));
  if (fraction.codeUnitAt(scale) >= '5'.codeUnitAt(0)) digits += BigInt.one;
  final result = digits.toDouble() / BigInt.from(10).pow(scale).toDouble();
  return negative ? -result : result;
}

// ---------------------------------------------------------------------------
//  Evaluating the CHECKs, the way Postgres would, on a row in stored form
// ---------------------------------------------------------------------------

/// What Postgres's `[:cntrl:]` matches (glibc's class: C0, DEL, C1, and the
/// line and paragraph separators).
final _pgControl = RegExp(r'[\u0000-\u001F\u007F-\u009F\u2028\u2029]');

/// The names of the CHECKs [row] (stored form: numerics already rounded to
/// their scale, `user_id` filled in) breaks. A NULL leaves a CHECK unknown,
/// which Postgres counts as passing.
List<String> brokenChecks(
  ServerSchema schema,
  String table,
  Map<String, Object?> row,
) {
  final broken = <String>[];
  for (final check in schema.checksOn(table)) {
    final ok = switch (check) {
      RangeCheck(:final column, :final min, :final max, :final minExclusive) =>
        switch (row[column]) {
          null => true,
          final num v => (minExclusive ? v > min : v >= min) && v <= max,
          _ => false,
        },
      TextCheck(:final column, :final max) => switch (row[column]) {
        null => true,
        final String v =>
          v.runes.length <= max &&
              v.replaceAll(RegExp('^ +| +\$'), '').isNotEmpty &&
              !v.contains(RegExp('[<>]')) &&
              !v.contains(_pgControl),
        _ => false,
      },
      ChoiceCheck(:final column, :final allowed) =>
        row[column] == null || allowed.contains(row[column]),
      PatternCheck(:final column, :final pattern) => switch (row[column]) {
        null => true,
        final String v => RegExp(pattern).hasMatch(v),
        _ => false,
      },
      JsonArrayCheck(:final column, :final maxChars) => switch (row[column]) {
        null => true,
        final List<Object?> v => jsonEncode(v).length < maxChars,
        _ => false,
      },
      AcrossColumnsCheck(:final name) => _acrossColumns(name!, row),
    };
    if (!ok) broken.add(check.name ?? '$table.${_columnOf(check)}');
  }
  return broken;
}

String _columnOf(ServerCheck check) => switch (check) {
  RangeCheck(:final column) ||
  TextCheck(:final column) ||
  ChoiceCheck(:final column) ||
  PatternCheck(:final column) ||
  JsonArrayCheck(:final column) => column,
  AcrossColumnsCheck() => '?',
};

/// The CHECKs that compare columns, written out from the migration by hand.
/// An unknown name fails: the fake must be taught every one.
bool _acrossColumns(String name, Map<String, Object?> row) {
  switch (name) {
    case 'sweat_tests_rate_matches_inputs':
      final rate = row['sweat_rate_l_per_h'] as num?;
      final before = row['weight_before_kg'] as num?;
      final after = row['weight_after_kg'] as num?;
      final drunk = row['fluid_drunk_ml'] as num?;
      final urine = row['urine_ml'] as num? ?? 0;
      final minutes = row['duration_min'] as num?;
      if ([rate, before, after, drunk, minutes].contains(null)) return true;
      if (minutes == 0) return true; // nullif(): unknown, left to the range
      // In exact decimal arithmetic, as Postgres does it: hundredths.
      final derived =
          ((before! - after!) + (drunk! - urine) / 1000) / (minutes! / 60);
      return (rate! - derived).abs() <= 0.01 + 1e-9;
    case 'rides_ended_after_started':
      final started = row['started_at'];
      final ended = row['ended_at'];
      if (started == null || ended == null) return true;
      return !DateTime.parse('$ended').isBefore(DateTime.parse('$started'));
    case 'rides_energy_range_ordered':
      final low = row['energy_kcal_low'] as num?;
      final high = row['energy_kcal_high'] as num?;
      return low == null || high == null || high >= low;
    case 'foods_builtin_id_reserved':
      return row['user_id'] == null || !'${row['id']}'.startsWith('f00d0000-');
  }
  throw StateError('the fake server does not know the CHECK $name');
}
