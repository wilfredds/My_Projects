import 'dart:convert';

import 'package:drift/drift.dart';

import 'db/database.dart';

/// Loads the built-in Baon list (assets/baon/builtin_foods.json) into the
/// database. The same file generates the server's seed migration, so the
/// two cannot drift apart.
///
/// The bundled list is the truth for built-in foods on the phone. Safe to run
/// on every start: rows are matched by their fixed ids, and a built-in row is
/// only rewritten when its values differ from the bundled list, whether or
/// not a sync has delivered it since (a sync never sends a built-in again
/// unless the server changes it, so a newer app would otherwise never correct
/// one). A built-in that is no longer in the list is retired: marked deleted,
/// so it leaves the library and the planner, while the plans and rides that
/// used it keep their link. Built-in rows are never marked dirty, so they are
/// never pushed to the server. The rider's own foods are not touched.
Future<int> seedBuiltInFoods(
  AppDatabase db,
  String json, {
  DateTime? now,
}) async {
  final decoded = jsonDecode(json) as Map<String, Object?>;
  final foods = (decoded['foods']! as List).cast<Map<String, Object?>>();
  final epoch = DateTime.utc(2026);
  final ids = [for (final food in foods) food['id']! as String];

  await db.transaction(() async {
    await db.batch((batch) {
      for (final food in foods) {
        final id = food['id']! as String;
        final name = food['name']! as String;
        final nameTl = food['name_tl'] as String?;
        final portion = food['portion']! as String;
        final portionTl = food['portion_tl'] as String?;
        final carbs = (food['carbs_g']! as num).toDouble();
        final sodium = (food['sodium_mg']! as num).round();
        final fluid = (food['fluid_ml']! as num).round();
        final isDrink = food['is_drink']! as bool;
        final values = FoodsCompanion(
          builtIn: const Value(true),
          name: Value(name),
          nameTl: Value(nameTl),
          portionLabel: Value(portion),
          portionLabelTl: Value(portionTl),
          carbsG: Value(carbs),
          sodiumMg: Value(sodium),
          fluidMl: Value(fluid),
          isDrink: Value(isDrink),
          deletedAt: const Value(null),
          dirty: const Value(false),
        );
        batch.insert(
          db.foods,
          values.copyWith(id: Value(id), updatedAt: Value(epoch)),
          onConflict: DoUpdate<$FoodsTable, FoodRow>(
            // The row's stamp stays: one the server delivered is the
            // server's.
            (_) => values,
            where: (old) =>
                old.builtIn.equals(true) &
                (old.name.isNotValue(name) |
                    old.nameTl.isNotExp(Variable<String>(nameTl)) |
                    old.portionLabel.isNotValue(portion) |
                    old.portionLabelTl.isNotExp(Variable<String>(portionTl)) |
                    old.carbsG.isNotValue(carbs) |
                    old.sodiumMg.isNotValue(sodium) |
                    old.fluidMl.isNotValue(fluid) |
                    old.isDrink.isNotValue(isDrink) |
                    old.deletedAt.isNotNull() |
                    old.dirty.isNotValue(false)),
          ),
        );
      }
    });
    // An empty list is a broken file, not an instruction to retire every
    // built-in food.
    if (ids.isEmpty) return;
    await (db.update(db.foods)..where(
          (f) =>
              f.builtIn.equals(true) & f.id.isNotIn(ids) & f.deletedAt.isNull(),
        ))
        .write(
          FoodsCompanion(
            deletedAt: Value(now ?? DateTime.now().toUtc()),
            dirty: const Value(false),
          ),
        );
  });
  return foods.length;
}
