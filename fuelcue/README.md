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
| Coaching engine (`packages/fuel_engine`) | Done — 154 tests |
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

### The ride screen

`lib/features/ride/ride_screen.dart` follows the blueprint's "no typing
while moving" rule. While a cue is up, the bottom half of the screen is one
Done button, with Later and Skip smaller above it when the cue allows them;
each answer names the cue it was drawn for, so a tap that lands after a
newer cue has replaced it answers nothing. I ate, I drank and Refilled come
back once the cue is answered; Cramps or dizzy stays reachable either way
(under the gauges while a cue is up). Whenever a new cue appears, the list
above the answers scrolls back to the top, so its words are in view even if
the rider had scrolled down to Cramps or dizzy. The fuel tank is a teaching picture,
not a measurement, and the screen says so: a bar and rough words for a
screen reader, never a percentage or grams. Ending a ride, from the ride
screen or from Home's "End it", always asks first. `test/app/small_screen_test.dart`
checks that a cue can be answered without scrolling on a 360×640 phone
with 130% text, in both languages, and that every amount on the I drank
sheet and every food on the I ate sheet is whole, above the navigation bar,
glove-sized and tappable there. The drink sheet is as tall as its four
buttons need (scroll-controlled), not the default 9/16 of the screen.

The tank never moves while the rider is moving: it changes in one quiet
step. At a stop (the catch-up card is up) and on the review it refills with
a short wave (`TankWave` in `lib/ui/widgets.dart`) that plays once and
settles; with the phone's "remove animations" setting on
(`MediaQuery.disableAnimationsOf`) it is a plain bar there too.

### The pre-ride brief speaks food

[BLUEPRINT] "what to pack (\"2 bottles, 3 bananas, 1 electrolyte
sachet\")". The Pack card lists the food the rider chose in the planner, in
the same words as the cues ("2 bananas", "one small pack of dried mango
(30 g)"). If they chose nothing, the planner (`RidePlanner.plan`, from the
Baon list's banana and suman, `Repository.suggestedFoodIds`) suggests whole
portions that cover the plan's eat cues, one kind of food up to four
portions and the two taking turns beyond that. If what they chose does not
cover the eat cues (too little food, or only drinks: the ride never offers
a drink for an eat cue), the card says what more to bring, in the food they
packed most of or, with only drinks, the Baon list's. Either way the food
the brief names joins the ride's pantry and the plan is run again with it,
so every eat cue names a food, including the ones after the rider's own
food is gone. Grams appear only when there is no food to name, or when the
safety cap leaves room for less than half a portion of anything packed.

Cue wording counts in each food's own portion as the Baon list labels it
(`CueText.amount`): one portion of puto is "2 small pieces of puto", not
"one puto", and a portion that is one of the food itself ("1 medium",
"1 piece") is just the food: "half a banana", "2 bananas". Filipino food
names keep their form in English, as they do in Philippine English ("2
suman", "3 pandesal"; the ARB key `portionNamesAsTheyAre`), and a portion
in grams or millilitres is said as a number ("12.5 g of trail mix").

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
  `app.fuelcue/ride` method channel. If Android refuses the location type
  when the service starts, it falls back to the timer's type rather than
  stopping, and each stop names its own start (`stopSelf(startId)`), so a
  stop followed at once by a new start cannot bring the service down with
  that start's `startForeground` still owed (Android kills the app for
  that).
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

### Before a ride: location, notifications, battery

Start on the brief first runs a pre-ride check
(`lib/features/planner/ride_check_screen.dart`, through `PhoneReadiness`
in `lib/ride/ride_io.dart`). It opens only when something is missing, says
in plain words what each thing is for, and offers the fix. Nothing in it is
required: the ride always starts, as a timer when there is no location.

- **Location.** Explained first, then asked for with the phone's prompt.
  Switched off: a button to the location switch. Refused for good: a button
  to FuelCue's page in Settings. Android only says "refused for good" in the
  prompt's answer (looking always says "not asked"), so the check remembers
  that answer in the device setting `ride.location_refused` and offers
  Settings straight away on later rides, until location is allowed again.
  "Approximate" only (Android 12+): the
  "precise" prompt once, then Settings, because approximate fixes are too
  rough to measure a ride and are all dropped.
- **Notifications** (Android 13+): asked for, then the app's notification
  settings once the prompt will no longer show.
- **Battery optimisation**, once, before the first ride, and skippable:
  why some phones stop FuelCue mid-ride, and a button to the phone's
  battery-optimisation list (`ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS`).
  Not shown when `PowerManager.isIgnoringBatteryOptimizations` is already
  true. Settings has the same entry for later. FuelCue does **not** declare
  `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`: Play allows that one-tap prompt
  only for a few kinds of app, and the list needs no permission.

The check comes back to life when the rider returns from the phone's
Settings. The ride itself never shows a permission prompt: `PhoneSensors`
and `PhoneOutput` only look, so a ride resumed in a pocket stays quiet.

The one other place the location prompt can appear is the planner's
"Check the forecast" button, which always says beside it what it sends,
whatever note the last tap left. It asks
through the same `PhoneReadiness.askLocation`, only while the phone will
still show the prompt, and remembers a refusal for good in
`ride.location_refused` the same way (`askLocationForForecast` in
`ride_check_screen.dart`), so the check offers Settings straight away
afterwards. The lookup itself (`placeLookupProvider` in
`lib/app/device.dart`) only looks.

During the ride, GPS counts as working only while usable fixes arrive (one
in the last 12 s); otherwise the ride screen says it is running as a timer,
and why when the phone has said (location switched off mid-ride, approximate
only, not allowed).

### Battery

[BLUEPRINT] "Screen-off voice mode, lower GPS sampling, battery estimate in
the pre-ride brief."

- **Screen off by default.** "Keep the screen on during a ride" is off
  until the rider turns it on; voice and vibration carry every cue.
- **GPS every 3 s** (`PhoneSensors.gpsInterval`), high accuracy, no
  distance filter (a filter would starve a stopped rider of fixes and break
  auto-pause). Distance, slope and climbing at that rate are tested against
  a fix every second (`test/ride/fix_tracker_test.dart`).
- **An estimate in the brief**: a rough range for the planned time, with a
  warning when the phone's charge may not last with 20% to spare. The
  figures are typical ones for ride-recording apps, not measured with
  FuelCue; they live in one place, `lib/ride/battery_estimate.dart`, to be
  corrected after the first real rides.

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
FuelCue does not declare `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, so there is
no battery-optimisation exemption to justify: the pre-ride check only opens
the phone's own settings list.

### Data and privacy

- The local database is encrypted (SQLite3 Multiple Ciphers). The key is
  generated on the phone and kept in the Android Keystore.
- The account's session (access and refresh token) is kept in the Android
  Keystore too, through flutter_secure_storage
  (`lib/data/sync/secure_session_storage.dart`), not in SharedPreferences,
  supabase_flutter's default. A session an earlier build left in
  SharedPreferences is moved over once and deleted there.
- Everything the app saves is something the server accepts. The forms use the
  server's own CHECK limits (`Limits` in `lib/data/repository.dart`, mirrored
  from the migration in `lib/data/server_rules.dart`, compared by
  `test/data/server_rules_test.dart`), and every row is brought inside those
  rules on its way up, so a row saved by an earlier build, before the limits
  matched, cannot stop the sync. Plans go up to 600 km (rides are recorded to
  1000 km); a longer GPX route is planned as 600 km and the planner says so.
- The consent step names everything kept: weight, sweat tests, plans,
  food and drink, the maximum heart rate if added, and the birth year (only
  to check the rider is 18 or older). Its version is `consentVersion` in
  `lib/features/onboarding/onboarding_screen.dart`; a rider who agreed to an
  older version is shown the consent step again on the next start (not in
  the middle of a ride), and agreeing records the new version. There its
  language toggle stores the choice in the profile, as Settings does, since
  the profile's language is what the app speaks once there is one.
- Sync is optional. The app runs fully without an account or a server.
- Signed in, it backs up by itself when the app starts, when the rider signs
  in and whenever FuelCue comes back to the foreground (at most every
  10 minutes, never while a ride is open; `lib/app/auto_sync.dart`), as well
  as after each ride and on "Back up now". An offline attempt just fails
  quietly and is tried again next time.
- The phone's data belongs to one account: the first one that syncs it
  (`sync.owner`). Signed in as anyone else, nothing is sent or fetched until
  the rider chooses, in Settings, to remove this phone's data (that account's
  backup then comes down) or to add it to the new account (every row gets a
  new id and goes up there; the old account keeps its copy). Adding waits
  until no ride is open, because the live ride holds its foods by their old
  ids. Signing out offers "Also remove this phone's data", for a phone that
  changes hands; offline the account is still signed out on the phone, so
  the removal still happens, and a sign-out or removal that fails says so.
  Pull cursors are cleared whenever the owner changes.
- Removing this phone's data (Delete everything, Remove this phone's data,
  Sign out with "Also remove this phone's data") is allowed mid-ride, but
  the dialog then says the ride in progress will be ended and deleted and
  is in no backup (a ride is only sent once it has ended). The ride is
  ended and thrown away before the wipe, as Discard would, so its cue and
  stop card come down and voice, vibration, GPS and the ride's service stop
  (`removePhoneData` in `settings_screen.dart`; `detach()` would leave the
  cue up).
- A row the server refuses for good (a CHECK, row-level security, a missing
  parent, a malformed value) no longer stops the sync: that batch is retried
  one row at a time, the refused rows stay on the phone, and "Back up now"
  says which kinds of item they are. A row refused for a missing parent
  (23503) is offered again on every sync, since its parent may have reached
  the server since. Any other refused row stays out of later syncs until it
  is edited, and a GPS track refused for any reason until its ride is.
- Restoring on a new phone: onboarding's profile is stamped as older than
  any real edit, so the backed-up profile replaces it rather than the other
  way round. A ride's name, what was eaten and drunk, the rate managed and
  the fully-fueled badge sync with it (`0003_ride_results.sql`), so history,
  the streak and the 90 g/h unlock come back too.
- GPS samples stay on the phone unless the rider switches on route backup.
- The weather lookup sends coordinates rounded to 0.1° (about 11 km) and
  nothing else. The forecast belongs to the start time and ride length it
  was fetched for: change either and the planner drops it and asks for it
  again, so a cool morning forecast is never read against a midday ride.
  The ride reads it from when it really starts: Start on the brief moves
  the forecast to count from now (`startingAt` in `brief_screen.dart`). The
  moved forecast is kept while it still has an hourly point at or before
  the start and one within the ride's last hour: a start one to two hours
  late (depending on the clock minute) or five to six hours early.
  Otherwise Start drops it and shows the re-planned brief with a note
  before anything starts; the note says to set the start time to now and
  check the forecast again, since the planner's old start (or tomorrow's,
  once it has gone by) would fetch the same unusable window.
- Unencrypted copies do not linger. The export's own file goes when the
  share sheet closes, and the copy share_plus makes for the receiving app
  (`cache/share_plus`) five minutes later. A GPX file is deleted from the
  picker's copy folder (`cache/file_picker`) as soon as it has been read,
  whether or not it was a route; the rider's own file is never touched.
  Anything an earlier run left behind is cleared at the next start, and
  "Delete everything" clears both folders (`lib/app/device.dart`).
- On the server every table has row-level security, enabled and forced, and a
  test proving a second user is refused. See `supabase/README.md`.
- Settings has "Export my data" and "Delete everything" (server account
  first, then the phone). A running sync is stopped first so nothing it
  fetches is written back after the wipe, and if the answer to an earlier
  delete was lost, the server's "already deleted" (P0002) is taken as done.
  The built-in food list stays on the phone.
- The built-in food list on the phone always matches the app's bundled
  `assets/baon/builtin_foods.json`: a newer app corrects a built-in food
  even after a sync has delivered it, and a food dropped from the list is
  retired (gone from the library and the planner; plans that used it keep
  it).
- Weights are kept by the rider's own calendar day, and the 7-day average
  ends on that day: a weigh-in at 06:00 in Manila (still the day before in
  UTC) counts straight away.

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

### Release builds

Release builds are obfuscated, as the blueprint asks:

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols
```

R8 shrinks and renames the Java/Kotlin side (`android/app/build.gradle.kts`,
keep rules in `android/app/proguard-rules.pro`), and `--obfuscate` renames
the Dart side. Keep `build/symbols` with the build and out of the
repository: `flutter symbolize -i trace.txt -d build/symbols/app.android-arm64.symbols`
turns a release crash back into a readable stack trace. CI does this for
its release APK, checks that no Dart class name is readable in it, and
uploads the symbols as the `fuelcue-symbols` artifact.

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
  snooze/skip/return, catch-up, save and restore, the packing suggestion
  (154 tests).
- The app against a real in-memory database with fake hardware: onboarding,
  plan → brief → ride → cue → review → history, resume, settings, export,
  delete, Baon, sweat test, GPX import, forecast privacy, sync logic, cue
  wording, English/Tagalog parity, and a small-phone, large-text layout
  sweep in both languages, the GPS fix filter (missing speed, altitude or
  accuracy, gaps, a phone clock that is off), one live session per ride,
  resuming after a long gap (and a later short kill of the same ride
  still counted, with cues, intake and the end stored at real times),
  the catch-up card on voice, vibration and the
  notification, Settings changes mid-ride, the ride's foreground service
  started for every ride (GPS or timer) and stopped on finish, discard and
  detach, a ride ended and silenced before its data is removed mid-ride,
  End and review on Home always opening the review, Back never closing the
  app while a ride runs, a forged
  "notification opened" intent answering nothing, cue speech asking for
  audio focus, the notification channels named in the rider's language,
  a ride clock that counts minutes the phone slept through, the pre-ride
  check (location explained before it is asked for; switched off, refused
  for good and approximate each leading to the right Settings page;
  notifications; the battery explanation shown once), the ride saying why
  GPS is off, GPS asked for every 3 s with distance and slope still right,
  the battery estimate and its warning, and the screen kept on only when
  the rider chose it, signing in with an emailed code, the session kept out
  of SharedPreferences (in the plugins' in-memory test stores), and every
  server CHECK matched by the forms and by what sync sends: the fake server
  in `test/data/sync_service_test.dart` enforces each CHECK it reads from
  the migration. Also: a forecast dropped when the start or length
  changes, moved to the real start (or dropped, with a note) when a ride
  starts early or late, the forecast's location prompt remembered like the
  check's and always explained beside its button, the brief citing the sweat tests its rate came from and its
  schedule's times never running into their sentences, the 7-day weight average on the rider's own calendar day (a
  fixed clock at 06:00 in Manila), a re-opened review showing the stored
  answers, built-in foods corrected and retired by a newer app, the
  export's and the GPX picker's cache copies deleted, and a GPX file
  crafted to stall the parser (439 tests). Also: cue wording that
  says each food's portion (puto, dried mango, English plurals, Filipino
  names left as they are, grams as a number, Tagalog), the brief's packing
  list in food (packed, suggested, what more to bring, including when only
  a drink is packed) with no eat cue falling back to grams,
  a measured sweat rate shown with its test, GPX climbing rounded to 10 m,
  Back on onboarding's second step, the consent step asked again after its
  text changed (and its language toggle, both ways), the under-fueling flag and streak on the review, and the
  tank's wave only at a stop and on the review, never with animations off. Also: two accounts on one phone (nothing moves
  until the rider chooses; removing or adding the phone's data, but not
  adding it during a ride; an offline sign-out that still removes it; a sync that
  stops when the account changes under it), refused rows held back while
  the rest syncs, a restore that keeps the backed-up profile and rides'
  results, a page that arrives after "Delete everything" being dropped, and
  automatic backup on start and on return.
- The Postgres schema and its row-level security (493 assertions).

Not verified — needs a person with a phone, or a real project:

- Everything in `MainActivity.kt` and `RideService.kt`: the cached engine,
  the foreground service, its wake lock, Back sending the app to the
  background, GPS carrying on after the window is gone, the battery
  optimisation check and settings screen, and the battery level. The Dart
  side of each is tested against fakes; the Kotlin has only been compiled
  by CI.
- The real permission prompts, the Settings pages they lead to, and what
  geolocator reports for approximate location or location switched off
  mid-ride (the channel messages are tested, the phone's side is not).
- The battery estimate's figures, and the release build with R8 and
  obfuscation on a phone.
- Voice (text-to-speech) and music ducking under it, vibration, the
  notification's Done / Later / Skip buttons, and the catch-up card's own
  notification with its "All done" button.

On a phone, check at least this before a release:

1. Start a ride with location allowed and lock the phone: the first cue, a
   sip check at 15 minutes of riding (10 in danger heat), is spoken and
   vibrated on time. On a ride long enough to eat on, so is the first bite
   at 20 minutes (30 on a plan of 30 g an hour or less).
2. The same with location refused (the ride runs as a timer).
3. Back twice from the ride screen, then swipe FuelCue out of Recents: the
   "coaching your ride" notification stays and cues keep coming. Tap it:
   the ride screen is where it was, distance still counting.
4. Tap Done on a cue notification once, swipe the app from Recents, then
   end the ride: the ongoing notification disappears, and
   `adb shell dumpsys power | grep -i wake` shows no FuelCue or Geolocator
   wake lock.
5. With music playing in an earbud, a cue ducks the music.
6. Before the first ride, with location refused twice and notifications
   off: the check explains both; after the second refusal (or one tap of
   Allow once Android no longer shows the prompt) it offers Open Settings,
   which lands on FuelCue's page, and coming back shows the change. The
   next ride's check offers Open Settings straight away. On a phone with battery optimisation on,
   the battery button opens the optimisation list.
7. Mid-ride, switch location off in quick settings: within about 12 s the
   ride screen says location is off; switch it back on and GPS returns.
8. Note the battery level before and after a 2 to 3 hour ride with the
   screen off, and correct `lib/ride/battery_estimate.dart`.
9. Discard a ride and start the next one straight away, then check
   `adb logcat | grep -i startForeground` shows no "did not then call
   startForeground" crash and the new ride's notification is there.
- Battery use over a long ride, and behaviour on phones that kill background
  apps aggressively.
- Sign-in and sync against a live Supabase project, and the session in the
  real Keystore (flutter_secure_storage on a phone).
- The live Open-Meteo response (the parser is tested against the documented
  shape only).
- That share_plus and file_picker leave their copies where their sources
  say (`cache/share_plus`, `cache/file_picker/<random>/`) on a real phone:
  the clean-up is tested against those paths in a temporary folder.

## Decisions still open

These were chosen conservatively so the build could proceed; each is one
constant or one setting to change.

- **Resuming after a long gap.** A ride resumed within 30 minutes of the
  app last seeing it counts the gap as ridden at planned pace (the app was
  killed in a pocket); after that the gap is not counted
  (`RideSession.resumeBridgesAtMost`). A gap that is not counted is kept
  with the ride's snapshot, so cues, intake and the end time logged after
  it are still stored at their real times, and a later short kill on the
  same ride is still measured from when the app last saw it.
- **Cue confirmation.** A cue is assumed done after 3 minutes unless skipped
  (safer on the bike). "Tap to confirm" is available in Settings.
  Done on "Your bottles are empty. Stop and refill" counts as "I
  refilled": the bottle gauge fills up again. Done on "nearly out of
  water, refill at the next store" only says the rider heard it; the
  Refilled button (or the stop card's refill line) records the refill when
  it happens. A refill cue left alone is only a reminder and changes
  nothing.
- **Minimum age 18** (`Limits.minimumAge`).
- **Built-in food values** are approximate and need a nutritionist's review.
- **Name.** "FuelCue" has not had a Play Store or trademark check.
