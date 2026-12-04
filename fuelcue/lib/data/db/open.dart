import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Opens [file] as an encrypted database.
///
/// The SQLite build bundled with the app is SQLite3 Multiple Ciphers (see
/// `hooks` in pubspec.yaml), so `PRAGMA key` encrypts every page. [key] is
/// 64 hexadecimal characters; nothing else is accepted, which is also what
/// makes it safe to place inside the statement.
QueryExecutor openEncrypted(File file, String key) {
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) {
    throw ArgumentError('The database key must be 64 hex characters.');
  }
  return NativeDatabase.createInBackground(
    file,
    setup: (db) {
      db.execute("PRAGMA key = '$key'");
      // Fails here, not later, when the key is wrong.
      db.execute('SELECT count(*) FROM sqlite_master');
    },
  );
}

/// Where the database key lives: the Android Keystore, through
/// flutter_secure_storage. It never goes into the database, a preference
/// file, or a log.
abstract interface class KeyStore {
  Future<String?> read();
  Future<void> write(String key);
  Future<void> delete();
}

final class SecureKeyStore implements KeyStore {
  const SecureKeyStore();

  static const _name = 'fuelcue.db.key.v1';
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _name);

  @override
  Future<void> write(String key) => _storage.write(key: _name, value: key);

  @override
  Future<void> delete() => _storage.delete(key: _name);
}

/// A fresh 256-bit key from the system's secure random source.
String generateDatabaseKey([Random? random]) {
  final source = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 32; i++) {
    buffer.write(source.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

const databaseFileName = 'fuelcue.sqlite';

Future<File> databaseFile() async {
  final dir = await getApplicationSupportDirectory();
  return File(p.join(dir.path, databaseFileName));
}

/// Opens the app's database, creating its key on first run.
///
/// If the key has been lost (the app's data was restored to a new phone
/// without the Keystore, for instance) the old file cannot be read by
/// anyone, so it is set aside and a new database is started. A signed-in
/// rider gets their data back from the server on the next sync.
Future<QueryExecutor> openAppDatabase({
  KeyStore keys = const SecureKeyStore(),
}) async {
  final file = await databaseFile();
  var key = await keys.read();
  if (key == null) {
    if (await file.exists()) {
      await file.rename('${file.path}.unreadable');
    }
    key = generateDatabaseKey();
    await keys.write(key);
  }
  return openEncrypted(file, key);
}
