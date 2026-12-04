import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/repository.dart';
import '../../l10n/app_localizations.dart';
import '../../ride/ride_io.dart';
import '../../ui/widgets.dart';

/// What the phone said when it was last asked.
typedef Readiness = ({
  LocationAccess location,
  bool notifications,
  bool battery,
});

/// Asks the phone, without prompting, how ready it is for a ride.
///
/// Android never says location was refused for good when the app only
/// looks: it says "not asked" either way (geolocator_android's
/// `checkPermissionStatus`). Only the prompt's answer says so
/// ([rememberLocationAnswer]), and that is remembered in
/// [Repository.settingLocationRefused] until location is allowed, so the
/// check offers the phone's Settings instead of a prompt that never shows.
Future<Readiness> readinessOf(PhoneReadiness phone, Repository repo) async {
  return (
    location: await locationOf(phone, repo),
    notifications: await phone.notificationsAllowed(),
    battery: await phone.batteryUnrestricted(),
  );
}

/// Location as [readinessOf] sees it: a look, corrected by what the last
/// prompt answered.
Future<LocationAccess> locationOf(PhoneReadiness phone, Repository repo) async {
  final location = await phone.location();
  final refused = await repo.setting(Repository.settingLocationRefused) == 'on';
  if (refused && location.allowed) {
    await repo.setSetting(Repository.settingLocationRefused, 'off');
  } else if (refused && location == LocationAccess.notAsked) {
    return LocationAccess.blocked;
  }
  return location;
}

/// Whether the planner may look up where the rider is for the forecast.
///
/// The one prompt outside this check: "Check the forecast" is the rider's
/// own request, and the planner says beside it what is sent. It asks the
/// way the check does, only while the phone will still show the prompt,
/// and a refusal for good is remembered ([rememberLocationAnswer]), so the
/// check offers Settings straight away. Approximate location is enough for
/// a forecast.
Future<bool> askLocationForForecast(
  PhoneReadiness phone,
  Repository repo,
) async {
  var location = await locationOf(phone, repo);
  if (location == LocationAccess.notAsked) {
    location = await phone.askLocation();
    await rememberLocationAnswer(repo, location);
  }
  return location.allowed;
}

/// Keeps what the location prompt answered where [readinessOf] will find
/// it: a refusal for good is not visible to a later look.
Future<void> rememberLocationAnswer(
  Repository repo,
  LocationAccess answer,
) async {
  if (answer == LocationAccess.blocked) {
    await repo.setSetting(Repository.settingLocationRefused, 'on');
  }
}

/// Whether anything is worth showing the rider before the ride. A phone
/// that cannot give a location at all has nothing to fix, and the battery
/// explanation is only ever shown once ([batterySeen]).
bool needsCheck(Readiness readiness, {required bool batterySeen}) =>
    (readiness.location != LocationAccess.ready &&
        readiness.location != LocationAccess.unavailable) ||
    !readiness.notifications ||
    (!readiness.battery && !batterySeen);

/// The pre-ride check: location, notifications and, once, battery
/// optimisation, each explained in plain words with a button that fixes
/// it. Opened from the brief's Start only when something is missing.
/// Nothing here is required: the ride starts either way, as a timer when
/// there is no location. Pops true to start the ride.
///
/// Whatever the rider changes in the phone's Settings shows here when they
/// come back to the app.
class RideCheckScreen extends ConsumerStatefulWidget {
  const RideCheckScreen({
    super.key,
    required this.initial,
    required this.showBattery,
  });

  final Readiness initial;

  /// Whether the battery-optimisation explanation is shown.
  final bool showBattery;

  @override
  ConsumerState<RideCheckScreen> createState() => _RideCheckScreenState();
}

class _RideCheckScreenState extends ConsumerState<RideCheckScreen> {
  late Readiness _now = widget.initial;
  late final AppLifecycleListener _lifecycle;
  bool _askedLocation = false;
  bool _askedNotifications = false;

  PhoneReadiness get _phone => ref.read(phoneReadinessProvider);
  Repository get _repo => ref.read(repositoryProvider);

  @override
  void initState() {
    super.initState();
    // Back from the phone's Settings: look again.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    if (widget.showBattery) {
      _repo.setSetting(Repository.settingBatteryPromptSeen, 'on');
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final now = await readinessOf(_phone, _repo);
    if (mounted) setState(() => _now = now);
  }

  Future<void> _askLocation() async {
    _askedLocation = true;
    // On Android only this answer can say "refused for good"; a fresh look
    // would say "not asked" and offer the same dead button again.
    await rememberLocationAnswer(_repo, await _phone.askLocation());
    await _refresh();
  }

  Future<void> _askNotifications() async {
    _askedNotifications = true;
    await _phone.askNotifications();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final ready = _now.location == LocationAccess.ready;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.checkTitle)),
      body: PageBody(
        bottom: FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(true),
          icon: Icon(ready ? Icons.play_arrow : Icons.timer_outlined),
          label: Text(ready ? l10n.checkStart : l10n.checkStartTimer),
        ),
        children: [
          Text(l10n.checkIntro),
          _location(l10n),
          _notifications(l10n),
          if (widget.showBattery) _battery(l10n),
        ],
      ),
    );
  }

  Widget _location(L10n l10n) {
    final access = _now.location;
    final (String text, Widget? action) = switch (access) {
      LocationAccess.ready => (l10n.checkLocationReady, null),
      LocationAccess.notAsked => (
        '${l10n.checkLocationNotAsked} ${l10n.ridePermissionLocation}',
        _button(l10n.checkLocationAllow, _askLocation),
      ),
      LocationAccess.off => (
        '${l10n.checkLocationOff} ${l10n.ridePermissionLocation}',
        _button(l10n.checkLocationTurnOn, _phone.openLocationSettings),
      ),
      LocationAccess.blocked => (
        '${l10n.checkLocationBlocked} ${l10n.ridePermissionLocation}',
        _button(l10n.checkOpenSettings, _phone.openAppSettings),
      ),
      // Android shows its "switch to precise" prompt once; after that only
      // the app's page in Settings can change it.
      LocationAccess.approximate => (
        '${l10n.checkLocationApproximate} ${l10n.ridePermissionLocation}',
        _askedLocation
            ? _button(l10n.checkOpenSettings, _phone.openAppSettings)
            : _button(l10n.checkLocationPrecise, _askLocation),
      ),
      LocationAccess.unavailable => (
        '${l10n.checkLocationUnavailable} ${l10n.ridePermissionLocation}',
        null,
      ),
    };
    return SectionCard(
      title: l10n.checkLocationTitle,
      icon: Icons.location_on_outlined,
      children: [
        Notice(
          text,
          tone: access == LocationAccess.ready ? Tone.good : Tone.warn,
          action: action,
        ),
      ],
    );
  }

  Widget _notifications(L10n l10n) {
    final on = _now.notifications;
    return SectionCard(
      title: l10n.checkNotificationsTitle,
      icon: Icons.notifications_outlined,
      children: [
        Notice(
          on ? l10n.checkNotificationsReady : l10n.checkNotificationsOff,
          tone: on ? Tone.good : Tone.warn,
          action: on
              ? null
              : _askedNotifications
              // Refused, or refused for good: the prompt will not show
              // again, so the way on is the app's notification settings.
              ? _button(l10n.checkOpenSettings, _phone.openNotificationSettings)
              : _button(l10n.checkNotificationsAllow, _askNotifications),
        ),
      ],
    );
  }

  Widget _battery(L10n l10n) {
    final unrestricted = _now.battery;
    return SectionCard(
      title: l10n.checkBatteryTitle,
      icon: Icons.battery_alert_outlined,
      children: [
        if (unrestricted)
          Notice(l10n.checkBatteryReady, tone: Tone.good)
        else ...[
          Text(l10n.checkBatteryBody),
          const SizedBox(height: Gap.s),
          Text(l10n.checkBatterySteps),
          const SizedBox(height: Gap.s),
          OutlinedButton.icon(
            onPressed: _phone.openBatterySettings,
            icon: const Icon(Icons.battery_charging_full),
            label: Text(l10n.checkBatteryOpen),
          ),
          const SizedBox(height: Gap.s),
          Text(
            l10n.checkBatteryOnce,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }

  Widget _button(String label, Future<void> Function() onPressed) =>
      TextButton(onPressed: onPressed, child: Text(label));
}
