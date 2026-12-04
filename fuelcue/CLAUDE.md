# FuelCue

Real-time ride fueling coach. Flutter, Android first. `README.md` has the
overview; `supabase/README.md` has the database rules.

## Architecture rules

- `packages/fuel_engine` is pure Dart. No Flutter imports, no clock reads, no
  I/O. Time arrives in `RideTick.wall`; nothing in the engine calls
  `DateTime.now()`.
- All physiological constants live in
  `packages/fuel_engine/lib/src/constants.dart`, each with a comment naming
  its source.
- Safety caps are applied in one function at the end of the pipeline
  (`safety_caps.dart`). Do not cap anywhere else.
- UI renders `Cue` objects. It never computes targets.
- The app must work with no network during a ride, and with no Supabase
  project configured at all.
- Screens talk to `Repository` through Riverpod providers
  (`lib/app/providers.dart`), never to Drift directly.
- Hardware sits behind `RideSensors`, `CueOutput`, `RideKeepAlive` and
  `PhoneReadiness` (`lib/ride/ride_io.dart`). The real ones are in
  `platform_io.dart`; tests use the fakes in `test/support/fakes.dart`.
- Permission prompts belong to the pre-ride check
  (`features/planner/ride_check_screen.dart`), always after an explanation.
  The one other prompt is location from the planner's "Check the forecast"
  button, whose privacy line says what is sent and stays beside it
  whatever note is showing; it goes through
  `askLocationForForecast` in the same file, which asks through
  `PhoneReadiness.askLocation` only while the phone still shows the prompt.
  `placeLookupProvider` (`lib/app/device.dart`), `PhoneSensors.start` and
  `PhoneOutput.prepare` only look; a prompt during a ride, or when a killed
  ride resumes, is a bug. On Android only the prompt's answer can say
  "refused for good" (`checkPermission` says `denied` either way), so both
  places keep it in `ride.location_refused` (`rememberLocationAnswer`);
  `FakeReadiness` models that and never reports `blocked` from a look.
  Never declare
  `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`: the check opens the phone's own
  battery-optimisation list instead (README, "Before a ride").
- Keep-screen-on is off unless the setting is exactly `'on'`. GPS is asked
  for every 3 s with no distance filter (`PhoneSensors.gpsInterval`); a
  distance filter would starve a stopped rider of fixes and break
  auto-pause. The battery estimate's rough figures live only in
  `lib/ride/battery_estimate.dart`.
- Release builds are obfuscated: R8 in `android/app/build.gradle.kts`,
  `--obfuscate --split-debug-info=build/symbols` for Dart. Symbols never go
  in the repository.
- Every ride, GPS or not, runs inside the app's own foreground service
  (`RideService.kt`, through `RideKeepAlive`), started when the session
  connects and stopped on finish, discard and detach. Do not go back to
  geolocator's `ForegroundNotificationConfig`: README, "Keeping the ride
  alive on Android", says why.

## Workflow

- Engine changes: write or update the tests first.
- Before saying a task is done, run both and read the output:
  - `cd packages/fuel_engine && dart analyze --fatal-infos && dart test`
  - `flutter analyze --fatal-infos && timeout 600 flutter test`
- After changing `lib/data/db/database.dart` or an `.arb` file, run
  `dart run build_runner build` and `flutter gen-l10n`, and commit the result.
  CI fails on stale generated code.
- Database changes: add a migration under `supabase/migrations/`, extend
  `supabase/tests/rls_test.sql`, run `tool/db-test.sh`.
- Never commit secrets. Keys come from `--dart-define` or `.env` (gitignored).
- Only the Supabase anon key may appear in app code. The service-role key
  never leaves the server.
- Every new table needs an RLS policy and a test that a second user is denied.
- Raw GPS stays on the phone unless the rider has switched on route backup.
- Every server CHECK is mirrored in `lib/data/server_rules.dart`;
  `test/data/server_rules_test.dart` parses every migration (in order,
  `create table` and `alter table ... add column`) and fails on any
  difference. A form limit (`Limits`) may be stricter than the server, never
  looser. Sync sends every row through `ServerRules.serverSafe`.
- The phone's data belongs to the account in the `sync.owner` setting.
  `SyncService` refuses to run for any other account until the rider has
  chosen (Settings); never bypass that check, and clear the pull cursors
  whenever the owner changes. Close the `SyncService` (`stopSync` in
  `settings_screen.dart`) before wiping the database, and end a running
  ride with the controller's `finish(discard: true)`, never `detach()`,
  which leaves its cue on the lock screen. `removePhoneData` does both.
- The Supabase session lives in flutter_secure_storage
  (`secureAuthOptions` in `lib/data/sync/secure_session_storage.dart`).
  Never call `Supabase.initialize` without it.

## Style

- Riverpod for state. Drift for local storage.
- All rider-facing text lives in `lib/l10n/app_en.arb` and `app_tl.arb`, never
  inline. `test/ride/cue_text_test.dart` fails if the two files drift apart.
- Speak beginner: "one banana", not "25 g CHO".
- Cue text is at least 28 sp (`Touch.cueText`); ride controls are at least
  64 dp (`Touch.ride`); every other control at least 48 dp.
- Colour never carries meaning alone: blue = drink, amber = eat, red = heat,
  green = fine, always with an icon or a word.

## Things that will bite you

- **Import `package:material_ui/material_ui.dart`, not
  `package:flutter/material.dart`.** In this Flutter version they are
  different class hierarchies and do not mix. For the same reason
  `MaterialApp` uses `[L10n.delegate, ...GlobalMaterialLocalizations.delegates]`,
  not the generated `L10n.localizationsDelegates`.
- **Always run widget tests under `timeout`.** A test that awaits real I/O
  outside `tester.runAsync` hangs for ten minutes instead of failing.
- In widget tests, open, seed and close the database inside
  `tester.runAsync`, and read assets from disk (`builtInFoodsJson()`):
  `rootBundle.loadString` never completes in the second test of a file.
- The ride timer ticks once a second and reads `SleepAwareClock`: the phone's
  `elapsedRealtime` when the Android side answers, a `Stopwatch` when it
  does not. Tests set `rideAutoTickProvider` to false and drive the session
  with `rideFor(...)`, or with `tickNow()` and `FakeKeepAlive.bootClock` to
  test the clock itself.
- The Flutter engine outlives the Activity (`MainActivity.kt` caches it), so
  `main()` runs once per process, not once per window, and a running
  `RideSession` survives the window closing. Back on Home while a ride runs
  sends the app to the background; `test/app/back_test.dart` guards it.
- A widget that ending the ride or a wipe takes off the screen (Home's
  ride card, Settings once the profile is gone) must not gate what follows
  on its own `mounted` or `ref`: navigate with the `NavigatorState` and
  read providers from the `ProviderContainer` captured before the await.
  Widget tests only see this when a fake holds the await open while frames
  are pumped (`FakeKeepAlive.holdStop`, `Harness.holdCacheClean`).
- A Riverpod notifier cannot read `state` inside `ref.onDispose`;
  `RideSessionController` keeps its own `_current` for that.
- `flutter_local_notifications` delivers notification-button taps in a
  background isolate. They are forwarded to the UI isolate through
  `IsolateNameServer` (`platform_io.dart`). That is the only way an answer
  may arrive: `onDidReceiveNotificationResponse` comes through the exported
  MainActivity, where any app can forge one, so it answers nothing.
- There is no Android SDK in the remote environment (`dl.google.com` is
  blocked), so the APK is only ever built by `fuelcue-ci.yml`. Nothing in
  `platform_io.dart` or the Android manifest has been exercised on a device.
  Say so rather than claiming such a change is tested.
