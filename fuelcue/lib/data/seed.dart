import 'dart:convert';

import 'package:drift/drift.dart';

import 'db/database.dart';

/// Loads the built-in Baon list (assets/baon/builtin_foods.json) into the
/// database. The same file generates the server's seed migration, so the
/// two cannot drift apart.
///
/// Safe to run on every start: rows are matched by their fixed ids, and a
/// built-in row is only rewritten when the bundled list has changed. Built-in
/// rows are never marked dirty, so they are never pushed to the server.
Future<int> seedBuiltInFoods(AppDatabase db, String json) async {
  final decoded = jsonDecode(json) as Map<String, Object?>;
  final foods = (decoded['foods']! as List).cast<Map<String, Object?>>();
  final epoch = DateTime.utc(2026);

  await db.batch((batch) {
    for (final food in foods) {
      final row = FoodsCompanion.insert(
        id: food['id']! as String,
        builtIn: const Value(true),
        name: food['name']! as String,
        nameTl: Value(food['name_tl'] as String?),
        portionLabel: food['portion']! as String,
        portionLabelTl: Value(food['portion_tl'] as String?),
        carbsG: (food['carbs_g']! as num).toDouble(),
        sodiumMg: Value((food['sodium_mg']! as num).round()),
        fluidMl: Value((food['fluid_ml']! as num).round()),
        isDrink: Value(food['is_drink']! as bool),
        updatedAt: epoch,
        dirty: const Value(false),
      );
      batch.insert(
        db.foods,
        row,
        onConflict: DoUpdate<$FoodsTable, FoodRow>(
          (_) => row,
          // A row the server has since delivered keeps the server's stamp.
          where: (old) => old.builtIn.equals(true) & old.syncedAt.isNull(),
        ),
      );
    }
  });
  return foods.length;
}
