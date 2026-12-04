import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/db/database.dart';
import '../../data/repository.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

/// The version of the disclaimer and privacy notice the rider agrees to.
/// Raise it when the wording changes in a way they should see again: a
/// rider who agreed to an older version is shown the consent step again
/// ([RootGate]).
///
/// 2: the list names the birth year (and why) and the maximum heart rate.
const consentVersion = 2;

/// First run: what the app is, what it keeps, and the two numbers it needs.
///
/// [BLUEPRINT] "Show the disclaimer at onboarding" and "Consent screen at
/// onboarding that says plainly what is collected and why."
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.renewing = false});

  /// For a rider who agreed to an older [consentVersion]: only the consent
  /// step, and agreeing records the new version.
  final bool renewing;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _weight = TextEditingController();
  final _birthYear = TextEditingController();
  bool _adult = false;
  bool _agree = false;
  bool _consented = false;
  bool _saving = false;
  String _experience = 'beginner';

  @override
  void dispose() {
    _weight.dispose();
    _birthYear.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (!_form.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    final language = Localizations.localeOf(context).languageCode;
    await ref
        .read(repositoryProvider)
        .createProfile(
          weightKg: Fmt.parse(_weight.text)!,
          birthYear: int.parse(_birthYear.text),
          experienceLevel: _experience,
          language: supportedLanguages.contains(language) ? language : 'en',
          consentVersion: consentVersion,
        );
    // The profile stream now has a row, and the app moves on by itself.
  }

  Future<void> _renew() async {
    if (_saving) return;
    setState(() => _saving = true);
    await ref.read(repositoryProvider).renewConsent(consentVersion);
    // The profile stream now has the new version, and the app moves on.
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    // The two steps are one screen, so the phone's Back on the second step
    // goes back a step instead of leaving the app.
    return PopScope<Object?>(
      canPop: !_consented,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _consented = false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_consented ? l10n.setupTitle : l10n.consentTitle),
          leading: _consented
              ? BackButton(onPressed: () => setState(() => _consented = false))
              : null,
        ),
        body: _consented ? _setup(context, l10n) : _consent(context, l10n),
      ),
    );
  }

  Widget _consent(BuildContext context, L10n l10n) {
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;
    return PageBody(
      bottom: FilledButton(
        onPressed: !_adult || !_agree || _saving
            ? null
            : widget.renewing
            ? _renew
            : () => setState(() => _consented = true),
        child: Text(l10n.actionContinue),
      ),
      children: [
        if (widget.renewing) Notice(l10n.consentRenewIntro),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.appName, style: theme.textTheme.headlineMedium),
            const SizedBox(height: Gap.xs),
            Text(l10n.tagline, style: theme.textTheme.bodyLarge),
          ],
        ),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
            ButtonSegment(value: 'tl', label: Text(l10n.languageTagalog)),
          ],
          selected: {language == 'tl' ? 'tl' : 'en'},
          // A renewing rider has a profile, and its language wins over the
          // first-run choice ([localeProvider]), so store it there, as
          // Settings does.
          onSelectionChanged: (choice) => widget.renewing
              ? ref
                    .read(repositoryProvider)
                    .updateProfile(
                      ProfilesCompanion(language: Value(choice.first)),
                    )
              : ref
                    .read(languageOverrideProvider.notifier)
                    .choose(choice.first),
        ),
        SectionCard(
          title: l10n.disclaimerTitle,
          icon: Icons.medical_information_outlined,
          children: [Text(l10n.disclaimerBody)],
        ),
        SectionCard(
          title: l10n.privacyTitle,
          icon: Icons.lock_outline,
          children: [
            for (final point in [
              l10n.privacyPoint1,
              l10n.privacyBirthYear,
              l10n.privacyPoint2,
              l10n.privacyPoint3,
              l10n.privacyPoint4,
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.s),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2, right: 8),
                      child: Icon(Icons.check, size: 18),
                    ),
                    Expanded(child: Text(point)),
                  ],
                ),
              ),
          ],
        ),
        Card(
          child: Column(
            children: [
              CheckboxListTile(
                value: _adult,
                onChanged: (v) => setState(() => _adult = v ?? false),
                title: Text(l10n.consentAdult),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              const Divider(),
              CheckboxListTile(
                value: _agree,
                onChanged: (v) => setState(() => _agree = v ?? false),
                title: Text(l10n.consentAgree),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _setup(BuildContext context, L10n l10n) {
    final thisYear = DateTime.now().year;
    return Form(
      key: _form,
      child: PageBody(
        bottom: FilledButton(
          onPressed: _saving ? null : _finish,
          child: Text(l10n.setupFinish),
        ),
        children: [
          Text(l10n.setupIntro, style: Theme.of(context).textTheme.bodyLarge),
          NumberField(
            controller: _weight,
            label: l10n.weightLabel,
            helper: l10n.weightHelp,
            min: Limits.weightKgMin,
            max: Limits.weightKgMax,
            decimal: true,
            decimals: Limits.weightDecimals,
          ),
          NumberField(
            controller: _birthYear,
            label: l10n.birthYearLabel,
            helper: l10n.birthYearHelp,
            min: Limits.birthYearMin,
            // The consent screen asked; this keeps the answer honest.
            max: thisYear - Limits.minimumAge,
            textInputAction: TextInputAction.done,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.experienceLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: Gap.s),
              RadioGroup<String>(
                groupValue: _experience,
                onChanged: (v) =>
                    setState(() => _experience = v ?? _experience),
                child: Column(
                  children: [
                    RadioListTile(
                      value: 'beginner',
                      title: Text(l10n.experienceBeginner),
                    ),
                    RadioListTile(
                      value: 'intermediate',
                      title: Text(l10n.experienceIntermediate),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Changes to the profile that screens make in passing.
extension ProfileEdits on Repository {
  Future<void> setLanguage(String code) =>
      updateProfile(ProfilesCompanion(language: Value(code)));
}
