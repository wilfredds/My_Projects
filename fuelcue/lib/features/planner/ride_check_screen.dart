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
Future<Readiness> readinessOf(PhoneReadiness phone) async => (
  location: await phone.location(),
  notifications: await phone.notificationsAllowed(),
  battery: await phone.batteryUnrestricted(),
);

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

  @override
  void initState() {
    super.initState();
    // Back from the phone's Settings: look again.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    if (widget.showBattery) {
      ref
          .read(repositoryProvider)
          .setSetting(Repository.settingBatteryPromptSeen, 'on');
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final now = await readinessOf(_phone);
    if (mounted) setState(() => _now = now);
  }

  Future<void> _askLocation() async {
    _askedLocation = true;
    await _phone.askLocation();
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
