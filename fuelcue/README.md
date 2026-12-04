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

### Keeping the ride alive on Android

A rider pockets the phone, so the ride has to keep coaching with the screen
off and with FuelCue's window gone. Three pieces make that work:

- **The ride outlives the window.** `MainActivity.kt` keeps its Flutter
  engine in `FlutterEngineCache` and never destroys it with the Activity.
  The Dart isolate, which holds the engine, the one-second timer, voice and
  vibration, survives Back and a swipe out of Recents; opening the app again
  attaches a new window to the same ride.
- **A foreground service for every ride.** `RideService.kt` runs from the
  start of a ride to its end (finish, discard or the app shutting down),
  whether GPS is on or not. It shows the "FuelCue is coaching your ride"
  notification in the rider's language and holds a partial wake lock so the
  timer keeps ticking with the screen off. Its type is `location` when
  location is allowed and `health` for a ride timed without GPS. Dart drives
  it through `RideKeepAlive` (`lib/ride/ride_io.dart`) over the
  `app.fuelcue/ride` method channel.
- **Back never closes a running ride.** Back on the ride screen goes to
  Home; Back on Home sends the app to the background (`moveTaskToBack`)
  instead of closing it, until the ride has ended.

GPS uses geolocator without its own foreground mode: that mode's service,
notification and wake lock used to outlive the ride once a notification
button had been tapped (the plugin's button handler starts a second Flutter
engine, which kept geolocator's service pinned). geolocator stops its
updates when the window is destroyed, so `MainActivity` tells Dart and
`PhoneSensors` asks for them again; `RideService` keeps location allowed
in the background.

The ride clock reads `SystemClock.elapsedRealtime` (through the same
channel), which keeps counting while the phone sleeps, so if Android ever
does suspend the phone mid-ride the lost minutes are counted and the
engine's watchdog cue fires instead of the schedule silently slipping.

Cue speech asks for transient audio focus that lets other sound duck, so
music drops under a cue and comes back after it.

#### Play Console: foreground service declaration

Before the first Play upload, fill in **App content → Foreground service
permissions** for both types the manifest declares:

- `FOREGROUND_SERVICE_LOCATION`: "Tracks the distance, speed and climbing
  of a bike ride the rider started, to time eating and drinking reminders
  while the phone is in a pocket with the screen off."
- `FOREGROUND_SERVICE_HEALTH`: "Times eating and drinking reminders for a
  bike ride the rider started, when location is off: a fitness/exercise
  session that must keep running with the screen off."

Google asks for a short video of each: start a ride, lock the phone, and
show the cue arriving (once with location allowed, once with it refused).
The manifest also declares `HIGH_SAMPLING_RATE_SENSORS`, an install-time
permission that Android 14+ requires before a `health` service may start.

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
  notification, Settings changes mid-ride, the ride's foreground service
  started for every ride (GPS or timer) and stopped on finish, discard and
  detach, Back never closing the app while a ride runs, a forged
  "notification opened" intent answering nothing, cue speech asking for
  audio focus, the notification channels named in the rider's language,
  and a ride clock that counts minutes the phone slept through (227 tests).
- The Postgres schema and its row-level security (481 assertions).

Not verified — needs a person with a phone, or a real project:

- Everything in `MainActivity.kt` and `RideService.kt`: the cached engine,
  the foreground service, its wake lock, Back sending the app to the
  background, and GPS carrying on after the window is gone. The Dart side of
  each is tested against fakes; the Kotlin has only been compiled by CI.
- Voice (text-to-speech) and music ducking under it, vibration, the
  notification's Done / Later / Skip buttons, and the catch-up card's own
  notification with its "All done" button.

On a phone, check at least this before a release:

1. Start a ride with location allowed and lock the phone: the first cue
   (about 20 minutes in) is spoken and vibrated on time.
2. The same with location refused (the ride runs as a timer).
3. Back twice from the ride screen, then swipe FuelCue out of Recents: the
   "coaching your ride" notification stays and cues keep coming. Tap it:
   the ride screen is where it was, distance still counting.
4. Tap Done on a cue notification once, swipe the app from Recents, then
   end the ride: the ongoing notification disappears, and
   `adb shell dumpsys power | grep -i wake` shows no FuelCue or Geolocator
   wake lock.
5. With music playing in an earbud, a cue ducks the music.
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
