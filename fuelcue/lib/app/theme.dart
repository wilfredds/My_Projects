import 'package:material_ui/material_ui.dart';

/// The four meanings colour carries in FuelCue. A rider glancing down at
/// 30 km/h reads colour before words, so each one means a single thing
/// everywhere in the app:
///
///  * blue: water
///  * amber: food
///  * red: heat and danger
///  * green: done, on plan
///
/// Colour is never the only signal: every use also has an icon or a word,
/// for riders who cannot tell red from green.
@immutable
final class FuelColors extends ThemeExtension<FuelColors> {
  const FuelColors({
    required this.drink,
    required this.onDrink,
    required this.eat,
    required this.onEat,
    required this.heat,
    required this.onHeat,
    required this.ok,
    required this.onOk,
    required this.track,
  });

  final Color drink;
  final Color onDrink;
  final Color eat;
  final Color onEat;
  final Color heat;
  final Color onHeat;
  final Color ok;
  final Color onOk;

  /// The empty part of a gauge.
  final Color track;

  static const light = FuelColors(
    drink: Color(0xFF0369A1),
    onDrink: Color(0xFFFFFFFF),
    eat: Color(0xFFB45309),
    onEat: Color(0xFFFFFFFF),
    heat: Color(0xFFB91C1C),
    onHeat: Color(0xFFFFFFFF),
    ok: Color(0xFF15803D),
    onOk: Color(0xFFFFFFFF),
    track: Color(0xFFE2E8F0),
  );

  static const dark = FuelColors(
    drink: Color(0xFF7DD3FC),
    onDrink: Color(0xFF082F49),
    eat: Color(0xFFFCD34D),
    onEat: Color(0xFF451A03),
    heat: Color(0xFFFCA5A5),
    onHeat: Color(0xFF450A0A),
    ok: Color(0xFF86EFAC),
    onOk: Color(0xFF052E16),
    track: Color(0xFF334155),
  );

  static FuelColors of(BuildContext context) =>
      Theme.of(context).extension<FuelColors>() ?? light;

  @override
  FuelColors copyWith() => this;

  @override
  FuelColors lerp(ThemeExtension<FuelColors>? other, double t) {
    if (other is! FuelColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return FuelColors(
      drink: mix(drink, other.drink),
      onDrink: mix(onDrink, other.onDrink),
      eat: mix(eat, other.eat),
      onEat: mix(onEat, other.onEat),
      heat: mix(heat, other.heat),
      onHeat: mix(onHeat, other.onHeat),
      ok: mix(ok, other.ok),
      onOk: mix(onOk, other.onOk),
      track: mix(track, other.track),
    );
  }
}

/// Spacing steps. Everything is a multiple of 4.
abstract final class Gap {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 16.0;
  static const l = 24.0;
  static const xl = 32.0;
}

/// Sizes that exist for safety, not taste.
abstract final class Touch {
  /// The smallest thing a finger is asked to hit anywhere in the app.
  static const min = 48.0;

  /// The smallest thing a finger is asked to hit while riding: gloves,
  /// sweat, a moving handlebar.
  static const ride = 64.0;

  /// The smallest cue text on the ride screen.
  static const cueText = 28.0;
}

abstract final class FuelTheme {
  static const _navy = Color(0xFF0F172A);
  static const _paper = Color(0xFFF8FAFC);

  static ThemeData light() => _build(
    ColorScheme.fromSeed(
      seedColor: _navy,
      brightness: Brightness.light,
      primary: _navy,
      onPrimary: Colors.white,
      surface: _paper,
      onSurface: _navy,
      error: FuelColors.light.heat,
    ),
    FuelColors.light,
  );

  static ThemeData dark() => _build(
    ColorScheme.fromSeed(
      seedColor: _navy,
      brightness: Brightness.dark,
      primary: const Color(0xFFE2E8F0),
      onPrimary: _navy,
      surface: const Color(0xFF0B1220),
      onSurface: const Color(0xFFF1F5F9),
      error: FuelColors.dark.heat,
      onError: FuelColors.dark.onHeat,
    ),
    FuelColors.dark,
  );

  static ThemeData _build(ColorScheme scheme, FuelColors fuel) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

    return base.copyWith(
      extensions: [fuel],
      scaffoldBackgroundColor: scheme.surface,
      textTheme: text.copyWith(
        bodyLarge: text.bodyLarge?.copyWith(fontSize: 17, height: 1.4),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 15, height: 1.4),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(Touch.min, 52),
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(Touch.min, 52),
          shape: shape,
          textStyle: buttonText,
          side: BorderSide(color: scheme.outline, width: 1.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(Touch.min, Touch.min),
          textStyle: buttonText,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        helperMaxLines: 3,
        errorMaxLines: 3,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          ),
        ),
      ),
      listTileTheme: const ListTileThemeData(minVerticalPadding: 12),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    );
  }
}
