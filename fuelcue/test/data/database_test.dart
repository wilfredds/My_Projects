import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/db/open.dart';

void main() {
  test('the schema creates and a row round-trips with UTC timestamps', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime.utc(2026, 5, 10, 6, 30);

    await db.into(db.profiles).insert(
      ProfilesCompanion.insert(weightKg: 70, birthYear: 2003, updatedAt: now),
    );
    final row = await db.select(db.profiles).getSingle();
    expect(row.id, Profiles.me);
    expect(row.updatedAt, now);
    expect(row.updatedAt.isUtc, isTrue);
    expect(row.dirty, isTrue);
    expect(row.cueConfirmation, 'assume_done');
    expect(row.routeBackup, isFalse, reason: 'raw GPS stays on the phone');

    // Stored as ISO 8601 text, the same form the server uses.
    final raw = await db.customSelect('SELECT updated_at FROM profiles').getSingle();
    expect(raw.data['updated_at'], '2026-05-10T06:30:00.000Z');
  });

  test('wipe removes every row from every table', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime.utc(2026);
    await db.into(db.profiles).insert(
      ProfilesCompanion.insert(weightKg: 70, birthYear: 2003, updatedAt: now),
    );
    await db.into(db.settings).insert(
      SettingsCompanion.insert(key: 'k', value: 'v'),
    );
    await db.wipe();
    for (final table in db.allTables) {
      final count = await db.customSelect(
        'SELECT COUNT(*) AS n FROM ${table.actualTableName}',
      ).getSingle();
      expect(count.data['n'], 0, reason: table.actualTableName);
    }
  });

  test('the database file is encrypted: unreadable without the key', () async {
    final dir = await Directory.systemTemp.createTemp('fuelcue_db_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/fuelcue.sqlite');
    const key = '6a1f0d3c9b7e4a58a1c2d3e4f5061728394a5b6c7d8e9f00112233445566778f';

    final db = AppDatabase(openEncrypted(file, key));
    await db.into(db.settings).insert(
      SettingsCompanion.insert(key: 'secret', value: 'saging-na-saba'),
    );
    await db.close();

    // A plain SQLite file starts with this text. An encrypted one does not,
    // and nothing the rider typed appears in it.
    final bytes = await file.readAsBytes();
    final head = String.fromCharCodes(bytes.take(15));
    expect(head, isNot('SQLite format 3'));
    expect(String.fromCharCodes(bytes).contains('saging-na-saba'), isFalse);

    // The right key reads it back.
    final again = AppDatabase(openEncrypted(file, key));
    expect((await again.select(again.settings).getSingle()).value, 'saging-na-saba');
    await again.close();

    // The wrong key, and no key at all, cannot.
    final wrong = AppDatabase(openEncrypted(file, key.replaceFirst('6', '7')));
    await expectLater(wrong.select(wrong.settings).get(), throwsA(anything));
    await wrong.close();
    final plain = AppDatabase(NativeDatabase(file));
    await expectLater(plain.select(plain.settings).get(), throwsA(anything));
    await plain.close();
  });
}
