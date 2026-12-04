import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/db/database.dart';
import '../../data/gpx_parser.dart';
import '../../data/repository.dart';
import '../../data/weather_client.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'brief_screen.dart';
import 'ride_check_screen.dart';

/// Step 3 of the app's loop: tell FuelCue the ride.
///
/// Everything here can be typed by hand. The two helpers (GPX import and
/// the forecast) only fill in fields the rider could have filled in
/// themselves, so the planner works with no signal and no files.
class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key, this.planId});

  /// A saved plan to open, or null for a new one.
  final String? planId;

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _distance = TextEditingController();
  final _climb = TextEditingController(text: '0');
  final _hours = TextEditingController(text: '2');
  final _minutes = TextEditingController(text: '0');
  final _bottleMl = TextEditingController(text: '750');
  final _heatManual = TextEditingController();

  String? _planId;
  TimeOfDay _start = const TimeOfDay(hour: 6, minute: 0);
  Intensity _intensity = Intensity.moderate;
  double _bottles = 2;
  RouteProfile? _route;
  List<HeatPoint> _forecast = const [];
  double? _weatherLat;
  double? _weatherLon;

  /// The start and length [_forecast] was fetched for. Its points are
  /// offsets from that start and stop an hour after that length, so they
  /// mean nothing for any other start or length.
  DateTime? _forecastStart;
  Duration? _forecastDuration;
  final Map<String, double> _packed = {};

  String? _routeNote;
  String? _heatNote;
  bool _routeFailed = false;
  bool _heatFailed = false;
  bool _busy = false;
  bool _durationBad = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    final now = TimeOfDay.now();
    // The next quarter hour: a start time that is never already in the past.
    final minutes = ((now.hour * 60 + now.minute) ~/ 15 + 1) * 15;
    _start = TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60);
    _load();
  }

  Future<void> _load() async {
    final id = widget.planId;
    if (id != null) {
      final draft = await ref.read(repositoryProvider).planDraft(id);
      if (draft != null && mounted) {
        final local = draft.startTime.toLocal();
        _planId = draft.id;
        _name.text = draft.name;
        _distance.text = Fmt.number(draft.distanceKm);
        _climb.text = draft.climbM.toString();
        _hours.text = draft.duration.inHours.toString();
        _minutes.text = draft.duration.inMinutes.remainder(60).toString();
        _bottleMl.text = draft.bottleMl.toString();
        _start = TimeOfDay(hour: local.hour, minute: local.minute);
        _intensity = draft.intensity;
        _bottles = draft.bottles.toDouble();
        _route = draft.route;
        for (final item in draft.packed) {
          _packed[item.food.id] = item.quantity;
        }
        // A saved forecast is for the day it was fetched, not for today.
        _forecast = const [];
      }
    }
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _distance,
      _climb,
      _hours,
      _minutes,
      _bottleMl,
      _heatManual,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Duration get _duration => Duration(
    hours: int.tryParse(_hours.text) ?? 0,
    minutes: int.tryParse(_minutes.text) ?? 0,
  );

  /// The chosen time today, or tomorrow when that time has already gone.
  DateTime get _startTime {
    final now = DateTime.now();
    var start = DateTime(
      now.year,
      now.month,
      now.day,
      _start.hour,
      _start.minute,
    );
    if (start.isBefore(now.subtract(const Duration(minutes: 30)))) {
      start = start.add(const Duration(days: 1));
    }
    return start;
  }

  Future<void> _importGpx() async {
    final l10n = L10n.of(context);
    setState(() => _busy = true);
    try {
      final route = await ref.read(gpxPickerProvider)();
      if (route == null || !mounted) return;
      final km = roundTo(
        math.min(route.distanceKm, Limits.planDistanceKmMax),
        Limits.distanceDecimals,
      );
      final tooLong = route.distanceKm > Limits.planDistanceKmMax;
      // [BLUEPRINT] Accuracy: climbing measured by GPS altitude is "poor"
      // and shown "rounded to 10 m"; a figure to the metre would claim
      // more than the file can give.
      final climb = math.min(
        (route.climbM / 10).round() * 10,
        Limits.climbMMax,
      );
      setState(() {
        _route = route.profile;
        _distance.text = Fmt.number(km);
        _climb.text = climb.toString();
        if (_name.text.trim().isEmpty && route.name != null) {
          _name.text = cleanText(route.name!, max: Limits.planNameMax);
        }
        _routeFailed = false;
        _routeNote = [
          l10n.planGpxLoaded(Fmt.number(km), climb.toString()),
          if (tooLong)
            l10n.planGpxTooLong(Fmt.number(Limits.planDistanceKmMax)),
        ].join(' ');
      });
    } on GpxException {
      if (mounted) {
        setState(() {
          _routeFailed = true;
          _routeNote = l10n.planGpxFailed;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fetchForecast() async {
    final l10n = L10n.of(context);
    final lookUp = ref.read(placeLookupProvider);
    setState(() => _busy = true);
    try {
      final allowed = await askLocationForForecast(
        ref.read(phoneReadinessProvider),
        ref.read(repositoryProvider),
      );
      final place = allowed ? await lookUp() : null;
      if (!mounted) return;
      if (place == null) {
        setState(() {
          _heatFailed = true;
          _heatNote = l10n.planHeatNoLocation;
        });
        return;
      }
      final duration = _duration.inMinutes >= Limits.durationMinMin
          ? _duration
          : const Duration(hours: 2);
      // What the forecast is asked for; the fields may change while it
      // loads.
      final start = _startTime;
      final typed = _duration;
      final points = await ref
          .read(weatherClientProvider)
          .heatForecast(
            latitude: place.latitude,
            longitude: place.longitude,
            start: start,
            duration: duration,
          );
      if (!mounted) return;
      final peak = Heat.peakBetween(points, Duration.zero, duration);
      setState(() {
        _forecast = points;
        _forecastStart = start;
        _forecastDuration = typed;
        _weatherLat = WeatherClient.roundCoordinate(place.latitude);
        _weatherLon = WeatherClient.roundCoordinate(place.longitude);
        _heatFailed = peak == null;
        _heatNote = peak == null
            ? l10n.planHeatFailed
            : l10n.planHeatLoaded(peak.round().toString());
      });
      // Changed while it loaded: it is already for another ride.
      _checkForecast();
    } on WeatherException {
      if (mounted) {
        setState(() {
          _dropForecast();
          _heatFailed = true;
          _heatNote = l10n.planHeatFailed;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _dropForecast() {
    _forecast = const [];
    _forecastStart = null;
    _forecastDuration = null;
    _weatherLat = null;
    _weatherLon = null;
  }

  /// Whether the forecast still belongs to the ride as it now stands: the
  /// same start, and the same length.
  bool get _forecastFits =>
      _forecastStart == _startTime && _forecastDuration == _duration;

  /// Called whenever the start or the length may have changed. A forecast
  /// fetched for another start or length is dropped, and the rider is told
  /// to check again: read against the new start, a cool morning forecast
  /// would hide a hot midday ride.
  void _checkForecast() {
    if (_forecastStart == null || _forecastFits) return;
    final l10n = L10n.of(context);
    setState(() {
      _dropForecast();
      _heatFailed = true;
      _heatNote = l10n.planHeatStale;
    });
  }

  void _seeBrief(List<FoodRow> foods) {
    final minutes = _duration.inMinutes;
    final durationOk =
        minutes >= Limits.durationMinMin && minutes <= Limits.durationMinMax;
    setState(() => _durationBad = !durationOk);
    if (!_form.currentState!.validate() || !durationOk) return;

    // The start moves to tomorrow on its own once today's time has gone
    // by, so check again here: the rider sees why, and can fetch again or
    // carry on without it.
    if (_forecastStart != null && !_forecastFits) {
      _checkForecast();
      return;
    }

    final l10n = L10n.of(context);
    final manualHeat = Fmt.parse(_heatManual.text);
    final name = cleanText(_name.text, max: Limits.planNameMax);
    final draft = PlanDraft(
      id: _planId,
      name: name.isEmpty ? l10n.planNameDefault : name,
      distanceKm: Fmt.parse(_distance.text)!,
      climbM: int.parse(_climb.text),
      duration: _duration,
      startTime: _startTime,
      intensity: _intensity,
      bottles: _bottles.round(),
      bottleMl: int.parse(_bottleMl.text),
      packed: [
        for (final food in foods)
          if ((_packed[food.id] ?? 0) > 0) PackedItem(food, _packed[food.id]!),
      ],
      // What the rider typed wins over the forecast: they may be standing
      // in it.
      heat: manualHeat != null
          ? [HeatPoint(Duration.zero, manualHeat)]
          : _forecast,
      route: _route,
      weatherLat: manualHeat != null ? null : _weatherLat,
      weatherLon: manualHeat != null ? null : _weatherLon,
    );
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => BriefScreen(draft: draft)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final fuel = FuelColors.of(context);
    final tagalog = Localizations.localeOf(context).languageCode == 'tl';
    final foods = ref.watch(foodsProvider).value ?? const <FoodRow>[];

    if (!_loaded) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.planTitle)),
        body: const Loading(),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.planTitle)),
      body: Form(
        key: _form,
        child: PageBody(
          bottom: FilledButton(
            onPressed: _busy ? null : () => _seeBrief(foods),
            child: Text(l10n.planSeeBrief),
          ),
          children: [
            TextFormField(
              controller: _name,
              maxLength: Limits.planNameMax,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (text) => hasRefusedCharacters(text ?? '')
                  ? l10n.fieldNoAngleBrackets
                  : null,
              decoration: InputDecoration(
                labelText: l10n.planName,
                hintText: l10n.planNameDefault,
                counterText: '',
              ),
            ),
            SectionCard(
              title: l10n.planRoute,
              icon: Icons.route,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: NumberField(
                        controller: _distance,
                        label: l10n.planDistance,
                        min: 1,
                        max: Limits.planDistanceKmMax,
                        decimal: true,
                        decimals: Limits.distanceDecimals,
                      ),
                    ),
                    const SizedBox(width: Gap.s),
                    Expanded(
                      child: NumberField(
                        controller: _climb,
                        label: l10n.planClimb,
                        min: 0,
                        max: Limits.climbMMax,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Gap.s),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _importGpx,
                  icon: const Icon(Icons.upload_file),
                  label: Text(l10n.planImportGpx),
                ),
                const SizedBox(height: Gap.s),
                if (_routeNote != null)
                  Notice(
                    _routeNote!,
                    tone: _routeFailed ? Tone.warn : Tone.good,
                  )
                else
                  Text(l10n.planGpxPrivacy, style: theme.textTheme.bodySmall),
              ],
            ),
            SectionCard(
              title: l10n.planDuration,
              icon: Icons.timer_outlined,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: NumberField(
                        controller: _hours,
                        label: l10n.planHours,
                        min: 0,
                        max: 12,
                        onChanged: (_) {
                          setState(() => _durationBad = false);
                          _checkForecast();
                        },
                      ),
                    ),
                    const SizedBox(width: Gap.s),
                    Expanded(
                      child: NumberField(
                        controller: _minutes,
                        label: l10n.planMinutes,
                        min: 0,
                        max: 59,
                        onChanged: (_) {
                          setState(() => _durationBad = false);
                          _checkForecast();
                        },
                      ),
                    ),
                  ],
                ),
                if (_durationBad)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.s),
                    child: Text(
                      l10n.planDurationError,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                const SizedBox(height: Gap.s),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule),
                  title: Text(l10n.planStart),
                  trailing: Text(
                    _start.format(context),
                    style: theme.textTheme.titleMedium,
                  ),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _start,
                    );
                    if (picked == null || !mounted) return;
                    setState(() => _start = picked);
                    _checkForecast();
                  },
                ),
                const SizedBox(height: Gap.s),
                Text(l10n.planIntensity, style: theme.textTheme.titleSmall),
                const SizedBox(height: Gap.s),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<Intensity>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: Intensity.easy,
                        label: Text(l10n.intensityEasy),
                      ),
                      ButtonSegment(
                        value: Intensity.moderate,
                        label: Text(l10n.intensityModerate),
                      ),
                      ButtonSegment(
                        value: Intensity.hard,
                        label: Text(l10n.intensityHard),
                      ),
                    ],
                    selected: {_intensity},
                    onSelectionChanged: (choice) =>
                        setState(() => _intensity = choice.first),
                  ),
                ),
              ],
            ),
            SectionCard(
              title: l10n.planHeat,
              icon: Icons.thermostat,
              accent: fuel.heat,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : _fetchForecast,
                  icon: const Icon(Icons.cloud_outlined),
                  label: Text(l10n.planHeatFetch),
                ),
                const SizedBox(height: Gap.s),
                // Always beside the button: a tap may show the location
                // prompt, and this is what explains it, whatever note the
                // last tap left.
                Text(l10n.planHeatPrivacy, style: theme.textTheme.bodySmall),
                if (_heatNote != null) ...[
                  const SizedBox(height: Gap.s),
                  Notice(_heatNote!, tone: _heatFailed ? Tone.warn : Tone.good),
                ],
                const SizedBox(height: Gap.m),
                NumberField(
                  controller: _heatManual,
                  label: l10n.planHeatManual,
                  min: Limits.heatIndexMin,
                  max: Limits.heatIndexMax,
                  decimal: true,
                  decimals: Limits.heatDecimals,
                  optional: true,
                  textInputAction: TextInputAction.done,
                ),
              ],
            ),
            SectionCard(
              title: l10n.planBottles,
              icon: Icons.water_drop_outlined,
              accent: fuel.drink,
              children: [
                Row(
                  children: [
                    CountStepper(
                      label: l10n.planBottles,
                      value: _bottles,
                      max: Limits.bottlesMax.toDouble(),
                      onChanged: (v) => setState(() => _bottles = v),
                    ),
                    const SizedBox(width: Gap.m),
                    Expanded(
                      child: NumberField(
                        controller: _bottleMl,
                        label: l10n.planBottleSize,
                        min: Limits.bottleMlMin,
                        max: Limits.bottleMlMax,
                        textInputAction: TextInputAction.done,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                leading: Icon(Icons.lunch_dining_outlined, color: fuel.eat),
                title: Text(l10n.planPack),
                subtitle: Text(l10n.planPackHint),
                initiallyExpanded: _packed.values.any((q) => q > 0),
                shape: const Border(),
                childrenPadding: const EdgeInsets.fromLTRB(
                  Gap.m,
                  0,
                  Gap.m,
                  Gap.m,
                ),
                children: [
                  for (final food in foods)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tagalog
                                      ? food.nameTl ?? food.name
                                      : food.name,
                                  style: theme.textTheme.bodyLarge,
                                ),
                                Text(
                                  l10n.baonCarbsLine(
                                    Fmt.number(food.carbsG),
                                    tagalog
                                        ? food.portionLabelTl ??
                                              food.portionLabel
                                        : food.portionLabel,
                                  ),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          CountStepper(
                            label: food.name,
                            value: _packed[food.id] ?? 0,
                            max: Limits.packedQuantityMax,
                            onChanged: (v) =>
                                setState(() => _packed[food.id] = v),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
