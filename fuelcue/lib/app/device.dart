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
final placeLookupProvider = Provider<Future<Place?> Function()>(
  (ref) => () async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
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
    final file = File(path);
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
    return Isolate.run(() => parseGpx(text));
  },
);

/// Hands the rider their data as a file through the system share sheet.
final exportShareProvider =
    Provider<Future<void> Function(Map<String, Object?> data)>(
      (ref) => (data) async {
        final dir = await getTemporaryDirectory();
        final file = File(p.join(dir.path, 'fuelcue-export.json'));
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
