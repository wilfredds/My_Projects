import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:fuelcue/data/db/database.dart';
import 'package:fuelcue/data/seed.dart';

import '../support/fakes.dart';

/// The bundled list with [change] applied to its decoded form.
String _bundled(void Function(List<Map<String, Object?>> foods) change) {
  final decoded = jsonDecode(builtInFoodsJson()) as Map<String, Object?>;
  final foods = (decoded['foods']! as List).cast<Map<String, Object?>>();
  change(foods);
  return jsonEncode(decoded);
}

void main() {
  test('a built-in the server once delivered still takes a corrected value '
      'from a newer app', () async {
    final (db, repo) = await openTestRepository();
    final first =
        (jsonDecode(builtInFoodsJson())['foods'] as List).first
            as Map<String, Object?>;
    final id = first['id']! as String;
    final served = DateTime.utc(2026, 6, 1);

    // As a pull leaves it: the server's copy, its stamp, synced.
    await (db.update(db.foods)..where((f) => f.id.equals(id))).write(
      FoodsCompanion(
        carbsG: const Value(1),
        updatedAt: Value(served),
        syncedAt: Value(served),
        dirty: const Value(false),
      ),
    );

    await seedBuiltInFoods(
      db,
      _bundled((foods) => foods.first['carbs_g'] = 31.5),
    );
    final row = (await repo.foods()).singleWhere((f) => f.id == id);
    expect(row.carbsG, 31.5, reason: 'the bundled list wins on the phone');
    expect(row.dirty, isFalse, reason: 'a built-in is never pushed');
    expect(row.syncedAt, served);
  });

  test('an unchanged list writes nothing', () async {
    final (db, repo) = await openTestRepository();
    final id = (await repo.foods()).firstWhere((f) => f.builtIn).id;
    final served = DateTime.utc(2026, 6, 1);
    await (db.update(db.foods)..where((f) => f.id.equals(id))).write(
      FoodsCompanion(updatedAt: Value(served), syncedAt: Value(served)),
    );

    // SQLite counts every row an insert, update or delete touched on this
    // connection, including an upsert that rewrites a row with the values
    // it already had.
    Future<int> writes() async =>
        (await db.customSelect('SELECT total_changes() AS n').getSingle())
            .read<int>('n');

    var before = await writes();
    await seedBuiltInFoods(db, builtInFoodsJson());
    expect(await writes() - before, 0, reason: 'no row was rewritten');
    final row = (await repo.foods()).singleWhere((f) => f.id == id);
    expect(row.updatedAt, served, reason: 'the server\'s stamp is kept');

    // The count does see a real correction: one changed food, one write.
    before = await writes();
    await seedBuiltInFoods(
      db,
      _bundled((foods) => foods.first['sodium_mg'] = 999),
    );
    expect(await writes() - before, 1);
  });

  test('a built-in dropped from the list is retired, and comes back if it '
      'returns; the rider\'s own foods are left alone', () async {
    final (db, repo) = await openTestRepository();
    await repo.saveFood(
      name: 'Lola\'s suman',
      portionLabel: '1 piece',
      carbsG: 30,
      sodiumMg: 20,
      fluidMl: 0,
      isDrink: false,
    );
    final all = await repo.foods();
    final builtIns = all.where((f) => f.builtIn).length;
    final dropped =
        (jsonDecode(builtInFoodsJson())['foods'] as List).first['id'] as String;

    final retiredAt = DateTime.utc(2027, 1, 2);
    await seedBuiltInFoods(
      db,
      _bundled((foods) => foods.removeAt(0)),
      now: retiredAt,
    );
    final after = await repo.foods();
    expect(after.map((f) => f.id), isNot(contains(dropped)));
    expect(after.where((f) => f.builtIn), hasLength(builtIns - 1));
    expect(after.where((f) => !f.builtIn).single.name, 'Lola\'s suman');
    final row = await (db.select(
      db.foods,
    )..where((f) => f.id.equals(dropped))).getSingle();
    expect(row.deletedAt, retiredAt, reason: 'kept for the plans that use it');
    expect(row.dirty, isFalse, reason: 'a built-in is never pushed');

    await seedBuiltInFoods(db, builtInFoodsJson());
    expect((await repo.foods()).map((f) => f.id), contains(dropped));
  });
}
