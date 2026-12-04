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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settingsDeleteTitle),
        content: Text(l10n.settingsDeleteBody),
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
    if (account != null && account.email != null) {
      try {
        await account.remote.deleteAccount();
      } on Object {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.settingsDeleteFailed)),
        );
        return;
      }
      try {
        await account.signOut();
      } on Object {
        // The account no longer exists; a failed sign-out changes nothing.
      }
    }
    await ref.read(rideSessionProvider)?.detach();
    ref.invalidate(rideSessionProvider);
    await ref.read(repositoryProvider).wipe();
    messenger.showSnackBar(SnackBar(content: Text(l10n.settingsDeleted)));
    // With the profile gone, the app returns to onboarding by itself.
  }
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
                      // Bring down whatever this account already holds.
                      await ref.read(syncServiceProvider)?.sync();
                    }, failure: l10n.settingsAuthFailed),
              child: Text(l10n.settingsVerify),
            ),
          ),
        ],
      ),
    ],
  ];

  List<Widget> _signedIn(L10n l10n, Account account, String email) => [
    Text(l10n.settingsSignedIn(email)),
    const SizedBox(height: Gap.m),
    Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    final messenger = ScaffoldMessenger.of(context);
                    final report = await ref.read(syncServiceProvider)?.sync();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          report != null && report.ok
                              ? l10n.settingsSyncOk
                              : l10n.settingsSyncFailed,
                        ),
                      ),
                    );
                  }, failure: l10n.settingsSyncFailed),
            icon: const Icon(Icons.cloud_upload_outlined),
            label: Text(l10n.settingsSyncNow),
          ),
        ),
        const SizedBox(width: Gap.s),
        Expanded(
          child: OutlinedButton(
            onPressed: _busy ? null : () => _run(account.signOut),
            child: Text(l10n.settingsSignOut),
          ),
        ),
      ],
    ),
  ];
}
