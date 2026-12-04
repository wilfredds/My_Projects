# FuelCue

A real-time ride fueling coach for cyclists. You plan a ride, pocket the
phone, and it tells you — by voice, vibration and a big on-screen card — when
to drink, when to eat and when the heat is getting dangerous. Flutter,
Android first, English and Tagalog.

FuelCue is a reminder tool, not medical advice. The nutrition defaults and the
built-in food values have **not** been reviewed by a registered
nutritionist-dietitian yet; that review has to happen before a public release.

## Status

Working name, first build. Everything below is implemented and covered by
automated tests, but **no part of it has run on a real phone yet**. See
[What is and is not verified](#what-is-and-is-not-verified).

| Area | State |
|---|---|
| Coaching engine (`packages/fuel_engine`) | Done — 131 tests |
| Local encrypted database, repository | Done |
| Onboarding, profile, sweat test, weight log | Done |
| Baon (food) library, 23 built-in Filipino ride foods | Done — values approximate |
| Ride planner, GPX import, heat forecast, pre-ride brief | Done |
| Live ride: cues, manual logging, symptoms, kill-and-resume | Done — hardware side untested |
| Post-ride review, history | Done |
| Accounts, sync, export, delete-my-data | Done — never run against a real Supabase project |
| Heart rate, barometer, Bluetooth sensors, adaptive learning | Not started (later versions) |

## How it is put together

```
packages/fuel_engine/   Pure Dart. All of the coaching logic. No Flutter, no clock, no I/O.
lib/
  data/                 Drift (SQLite) schema, repository, GPX parser, weather client
  data/sync/            Supabase account + push/pull sync
  ride/                 The live ride: session, sensors, voice/vibration/notification output
  features/             One folder per screen
  app/                  Theme, Riverpod providers, navigation
  l10n/                 app_en.arb, app_tl.arb — every word the rider sees
supabase/               Postgres schema, row-level security and its tests
assets/baon/            The built-in food list (source of truth for the app and the server seed)
```

The rule that shapes everything: **the engine decides, the app only renders.**
`RideEngine` is fed one `RideTick` every few seconds (elapsed time, speed,
slope) and answers with events such as `CueIssued`. It never reads a clock or
a sensor itself, which is why a whole five-hour ride can be replayed in a unit
test in milliseconds. Every physiological number lives in
`packages/fuel_engine/lib/src/constants.dart` with a comment naming its
source, and the hard safety caps (90 g carbohydrate and 1 L fluid per hour)
are applied in one function at the end of the pipeline.

During a ride the app needs no network. The engine's state is written to the
local database every 15 seconds, so if Android kills the app mid-ride it
resumes from the last snapshot.

### Data and privacy

- The local database is encrypted (SQLite3 Multiple Ciphers). The key is
  generated on the phone and kept in the Android Keystore.
- Sync is optional. The app runs fully without an account or a server.
- GPS samples stay on the phone unless the rider switches on route backup.
- The weather lookup sends coordinates rounded to 0.1° (about 11 km) and
  nothing else.
- On the server every table has row-level security, enabled and forced, and a
  test proving a second user is refused. See `supabase/README.md`.
- Settings has "Export my data" and "Delete everything" (server account
  first, then the phone).

## Running it

You need Flutter 3.50.x (Dart 3.14).

```bash
cd fuelcue
flutter pub get
flutter run                      # works with no server configured
```

To switch on accounts and sync, pass your Supabase project's URL and **anon**
key at build time. Never the service-role key — that one must not leave the
server.

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR-ANON-KEY
```

Apply the database first: `supabase/README.md` has the steps.

### Getting an APK without a local Android SDK

The `FuelCue CI` workflow builds a debug APK and an arm64 release APK and
uploads them as the `fuelcue-apk` artifact (Actions → the run → Artifacts).
The release APK is signed with the debug key: fine for sideloading onto your
own phone, not for the Play Store.

## Checks

```bash
# Engine
cd packages/fuel_engine && dart analyze --fatal-infos && dart test

# App
cd fuelcue && flutter analyze --fatal-infos && flutter test

# Database rules (needs a local Postgres 15+; no Supabase project required)
tool/db-test.sh
```

After changing the Drift schema or an `.arb` file, regenerate and commit:

```bash
dart run build_runner build
flutter gen-l10n
```

CI fails if the generated files are stale.

## What is and is not verified

Verified by automated tests, here and in CI:

- The engine: targets, the fuel tank, heat bands, caps, cue scheduling,
  snooze/skip/return, catch-up, save and restore (131 tests).
- The app against a real in-memory database with fake hardware: onboarding,
  plan → brief → ride → cue → review → history, resume, settings, export,
  delete, Baon, sweat test, GPX import, forecast privacy, sync logic, cue
  wording, English/Tagalog parity, and a small-phone, large-text layout
  sweep in both languages, the GPS fix filter (missing speed, altitude or
  accuracy, gaps, a phone clock that is off), one live session per ride,
  resuming after a long gap, the catch-up card on voice, vibration and the
  notification, and Settings changes mid-ride (209 tests).
- The Postgres schema and its row-level security (481 assertions).

Not verified — needs a person with a phone, or a real project:

- GPS as a foreground service with the screen off, voice (text-to-speech),
  vibration, the notification's Done / Later / Skip buttons, and the
  catch-up card's own notification with its "All done" button.
- Battery use over a long ride, and behaviour on phones that kill background
  apps aggressively.
- Sign-in and sync against a live Supabase project.
- The live Open-Meteo response (the parser is tested against the documented
  shape only).

## Decisions still open

These were chosen conservatively so the build could proceed; each is one
constant or one setting to change.

- **Resuming after a long gap.** A ride resumed within 30 minutes of the
  app last seeing it counts the gap as ridden at planned pace (the app was
  killed in a pocket); after that the gap is not counted
  (`RideSession.resumeBridgesAtMost`).
- **Cue confirmation.** A cue is assumed done after 3 minutes unless skipped
  (safer on the bike). "Tap to confirm" is available in Settings.
  Done on a refill cue counts as "I refilled": the bottle gauge fills up
  again. A refill cue left alone is only a reminder and changes nothing.
- **Minimum age 18** (`Limits.minimumAge`).
- **Built-in food values** are approximate and need a nutritionist's review.
- **Name.** "FuelCue" has not had a Play Store or trademark check.
