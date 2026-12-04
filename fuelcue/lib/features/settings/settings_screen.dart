import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuel_engine/fuel_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/db/database.dart';
import '../../data/repository.dart';
import '../../data/sync/account.dart';
import '../../data/sync/remote_store.dart';
import '../../data/sync/sync_service.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/widgets.dart';

/// How cues reach the rider, what happens to their data, and the account.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider).value;
    final settings = ref.watch(settingsProvider).value ?? const {};
    final repo = ref.read(repositoryProvider);
    final language = Localizations.localeOf(context).languageCode;

    bool on(String key) => settings[key] != 'off';
    Future<void> set(String key, bool value) =>
        repo.setSetting(key, value ? 'on' : 'off');

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: PageBody(
        children: [
          SectionCard(
            title: l10n.languageLabel,
            icon: Icons.translate,
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: 'en',
                      label: Text(l10n.languageEnglish),
                    ),
                    ButtonSegment(
                      value: 'tl',
                      label: Text(l10n.languageTagalog),
                    ),
                  ],
                  selected: {language == 'tl' ? 'tl' : 'en'},
                  onSelectionChanged: (choice) => repo.updateProfile(
                    ProfilesCompanion(language: Value(choice.first)),
                  ),
                ),
              ),
            ],
          ),
          SectionCard(
            title: l10n.settingsCues,
            icon: Icons.notifications_active_outlined,
            children: [
              Text(l10n.settingsConfirm, style: theme.textTheme.titleSmall),
              RadioGroup<String>(
                groupValue:
                    profile?.cueConfirmation ?? CueConfirmation.assumeDone.wire,
                onChanged: (v) {
                  if (v != null) {
                    repo.updateProfile(
                      ProfilesCompanion(cueConfirmation: Value(v)),
                    );
                  }
                },
                child: Column(
                  children: [
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: CueConfirmation.assumeDone.wire,
                      title: Text(l10n.settingsConfirmAssume),
                    ),
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: CueConfirmation.tapRequired.wire,
                      title: Text(l10n.settingsConfirmTap),
                    ),
                  ],
                ),
              ),
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: on(Repository.settingVoice),
                onChanged: (v) => set(Repository.settingVoice, v),
                title: Text(l10n.settingsVoice),
                secondary: const Icon(Icons.record_voice_over_outlined),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: on(Repository.settingVibration),
                onChanged: (v) => set(Repository.settingVibration, v),
                title: Text(l10n.settingsVibration),
                secondary: const Icon(Icons.vibration),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                // Off until the rider turns it on (see the setting's note).
                value: settings[Repository.settingKeepScreenOn] == 'on',
                onChanged: (v) => set(Repository.settingKeepScreenOn, v),
                title: Text(l10n.settingsKeepScreenOn),
                subtitle: Text(l10n.settingsKeepScreenOnNote),
                secondary: const Icon(Icons.light_mode_outlined),
              ),
              const _BatteryTile(),
            ],
          ),
          const _AccountCard(),
          SectionCard(
            title: l10n.settingsPrivacy,
            icon: Icons.lock_outline,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: profile?.routeBackup ?? false,
                onChanged: (v) => repo.updateProfile(
                  ProfilesCompanion(routeBackup: Value(v)),
                ),
                title: Text(l10n.settingsRouteBackup),
                subtitle: Text(l10n.settingsRouteBackupNote),
              ),
              const SizedBox(height: Gap.s),
              OutlinedButton.icon(
                onPressed: () async {
                  final share = ref.read(exportShareProvider);
                  await share(await repo.exportAll());
                },
                icon: const Icon(Icons.download_outlined),
                label: Text(l10n.settingsExport),
              ),
              const SizedBox(height: Gap.s),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                  side: BorderSide(color: theme.colorScheme.error, width: 1.5),
                ),
                onPressed: () => _confirmDelete(context, ref),
                icon: const Icon(Icons.delete_forever_outlined),
                label: Text(l10n.settingsDelete),
              ),
            ],
          ),
          SectionCard(
            title: l10n.settingsAbout,
            icon: Icons.info_outline,
            children: [
              Text(l10n.disclaimerBody),
              const SizedBox(height: Gap.s),
              Text(l10n.settingsSources, style: theme.textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }

  /// [BLUEPRINT] "Offer 'export my data' and 'delete my data' from day one."
  ///
  /// The server copy goes first. If that fails nothing is removed, so the
  /// rider is never left believing their account is gone when it is not.
  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final l10n = L10n.of(context);
    final rideOpen = await rideInProgress(ref);
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.settingsDeleteTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.settingsDeleteBody),
            if (rideOpen) ...[
              const SizedBox(height: Gap.m),
              const RideEndsWarning(),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.settingsDeleteConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final account = ref.read(accountProvider);
    // A sync still running (the review's, or an automatic one) is stopped
    // first, so nothing it pulls can be written back after the wipe.
    await stopSync(ref);
    if (account != null && account.email != null) {
      void failed() {
        ref.invalidate(syncServiceProvider);
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.settingsDeleteFailed)),
        );
      }

      try {
        await account.remote.deleteAccount();
      } on RemoteStoreException catch (error) {
        // P0002, "no account was deleted": it is already gone. That is what
        // a retry sees when the answer to an earlier, successful delete was
        // lost on the way back, so carry on and finish the job on the phone.
        if (error.code != 'P0002') {
          failed();
          return;
        }
      } on Object {
        failed();
        return;
      }
      try {
        await account.signOut();
      } on Object {
        // The account no longer exists; a failed sign-out changes nothing.
      }
    }
    await removePhoneData(ref);
    messenger.showSnackBar(SnackBar(content: Text(l10n.settingsDeleted)));
    // With the profile gone, the app returns to onboarding by itself.
  }
}

/// Stops the running sync, if any, for good (a new one is made when
/// needed). A sync waiting on a slow network is not waited for long: once
/// stopped it cannot write to the phone any more anyway.
Future<void> stopSync(WidgetRef ref) =>
    _stopSync(ref.read(syncServiceProvider));

Future<void> _stopSync(SyncService? sync) async {
  if (sync == null) return;
  await sync.close().timeout(const Duration(seconds: 10), onTimeout: () {});
}

/// Removes the rider's data from this phone: ends the ride this run is
/// driving, wipes the database (the built-in foods stay) and deletes the
/// unencrypted copies left in the app's cache (an export, imported GPX
/// files). Stops the sync first.
///
/// A ride in progress is ended for good, through the controller's queue,
/// and thrown away, which also takes its cue and stop card down, stops the
/// voice and the vibration, the GPS and the ride's service. `detach()` is
/// for the app going away with the ride kept, and leaves the cue up.
///
/// Works on the app's [ProviderContainer], not on [ref]'s widget: ending
/// the ride, and then the wipe, can take the calling widget off the screen
/// (the profile goes, so the app goes back to onboarding).
Future<void> removePhoneData(WidgetRef ref) async {
  final container = ProviderScope.containerOf(ref.context, listen: false);
  await _stopSync(container.read(syncServiceProvider));
  await container.read(rideSessionProvider.notifier).finish(discard: true);
  container.invalidate(rideSessionProvider);
  await container.read(repositoryProvider).wipe();
  container.invalidate(syncServiceProvider);
  await container.read(cachedCopiesCleanerProvider)();
}

/// Whether a ride is in progress: the one this run is driving, or one an
/// earlier run left open.
Future<bool> rideInProgress(WidgetRef ref) async {
  final session = ref.read(rideSessionProvider);
  if (session != null && !session.isClosed) return true;
  return await ref.read(repositoryProvider).activeRide() != null;
}

/// Said in every dialog that removes this phone's data while a ride is in
/// progress: the ride is ended and deleted, and no backup holds it (a ride
/// is only sent once it has ended).
class RideEndsWarning extends StatelessWidget {
  const RideEndsWarning({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.warning_amber_outlined, color: theme.colorScheme.error),
        const SizedBox(width: Gap.s),
        Expanded(
          child: Text(
            L10n.of(context).settingsRideEnds,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// The kinds of the rows in [refused], in the rider's words, without
/// repeats: "ride, weight".
String refusedItems(L10n l10n, List<RefusedRow> refused) {
  final kinds = <String>{
    for (final row in refused)
      switch (row.table) {
        'profiles' => l10n.syncItemProfile,
        'sweat_tests' => l10n.syncItemSweatTest,
        'foods' => l10n.syncItemFood,
        'ride_plans' => l10n.syncItemPlan,
        'plan_items' => l10n.syncItemPlanItem,
        'rides' => l10n.syncItemRide,
        'cues' => l10n.syncItemCue,
        'intake_logs' => l10n.syncItemIntake,
        'weight_logs' => l10n.syncItemWeight,
        _ => l10n.syncItemRoute,
      },
  };
  return kinds.join(', ');
}

/// What to tell the rider after a sync they asked for.
String syncMessage(L10n l10n, SyncReport? report) {
  if (report == null || !report.ok) return l10n.settingsSyncFailed;
  if (report.refused.isEmpty) return l10n.settingsSyncOk;
  return l10n.settingsSyncRefused(refusedItems(l10n, report.refused));
}

/// The way back to the pre-ride check's battery explanation, which is
/// only shown once: whether Android may stop FuelCue in the background,
/// and a tap to the phone's battery-optimisation list. Looks again when the
/// rider comes back from there.
class _BatteryTile extends ConsumerStatefulWidget {
  const _BatteryTile();

  @override
  ConsumerState<_BatteryTile> createState() => _BatteryTileState();
}

class _BatteryTileState extends ConsumerState<_BatteryTile> {
  late final AppLifecycleListener _lifecycle;
  bool? _unrestricted;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
    _check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final unrestricted = await ref
        .read(phoneReadinessProvider)
        .batteryUnrestricted();
    if (mounted) setState(() => _unrestricted = unrestricted);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final unrestricted = _unrestricted ?? true;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        unrestricted ? Icons.battery_full : Icons.battery_alert_outlined,
      ),
      title: Text(l10n.settingsBattery),
      subtitle: Text(
        unrestricted ? l10n.settingsBatteryOk : l10n.settingsBatteryLimited,
      ),
      trailing: const Icon(Icons.open_in_new),
      onTap: ref.read(phoneReadinessProvider).openBatterySettings,
    );
  }
}

/// Whether [text] is worth sending a code to: something@something.tld, with
/// no spaces. The server makes the real check.
bool looksLikeEmail(String text) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text.trim());

class _AccountCard extends ConsumerStatefulWidget {
  const _AccountCard();

  @override
  ConsumerState<_AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends ConsumerState<_AccountCard> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? failure}) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on Object {
      if (failure != null) {
        messenger.showSnackBar(SnackBar(content: Text(failure)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final account = ref.watch(accountProvider);
    final email = ref.watch(accountEmailProvider).value;

    return SectionCard(
      title: l10n.settingsAccount,
      icon: Icons.cloud_outlined,
      children: [
        if (account == null)
          Text(l10n.settingsAccountOff)
        else if (email == null)
          ..._signIn(l10n, account)
        else
          ..._signedIn(l10n, account, email),
      ],
    );
  }

  List<Widget> _signIn(L10n l10n, Account account) => [
    Text(l10n.settingsSignInIntro),
    const SizedBox(height: Gap.m),
    TextField(
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      enabled: !_codeSent,
      decoration: InputDecoration(labelText: l10n.settingsEmail),
      // The button below is worked out from what is typed here, so every
      // keystroke has to rebuild this card.
      onChanged: (_) => setState(() {}),
    ),
    const SizedBox(height: Gap.s),
    if (!_codeSent)
      FilledButton(
        onPressed: _busy || !looksLikeEmail(_email.text)
            ? null
            : () => _run(() async {
                await account.sendCode(_email.text);
                if (mounted) setState(() => _codeSent = true);
              }, failure: l10n.settingsAuthFailed),
        child: Text(l10n.settingsSendCode),
      )
    else ...[
      TextField(
        controller: _code,
        keyboardType: TextInputType.number,
        autocorrect: false,
        decoration: InputDecoration(labelText: l10n.settingsCode),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: Gap.s),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _codeSent = false;
                      _code.clear();
                    }),
              child: Text(l10n.actionCancel),
            ),
          ),
          const SizedBox(width: Gap.s),
          Expanded(
            child: FilledButton(
              onPressed: _busy || _code.text.trim().length < 6
                  ? null
                  : () => _run(() async {
                      await account.verify(_email.text, _code.text);
                      _code.clear();
                      if (mounted) setState(() => _codeSent = false);
                      // Bring down whatever this account already holds. If
                      // this phone holds another account's data, nothing
                      // moves, and the card asks what to do with it.
                      await ref.read(syncServiceProvider)?.sync();
                    }, failure: l10n.settingsAuthFailed),
              child: Text(l10n.settingsVerify),
            ),
          ),
        ],
      ),
    ],
  ];

  List<Widget> _signedIn(L10n l10n, Account account, String email) {
    final theme = Theme.of(context);
    final otherAccount = ref.watch(otherAccountDataProvider);
    final heldBack = SyncService.refusedIn(
      ref.watch(settingsProvider).value?[SyncService.refusedKey],
    ).length;
    final danger = OutlinedButton.styleFrom(
      foregroundColor: theme.colorScheme.error,
      side: BorderSide(color: theme.colorScheme.error, width: 1.5),
    );
    return [
      Text(l10n.settingsSignedIn(email)),
      const SizedBox(height: Gap.m),
      if (otherAccount) ...[
        Row(
          children: [
            Icon(Icons.warning_amber_outlined, color: theme.colorScheme.error),
            const SizedBox(width: Gap.s),
            Expanded(
              child: Text(
                l10n.settingsOtherAccountTitle,
                style: theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: Gap.s),
        Text(l10n.settingsOtherAccountBody),
        const SizedBox(height: Gap.m),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : () => _keepPhoneData(l10n, email),
            child: Text(l10n.settingsOtherAccountKeep),
          ),
        ),
        const SizedBox(height: Gap.s),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            style: danger,
            onPressed: _busy ? null : () => _removeForThisAccount(l10n),
            child: Text(l10n.settingsOtherAccountRemove),
          ),
        ),
        const SizedBox(height: Gap.s),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _busy ? null : () => _signOut(l10n, account),
            child: Text(l10n.settingsSignOut),
          ),
        ),
      ] else ...[
        if (heldBack > 0) ...[
          Text(
            l10n.settingsSyncHeldBack(heldBack),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: Gap.s),
        ],
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        final messenger = ScaffoldMessenger.of(context);
                        final report = await ref
                            .read(syncServiceProvider)
                            ?.sync();
                        messenger.showSnackBar(
                          SnackBar(content: Text(syncMessage(l10n, report))),
                        );
                      }, failure: l10n.settingsSyncFailed),
                icon: const Icon(Icons.cloud_upload_outlined),
                label: Text(l10n.settingsSyncNow),
              ),
            ),
            const SizedBox(width: Gap.s),
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => _signOut(l10n, account),
                child: Text(l10n.settingsSignOut),
              ),
            ),
          ],
        ),
      ],
    ];
  }

  /// Signing out keeps the phone's data unless the rider also asks for it
  /// to go, which is what to do before handing the phone to someone else.
  Future<void> _signOut(L10n l10n, Account account) async {
    var remove = false;
    final rideOpen = await rideInProgress(ref);
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(l10n.settingsSignOutTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.settingsSignOutBody),
              const SizedBox(height: Gap.s),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: remove,
                onChanged: (v) => setDialogState(() => remove = v ?? false),
                title: Text(l10n.settingsSignOutRemove),
                subtitle: Text(l10n.settingsSignOutRemoveNote),
              ),
              // Signing out alone leaves the ride running; removing the
              // data ends it.
              if (remove && rideOpen) ...[
                const SizedBox(height: Gap.s),
                const RideEndsWarning(),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.settingsSignOut),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await _run(() async {
      await stopSync(ref);
      try {
        await account.signOut();
      } on Object {
        // Supabase drops the session on the phone first and only then tells
        // the server, so offline only that second step fails and the rider
        // is signed out here all the same: carry on, removal included. Still
        // signed in means it really failed; nothing is removed.
        if (account.email != null) {
          ref.invalidate(syncServiceProvider);
          rethrow;
        }
      }
      ref.invalidate(syncServiceProvider);
      if (!remove) return;
      try {
        await removePhoneData(ref);
      } on Object {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.settingsSignOutRemoveFailed)),
        );
      }
    }, failure: l10n.settingsSignOutFailed);
  }

  /// The rider says the other account's data on this phone is theirs too:
  /// it is renamed into this account and backed up there.
  Future<void> _keepPhoneData(L10n l10n, String email) async {
    final messenger = ScaffoldMessenger.of(context);
    void showRideOpen() => messenger.showSnackBar(
      SnackBar(content: Text(l10n.settingsOtherAccountRideOpen)),
    );
    // A ride in progress holds its foods by their ids: renaming them under
    // it would point what it logs next at rows this account does not have.
    final rideOpen = await rideInProgress(ref);
    if (!mounted) return;
    if (rideOpen) {
      showRideOpen();
      return;
    }
    final ok = await _confirm(
      title: l10n.settingsOtherAccountKeepTitle(email),
      body: l10n.settingsOtherAccountKeepBody,
      confirm: l10n.settingsOtherAccountKeepConfirm,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      final service = ref.read(syncServiceProvider);
      if (service == null) return;
      try {
        await service.adoptLocalData();
      } on RideInProgressException {
        showRideOpen();
        return;
      }
      final report = await service.sync();
      messenger.showSnackBar(
        SnackBar(content: Text(syncMessage(l10n, report))),
      );
    }, failure: l10n.settingsSyncFailed);
  }

  /// Clears the other account's data off this phone, then brings this
  /// account's backup down.
  ///
  /// The wipe sends the app back to onboarding, which takes this card off
  /// the screen, so the backup that follows is asked for through the app's
  /// container, not this card's [ref]. Each step reports its own outcome:
  /// a removal that failed is not a backup that failed.
  Future<void> _removeForThisAccount(L10n l10n) async {
    final rideOpen = await rideInProgress(ref);
    if (!mounted) return;
    final ok = await _confirm(
      title: l10n.settingsRemoveTitle,
      body: l10n.settingsRemoveBody,
      confirm: l10n.settingsRemoveConfirm,
      danger: true,
      rideEnds: rideOpen,
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    await _run(() async {
      try {
        await removePhoneData(ref);
      } on Object {
        // The wipe is one transaction, so a failed one leaves this card,
        // and its Remove button, in place: the retry the message names.
        // Never point at "Delete my data" here: signed in, that deletes
        // this account and the backup the rider is bringing down.
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.settingsRemoveFailed)),
        );
        return;
      }
      SyncReport? report;
      try {
        report = await container.read(syncServiceProvider)?.sync();
      } on Object {
        report = null;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(syncMessage(l10n, report))),
      );
    });
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirm,
    bool danger = false,
    bool rideEnds = false,
  }) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(body),
              if (rideEnds) ...[
                const SizedBox(height: Gap.m),
                const RideEndsWarning(),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(L10n.of(context).actionCancel),
            ),
            FilledButton(
              style: danger
                  ? FilledButton.styleFrom(
                      backgroundColor: scheme.error,
                      foregroundColor: scheme.onError,
                    )
                  : null,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirm),
            ),
          ],
        );
      },
    );
    return answer == true;
  }
}
