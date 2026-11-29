import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/app/router/app_router.dart';
import 'package:ride_doctor/app/widgets/form_fields.dart';
import 'package:ride_doctor/app/widgets/heat_badge.dart';
import 'package:ride_doctor/features/plan/data/plan_providers.dart';
import 'package:ride_doctor/features/weather/data/open_meteo.dart';
import 'package:ride_doctor/features/weather/data/weather_providers.dart';
import 'package:ride_doctor/features/weather/domain/forecast.dart';
import 'package:ride_doctor/features/weather/domain/ride_window.dart';
import 'package:ride_doctor/features/weather/domain/weather_status.dart';
import 'package:ride_doctor/l10n/l10n.dart';

/// Heat and rain for today at the rider's town, with the credit Open-Meteo's
/// licence asks for (ADR-0026). The ride window itself is on the session
/// card; this says how sure the forecast is.
class WeatherCard extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final place = ref.watch(weatherPlaceProvider).value;
    if (place == null) {
      return SectionCard(
        title: l10n.weatherTitle,
        children: [
          PromptRow(
            text: l10n.weatherChooseTown,
            actionLabel: l10n.weatherChooseTownButton,
            onPressed: () => context.push(AppRoutes.town),
          ),
        ],
      );
    }
    final status = ref.watch(weatherStatusProvider).value;
    final today = ref.watch(planProvider)?.today;
    final window = today?.window;
    final material = MaterialLocalizations.of(context);

    String? problem(WeatherProblem? p) => switch (p) {
      null => null,
      WeatherProblem.offline => l10n.weatherOffline,
      WeatherProblem.busy => l10n.weatherBusy,
      WeatherProblem.serviceError => l10n.weatherServiceError,
      WeatherProblem.unreadable => l10n.weatherUnreadable,
    };

    return SectionCard(
      title: l10n.weatherTitle,
      children: [
        Text(l10n.weatherAt(place.label), style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        switch (status) {
          WeatherReady(:final forecast, :final freshness, problem: final p) =>
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (window != null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      HeatBadge(window.heatRisk),
                      Text(_rain(l10n, window)),
                      if (window.thunderstorm) Text(l10n.thunderAlert),
                    ],
                  ),
                if (freshness == ForecastFreshness.stale)
                  Text(
                    l10n.weatherOld(
                      material.formatTimeOfDay(
                        TimeOfDay.fromDateTime(forecast.fetchedAt),
                      ),
                    ),
                  ),
                if (problem(p) case final text?) Text(text),
              ],
            ),
          WeatherUnavailable(problem: final p) => Text(problem(p)!),
          null => Text(l10n.weatherNoForecast),
        },
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: () =>
                  ref.read(weatherStatusProvider.notifier).refresh(),
              child: Text(l10n.weatherRefresh),
            ),
            TextButton(
              onPressed: () => context.push(AppRoutes.town),
              child: Text(l10n.weatherChangeTown),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Credit required next to every display of the data (CC BY 4.0).
        Text(openMeteoCredit, style: theme.textTheme.bodySmall),
        Text(l10n.weatherLicence, style: theme.textTheme.bodySmall),
      ],
    );
  }

  String _rain(AppLocalizations l10n, RideWindow window) =>
      switch (window.rain) {
        RainLevel.unlikely => l10n.rainUnlikely,
        RainLevel.possible => l10n.rainPossible,
        RainLevel.likely => l10n.rainLikely,
        RainLevel.unknown => l10n.rainUnknown,
      };
}
