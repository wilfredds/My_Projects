import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/gpx_parser.dart';
import '../ride/platform_io.dart';

/// The few things the screens ask of the phone itself. Each is a function
/// behind a provider, so a widget test can stand in for the phone.

typedef Place = ({double latitude, double longitude});

/// Roughly where the rider is, for the weather forecast only. Low accuracy
/// on purpose: the forecast is asked for a point rounded to about 11 km.
///
/// Only looks, never prompts: the planner asks first, through
/// `PhoneReadiness` (`askLocationForForecast`), so the answer is
/// remembered as the pre-ride check remembers it.
final placeLookupProvider = Provider<Future<Place?> Function()>(
  (ref) => () async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return (latitude: position.latitude, longitude: position.longitude);
    } on Object {
      return null;
    }
  },
);

/// Lets the rider choose a GPX file and reads it. Returns null when they
/// cancel. Throws [GpxException] when the file cannot be read.
final gpxPickerProvider = Provider<Future<GpxRoute?> Function()>(
  (ref) => () async {
    final List<PlatformFile> picked;
    try {
      // Android has no file type for ".gpx", so any file may be chosen and
      // the parser decides whether it is one.
      picked = await FilePicker.pickFiles();
    } on Object {
      throw GpxException('The file could not be opened.');
    }
    final path = picked.isEmpty ? null : picked.first.path;
    if (path == null) return null;
    return readPickedGpx(path, await getTemporaryDirectory());
  },
);

/// The file name of the data export, in the app's cache.
const exportFileName = 'fuelcue-export.json';

/// Where share_plus keeps its own copy of a shared file, under the app's
/// cache (Share.kt, `shareCacheFolder`), for the receiving app to read
/// through its FileProvider. The plugin empties it only when the next share
/// starts.
const shareCopiesFolder = 'share_plus';

/// Where file_picker copies a picked document, under the app's cache
/// (PickerPaths.kt, `uniqueCachedFile`: `file_picker/<random>/<name>`). The
/// plugin never empties it by itself.
const pickedCopiesFolder = 'file_picker';

/// How long a shared export is left for the receiving app to read before
/// its copy is deleted. The share sheet returns as soon as the rider picks
/// an app, which may still be reading the file.
const exportCopyLifetime = Duration(minutes: 5);

/// Reads the GPX file at [path], as the picker handed it over, and parses
/// it off the UI thread. Whatever happens, the picker's copy is deleted
/// afterwards: it holds every point of the route, the rider's front door
/// included, unencrypted. A file outside [cache]'s picker folder is the
/// rider's own and is never touched.
Future<GpxRoute> readPickedGpx(String path, Directory cache) async {
  final file = File(path);
  try {
    if (await file.length() > gpxMaxInputLength) {
      throw GpxException('This GPX file is too large to import.');
    }
    final String text;
    try {
      text = await file.readAsString();
    } on Object {
      throw GpxException('The file could not be read.');
    }
    // Parsing a long ride takes a few hundred milliseconds: off the UI
    // thread, so the screen does not freeze.
    return await Isolate.run(() => parseGpx(text));
  } on FileSystemException {
    throw GpxException('The file could not be read.');
  } finally {
    await _deletePickedCopy(file, cache);
  }
}

Future<void> _deletePickedCopy(File file, Directory cache) async {
  // Compared as real paths. On Android the cache the app is given,
  // Context.getCacheDir(), is /data/user/0/<app>/cache, and /data/user/0 is
  // a symlink to /data/data; the picker hands back the canonical path
  // (PickerPaths.kt builds it with canonicalFile). As plain strings the two
  // never match. The folder is resolved, not the file, so a link the picker
  // left is removed without following it to whatever it points at.
  final rawRoot = p.normalize(p.join(cache.absolute.path, pickedCopiesFolder));
  final rawFolder = p.normalize(p.dirname(file.absolute.path));
  final pairs = [
    (await _realPath(rawRoot), await _realPath(rawFolder)),
    (rawRoot, rawFolder),
  ];
  for (final (root, folder) in pairs) {
    try {
      if (p.isWithin(root, folder)) {
        // The whole folder the picker made for this file.
        final made = p.split(p.relative(folder, from: root)).first;
        await Directory(p.join(root, made)).delete(recursive: true);
        return;
      }
      if (p.equals(root, folder)) {
        // A file sitting directly in the picker's folder.
        await File(p.join(folder, p.basename(file.path))).delete();
        return;
      }
    } on FileSystemException {
      // Already gone, or the cache is not ours to change: nothing to keep.
      return;
    }
  }
}

/// [path] with every symlink resolved, or [path] itself when it cannot be
/// resolved (it does not exist).
Future<String> _realPath(String path) async {
  try {
    return p.normalize(await Directory(path).resolveSymbolicLinks());
  } on FileSystemException {
    return path;
  }
}

/// Deletes every copy of the data export in [cache]: the app's own and
/// share_plus's.
Future<void> clearExportCopies(Directory cache) async {
  for (final entity in <FileSystemEntity>[
    File(p.join(cache.path, exportFileName)),
    Directory(p.join(cache.path, shareCopiesFolder)),
  ]) {
    try {
      await entity.delete(recursive: true);
    } on FileSystemException {
      // Not there.
    }
  }
}

/// Deletes every unencrypted copy of the rider's data that the app or its
/// plugins left in [cache]: the export (the app's and share_plus's copies)
/// and every GPX file the picker copied. Run at start, and by "Delete
/// everything".
Future<void> clearCachedCopies(Directory cache) async {
  await clearExportCopies(cache);
  try {
    await Directory(p.join(cache.path, pickedCopiesFolder))
        .delete(recursive: true);
  } on FileSystemException {
    // Not there.
  }
}

/// [clearCachedCopies] for the phone's own cache. Never throws: a copy that
/// cannot be found cannot be deleted, and nothing else depends on it.
Future<void> clearPhoneCachedCopies() async {
  try {
    await clearCachedCopies(await getTemporaryDirectory());
  } on Object {
    // No cache directory on this platform.
  }
}

/// Deletes the unencrypted copies of the rider's data in the app's cache.
/// "Delete everything" calls it after the wipe.
final cachedCopiesCleanerProvider = Provider<Future<void> Function()>(
  (ref) => clearPhoneCachedCopies,
);

/// Counts exports, so a late clean-up never deletes a newer export that a
/// receiving app may still be reading.
int _exports = 0;

/// Hands the rider their data as a file through the system share sheet.
final exportShareProvider =
    Provider<Future<void> Function(Map<String, Object?> data)>(
      (ref) => (data) async {
        final export = ++_exports;
        final dir = await getTemporaryDirectory();
        final file = File(p.join(dir.path, exportFileName));
        await file.writeAsString(
          const JsonEncoder.withIndent('  ').convert(data),
          flush: true,
        );
        try {
          await SharePlus.instance.share(
            ShareParams(
              files: [XFile(file.path, mimeType: 'application/json')],
              subject: 'FuelCue export',
            ),
          );
        } finally {
          // The copy in the cache is unencrypted. It must not outlive the
          // share sheet.
          if (await file.exists()) await file.delete();
          // Nor may share_plus's copy, once the receiving app has had time
          // to read it. Whatever this misses (the app closed first) goes at
          // the next start, and with "Delete everything".
          Timer(exportCopyLifetime, () async {
            if (export != _exports) return;
            try {
              await clearExportCopies(dir);
            } on Object {
              // Gone already.
            }
          });
        }
      },
    );

/// Keeps the screen awake, or lets it sleep again.
final keepAwakeProvider = Provider<Future<void> Function(bool on)>(
  (ref) => (on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } on Object {
      // No such control on this device: the ride still works.
    }
  },
);

/// Sends the app to the background, as Home does, without closing it.
/// Returns false when the phone could not.
final moveToBackgroundProvider = Provider<Future<bool> Function()>(
  (ref) => AppHost.moveTaskToBack,
);
