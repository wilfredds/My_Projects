import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/baon/baon_screen.dart';
import '../features/home/home_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/review/history_screen.dart';
import '../features/settings/settings_screen.dart';
import '../l10n/app_localizations.dart';
import '../ui/widgets.dart';
import 'auto_sync.dart';
import 'device.dart';
import 'providers.dart';
import 'theme.dart';

class FuelCueApp extends ConsumerWidget {
  const FuelCueApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Backs up on start, on sign-in and on coming back to the app.
    ref.watch(autoSyncProvider);
    return MaterialApp(
      onGenerateTitle: (context) => L10n.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: FuelTheme.light(),
      darkTheme: FuelTheme.dark(),
      locale: ref.watch(localeProvider),
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: const [
        L10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: const RootGate(),
    );
  }
}

/// Decides what a rider sees when the app opens: onboarding the first time,
/// the consent step again when its text has changed since the rider agreed,
/// the home tabs after that.
class RootGate extends ConsumerWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    if (profile.isLoading && !profile.hasValue) {
      return const Scaffold(body: Loading());
    }
    final row = profile.value;
    if (row == null) return const OnboardingScreen();
    // Agreed to an older text: show the consent step again. Never in the
    // middle of a ride, which is left to finish first.
    final riding = ref.watch(rideSessionProvider) != null;
    if ((row.consentVersion ?? 0) < consentVersion && !riding) {
      return const OnboardingScreen(renewing: true);
    }
    return const HomeShell();
  }
}

/// The five places in the app, on a bottom bar a thumb can reach.
///
/// While a ride is running, Back here sends the app to the background, as
/// Home does, instead of closing it: on Android 15 and older, closing it is
/// what Back at the first screen does, and that used to end the coaching
/// without a word. Back on the ride screen comes here and the ride carries
/// on.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(rideSessionProvider);
    final riding = session != null && !session.isClosed;
    return PopScope<Object?>(
      canPop: !riding,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(moveToBackgroundProvider)();
      },
      child: _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(onOpenProfile: () => setState(() => _index = 3)),
          const BaonScreen(),
          const HistoryScreen(),
          const ProfileScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l10n.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.lunch_dining_outlined),
            selectedIcon: const Icon(Icons.lunch_dining),
            label: l10n.navBaon,
          ),
          NavigationDestination(
            icon: const Icon(Icons.directions_bike_outlined),
            selectedIcon: const Icon(Icons.directions_bike),
            label: l10n.navRides,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: l10n.navProfile,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }
}
