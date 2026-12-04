import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import 'providers.dart';

/// The clock [AutoSync] spaces its syncs by. Tests move it by hand.
final syncClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Backs up by itself while the rider is signed in: when the app starts,
/// when someone signs in, and each time the app comes back to the
/// foreground. A ride that ended without signal therefore goes up once the
/// phone is back online and FuelCue is opened, not only after the next
/// ride or a tap on "Back up now".
///
/// Kept alive by [FuelCueApp]. Errors are swallowed: an offline phone just
/// tries again next time.
final autoSyncProvider = Provider<AutoSync>((ref) {
  final auto = AutoSync._(ref);
  ref.onDispose(auto._dispose);
  return auto;
});

final class AutoSync {
  AutoSync._(this._ref) {
    _lifecycle = AppLifecycleListener(onResume: run);
    _ref.listen(syncServiceProvider, (previous, next) {
      if (next != null && !identical(previous, next)) run();
    }, fireImmediately: true);
  }

  /// No automatic sync within this long of the last one that finished, by
  /// whatever started it. Coming back to the app every few minutes should
  /// not cost a full sync each time.
  static const minimumGap = Duration(minutes: 10);

  final Ref _ref;
  late final AppLifecycleListener _lifecycle;
  bool _disposed = false;

  /// Starts a sync unless one is not wanted now: signed out, a ride is
  /// open (the phone is busy coaching, and a ride in progress does not sync
  /// anyway), or the last complete sync was less than [minimumGap] ago.
  Future<void> run() async {
    if (_disposed) return;
    final service = _ref.read(syncServiceProvider);
    if (service == null || service.isClosed) return;
    final session = _ref.read(rideSessionProvider);
    if (session != null && !session.isClosed) return;
    try {
      final repo = _ref.read(repositoryProvider);
      if (await repo.activeRide() != null) return;
      final last = DateTime.tryParse(
        await repo.setting(Repository.settingLastSync) ?? '',
      );
      final now = _ref.read(syncClockProvider)();
      if (last != null &&
          now.difference(last) < minimumGap &&
          !now.isBefore(last)) {
        return;
      }
      if (_disposed) return;
      await service.sync();
    } on Object {
      // Best effort. The data is safe on the phone and goes up next time.
    }
  }

  void _dispose() {
    _disposed = true;
    _lifecycle.dispose();
  }
}
