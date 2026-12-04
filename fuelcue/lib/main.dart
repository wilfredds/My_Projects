import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/device.dart';
import 'app/providers.dart';
import 'data/db/database.dart';
import 'data/db/open.dart';
import 'data/seed.dart';
import 'data/sync/account.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The encrypted database must be open before anything is drawn: every
  // screen reads from it, and the rider's data never touches the disk
  // unencrypted.
  final database = AppDatabase(await openAppDatabase());
  await seedBuiltInFoods(
    database,
    await rootBundle.loadString('assets/baon/builtin_foods.json'),
  );

  // Unencrypted copies an earlier run left in the cache (an export the
  // share sheet was given, an imported GPX file) are not kept.
  unawaited(clearPhoneCachedCopies());

  // Optional. Null when this build was made without a server configured,
  // and the whole app still works.
  final account = await SupabaseAccount.connect();

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        accountProvider.overrideWithValue(account),
      ],
      child: const FuelCueApp(),
    ),
  );
}
