import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_doctor/app/widgets/form_fields.dart';
import 'package:ride_doctor/core/network/json_http.dart';
import 'package:ride_doctor/features/onboarding/data/onboarding_providers.dart';
import 'package:ride_doctor/features/onboarding/domain/consent.dart';
import 'package:ride_doctor/features/weather/data/open_meteo.dart';
import 'package:ride_doctor/features/weather/data/weather_providers.dart';
import 'package:ride_doctor/features/weather/domain/place.dart';
import 'package:ride_doctor/l10n/l10n.dart';

/// Choosing the town the weather is for. Asks for the location consent
/// first, in context, with the full wording of what is sent where (consent
/// version 3). Nothing is searched or stored before it.
class TownScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<TownScreen> createState() => _TownScreenState();
}

class _TownScreenState extends ConsumerState<TownScreen> {
  final _query = TextEditingController();
  List<Place>? _results;
  bool _searching = false;
  bool _failed = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    // The keyboard's search key comes here too, past the disabled button.
    if (_searching) return;
    if (cleanPlaceQuery(_query.text).length < minPlaceQueryLength) return;
    setState(() {
      _searching = true;
      _failed = false;
    });
    try {
      // Through the service, so a search respects the pause after "too
      // many requests" like a forecast does.
      final service = await ref.read(weatherServiceProvider.future);
      final results = await service.searchPlaces(_query.text);
      if (!mounted) return;
      setState(() => _results = results);
    } on FetchFailure {
      if (mounted) setState(() => _failed = true);
    } on FormatException {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _choose(Place place) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final store = await ref.read(weatherStoreProvider.future);
    await store.savePlace(place);
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.townChosen(place.label))),
    );
    if (router.canPop()) router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final allowed = ref.watch(locationAllowedProvider);
    final current = ref.watch(weatherPlaceProvider).value;
    final results = _results;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.townTitle)),
      body: SafeArea(
        child: ScrollingColumn(
          children: [
            if (!allowed) ...[
              Text(
                l10n.consentLocationTitle,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(l10n.consentLocationBody, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  final repository = await ref.read(
                    consentRepositoryProvider.future,
                  );
                  await repository.record(ConsentKind.location, granted: true);
                },
                child: Text(l10n.townAllow),
              ),
            ] else ...[
              if (current != null) ...[
                Text(
                  l10n.townCurrent(current.label),
                  style: theme.textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () async {
                    final store = await ref.read(weatherStoreProvider.future);
                    await store.clearPlace();
                  },
                  child: Text(l10n.townRemove),
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                controller: _query,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                maxLength: 60,
                decoration: InputDecoration(
                  labelText: l10n.townSearch,
                  helperText: l10n.townSearchHelp,
                  helperMaxLines: 3,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _searching ? null : _search,
                child: Text(l10n.townSearchButton),
              ),
              if (_searching)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              InlineError(_failed ? l10n.townSearchFailed : null),
              if (results != null && results.isEmpty && !_failed)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(l10n.townNoResults),
                ),
              for (final place in results ?? const <Place>[])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(place.name),
                  subtitle: Text(place.label),
                  onTap: () => _choose(place),
                ),
              const SizedBox(height: 16),
              // The search's licence asks for this credit.
              Text(geocodingCredit, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
