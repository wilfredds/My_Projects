import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/app/device.dart';
import 'package:fuelcue/data/gpx_parser.dart';
import 'package:path/path.dart' as p;

const _gpx = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="test" xmlns="http://www.topografix.com/GPX/1/1">
<trk><name>Home loop</name><trkseg>
  <trkpt lat="14.5547" lon="121.0244"><ele>10</ele></trkpt>
  <trkpt lat="14.5647" lon="121.0244"><ele>20</ele></trkpt>
</trkseg></trk>
</gpx>''';

/// A fresh stand-in for the app's cache directory.
Directory _cache() {
  final dir = Directory.systemTemp.createTempSync('fuelcue_cache');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return dir;
}

File _write(Directory dir, String relative, String text) =>
    File(p.join(dir.path, relative))
      ..createSync(recursive: true)
      ..writeAsStringSync(text);

void main() {
  group('the picked GPX copy', () {
    test('is deleted once it has been read', () async {
      final cache = _cache();
      final copy = _write(cache, 'file_picker/3f2a/route.gpx', _gpx);
      final route = await readPickedGpx(copy.path, cache);
      expect(route.name, 'Home loop');
      expect(copy.existsSync(), isFalse);
      expect(
        Directory(p.join(cache.path, 'file_picker', '3f2a')).existsSync(),
        isFalse,
      );
    });

    test('is deleted when it is not a GPX file', () async {
      final cache = _cache();
      final copy = _write(cache, 'file_picker/77b1/notes.txt', 'not a route');
      await expectLater(
        readPickedGpx(copy.path, cache),
        throwsA(isA<GpxException>()),
      );
      expect(copy.existsSync(), isFalse);
    });

    test('is deleted when it is too large to read', () async {
      final cache = _cache();
      final copy = File(p.join(cache.path, 'file_picker', 'a1', 'big.gpx'))
        ..createSync(recursive: true);
      copy.openSync(mode: FileMode.write)
        ..truncateSync(gpxMaxInputLength + 1)
        ..closeSync();
      await expectLater(
        readPickedGpx(copy.path, cache),
        throwsA(isA<GpxException>()),
      );
      expect(copy.existsSync(), isFalse);
    });

    test('is deleted when the cache is reached through a symlink', () async {
      // On Android, Context.getCacheDir() is /data/user/0/<app>/cache, and
      // /data/user/0 is a symlink to /data/data. The picker hands back the
      // canonical path, so the two never match as plain strings.
      final real = _cache();
      final linked = Link(p.join(_cache().path, 'user0'))
        ..createSync(real.path);
      final cache = Directory(linked.path);
      final copy = _write(real, 'file_picker/5d0e/route.gpx', _gpx);

      final route = await readPickedGpx(copy.path, cache);
      expect(route.name, 'Home loop');
      expect(copy.existsSync(), isFalse);
      expect(
        Directory(p.join(real.path, 'file_picker', '5d0e')).existsSync(),
        isFalse,
      );
      expect(
        Directory(p.join(real.path, 'file_picker')).existsSync(),
        isTrue,
        reason: 'only the folder made for this file goes',
      );
    });

    test('is deleted when the picked path is reached through a symlink, '
        'and the cache is not', () async {
      final real = _cache();
      final linked = Link(p.join(_cache().path, 'user0'))
        ..createSync(real.path);
      final copy = _write(real, 'file_picker/8a41/route.gpx', _gpx);

      await readPickedGpx(
        p.join(linked.path, 'file_picker', '8a41', 'route.gpx'),
        real,
      );
      expect(copy.existsSync(), isFalse);
      expect(
        Directory(p.join(real.path, 'file_picker', '8a41')).existsSync(),
        isFalse,
      );
    });

    test('a link in the picker\'s folder to the rider\'s own file is '
        'removed, and the file stays', () async {
      final cache = _cache();
      final own = _write(_cache(), 'Downloads/route.gpx', _gpx);
      final link = Link(p.join(cache.path, 'file_picker', 'c3', 'route.gpx'))
        ..createSync(own.path, recursive: true);

      await readPickedGpx(link.path, cache);
      expect(link.existsSync(), isFalse);
      expect(own.existsSync(), isTrue);
      expect(own.readAsStringSync(), _gpx);
    });

    test(
      'a file outside the picker\'s cache is the rider\'s, and stays',
      () async {
        final cache = _cache();
        final own = _write(_cache(), 'Downloads/route.gpx', _gpx);
        await readPickedGpx(own.path, cache);
        expect(own.existsSync(), isTrue);
      },
    );
  });

  test(
    'every unencrypted copy in the cache is cleared, and nothing else',
    () async {
      final cache = _cache();
      final export = _write(cache, 'fuelcue-export.json', '{}');
      final shared = _write(cache, 'share_plus/fuelcue-export.json', '{}');
      final picked = _write(cache, 'file_picker/9c/route.gpx', _gpx);
      final other = _write(cache, 'flutter_engine/keep.bin', 'x');

      await clearCachedCopies(cache);
      expect(export.existsSync(), isFalse);
      expect(shared.existsSync(), isFalse);
      expect(picked.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);

      // Nothing there is not an error.
      await clearCachedCopies(cache);
    },
  );

  test(
    'clearing the export leaves an imported route for its own clean-up',
    () async {
      final cache = _cache();
      final shared = _write(cache, 'share_plus/fuelcue-export.json', '{}');
      final picked = _write(cache, 'file_picker/9c/route.gpx', _gpx);
      await clearExportCopies(cache);
      expect(shared.existsSync(), isFalse);
      expect(picked.existsSync(), isTrue);
    },
  );
}
