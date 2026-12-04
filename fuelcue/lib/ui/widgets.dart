import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../l10n/app_localizations.dart';
import 'format.dart';

/// A number the rider types, checked against a range before it is used.
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.controller,
    required this.label,
    required this.min,
    required this.max,
    this.helper,
    this.decimal = false,
    this.decimals,
    this.optional = false,
    this.onChanged,
    this.textInputAction = TextInputAction.next,
  });

  final TextEditingController controller;
  final String label;
  final num min;
  final num max;
  final String? helper;
  final bool decimal;

  /// The most digits allowed after the decimal point, when the value is
  /// stored with that precision. Null for no limit.
  final int? decimals;
  final bool optional;
  final ValueChanged<String>? onChanged;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          RegExp(decimal ? r'[0-9.,]' : r'[0-9]'),
        ),
        LengthLimitingTextInputFormatter(8),
      ],
      textInputAction: textInputAction,
      onChanged: onChanged,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(labelText: label, helperText: helper),
      validator: (text) {
        if (text == null || text.trim().isEmpty) {
          return optional ? null : l10n.fieldRequired;
        }
        final value = Fmt.parse(text);
        if (value == null) return l10n.fieldNumber;
        if (value < min || value > max) {
          return l10n.fieldRange(Fmt.number(min), Fmt.number(max));
        }
        final places = decimals;
        if (places != null) {
          final fraction = text.trim().replaceAll(',', '.').split('.');
          if (fraction.length > 1 && fraction.last.length > places) {
            return l10n.fieldDecimals(places);
          }
        }
        return null;
      },
    );
  }
}

/// A titled group of related content.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.icon,
    this.accent,
    required this.children,
  });

  final String? title;
  final IconData? icon;
  final Color? accent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gap.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.s),
                child: Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: accent ?? theme.colorScheme.primary),
                      const SizedBox(width: Gap.s),
                    ],
                    Expanded(
                      child: Text(
                        title!,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// How serious a notice is. Each tone has its own icon as well as its own
/// colour, so the meaning does not depend on telling colours apart.
enum Tone { info, good, warn, danger }

/// A short notice with an icon.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.tone = Tone.info, this.action});

  final String text;
  final Tone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fuel = FuelColors.of(context);
    final (IconData icon, Color color) = switch (tone) {
      Tone.info => (Icons.info_outline, scheme.onSurfaceVariant),
      Tone.good => (Icons.check_circle_outline, fuel.ok),
      Tone.warn => (Icons.warning_amber_rounded, fuel.eat),
      Tone.danger => (Icons.dangerous_outlined, fuel.heat),
    };
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          if (action != null)
            Align(alignment: AlignmentDirectional.centerEnd, child: action),
        ],
      ),
    );
  }
}

/// A horizontal level, such as the fuel tank or the bottle.
class Gauge extends StatelessWidget {
  const Gauge({
    super.key,
    required this.label,
    required this.icon,
    required this.fraction,
    required this.color,
    this.caption,
    this.levelWords,
  });

  final String label;
  final IconData icon;

  /// 0 to 1, or null when the level is not known.
  final double? fraction;
  final Color color;
  final String? caption;

  /// A rough level in words, for a gauge that is a picture rather than a
  /// measurement. When set, no exact percentage is shown, and a screen
  /// reader hears these words instead of one.
  final String? levelWords;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = fraction?.clamp(0.0, 1.0);
    final percent = level == null || levelWords != null
        ? ''
        : '${(level * 100).round()}%';
    // One label with everything the screen shows, caption included.
    final spoken = [
      label,
      if (level != null) levelWords ?? percent,
      ?caption,
    ].where((part) => part.isNotEmpty).join(', ');
    return Semantics(
      container: true,
      label: spoken,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  percent,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: level ?? 0,
                minHeight: 14,
                color: color,
                backgroundColor: FuelColors.of(context).track,
              ),
            ),
            if (caption != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(caption!, style: theme.textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}

/// A "minus, number, plus" control with full-size targets.
class CountStepper extends StatelessWidget {
  const CountStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.min = 0,
    this.max = 20,
    this.step = 1,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final String label;
  final double min;
  final double max;
  final double step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: '$label −',
          constraints: const BoxConstraints(
            minWidth: Touch.min,
            minHeight: Touch.min,
          ),
          onPressed: value - step < min ? null : () => onChanged(value - step),
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 44,
          child: Text(
            Fmt.number(value),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            semanticsLabel: '$label ${Fmt.number(value)}',
          ),
        ),
        IconButton.outlined(
          tooltip: '$label +',
          constraints: const BoxConstraints(
            minWidth: Touch.min,
            minHeight: Touch.min,
          ),
          onPressed: value + step > max ? null : () => onChanged(value + step),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// Shows what is loading or what went wrong, in the same place the content
/// will appear.
class Loading extends StatelessWidget {
  const Loading({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

/// The standard page padding with a readable maximum width, so the app
/// still looks intended on a tablet or in landscape.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.bottom});

  final List<Widget> children;

  /// A button bar pinned under the scrolling content.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    // Not lazy on purpose: these pages are short, and building all of
    // them keeps scroll position and screen-reader order stable.
    final list = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Gap.m, Gap.m, Gap.m, Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const SizedBox(height: Gap.m),
            child,
          ],
        ],
      ),
    );
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: bottom == null
              ? list
              : Column(
                  children: [
                    Expanded(child: list),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Gap.m,
                        Gap.s,
                        Gap.m,
                        Gap.m,
                      ),
                      child: bottom,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
