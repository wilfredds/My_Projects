# Ride Doctor — working notes

A Flutter app (Android first, with a browser preview) that is a personal
cycling coach: it knows the
rider and bike, calculates personal numbers with their sources, prepares
beginners for a first race, plans each day, and diagnoses problems
(symptom → cause → one fix → re-test).

**`PROMPT.md` is the product spec and the working agreement. Read it first.**
This file is the short operational version; where they disagree, `PROMPT.md`
wins unless `docs/DECISIONS.md` records a deliberate change.

## Status

| Phase | State |
|---|---|
| 0 — Foundation | Done. |
| 1 — Profile, consents, calculation engine | Built, green in CI. Not yet seen on a real phone. |
| 2 — Race prep | **Built.** Add a race, countdown mode, race-day timeline, checklist, skills library, debrief, history. |
| 3 — Daily plan, notifications, weather | **Built and reviewed.** Plan engine (docs/PLAN.md), check-ins, rides, weather with Open-Meteo, Android reminders. Five independent reviews, 48 findings, fixed (ADR-0030). Walked through in a real browser (web preview). Reminders not yet seen on a device. |
| 4 — Diagnosis engine | Not started. Next. |
| 5–7 | Not started. |

Not yet verified by anyone: the app on a real device (only tests and CI
builds), and the "onboarding in two minutes" target. Several science sources
are still unverified, the readiness questions need medical review and the
skills library needs a coach's review — `docs/SCIENCE.md` ends with the list.

## How we work (PROMPT.md section 0)

- One phase at a time. At the end of a phase: summarise, show how to run and
  test it, and list known gaps. On 2026-11-23 the owner asked for work to
  continue through the phases without waiting for a "go" each time; still
  finish, verify and report one phase before starting the next.
- The owner is learning. Explain the *why* of each important decision in 2–4
  sentences — in chat and in code comments where the why is not obvious.
- Log every architectural decision in `docs/DECISIONS.md`.
- Document every formula and threshold in `docs/SCIENCE.md` with its source.
  **Never invent a citation.** Unsure → say so and mark it `TODO(verify)`.
- Small Conventional Commits (`feat:`, `fix:`, `test:`, `docs:`, `chore:`).

## Commands

Run from `ride_doctor/`.

```bash
flutter pub get                      # also generates lib/l10n/generated/
dart run build_runner build          # generates *.g.dart (required before analyze/test/run)
dart run build_runner watch          # ...or keep regenerating while you edit

flutter run                          # on a connected Android device/emulator
dart format lib test tool
flutter analyze                      # must report "No issues found!"
flutter test                         # all tests
flutter test --coverage && dart run tool/check_coverage.dart   # coverage gate
flutter build apk --debug

# Render the screens to PNG (test/screenshots/goldens/, git-ignored) to look
# at the UI without a phone:
flutter test test/screenshots --dart-define=SCREENSHOTS=true --update-goldens

# Web preview (in-memory, nothing is saved - ADR-0025):
./tool/fetch_web_sqlite.sh                    # once: downloads web/sqlite3.wasm
flutter run -d chrome                         # or:
flutter build web --no-web-resources-cdn      # output in build/web
```

Generated code (`*.g.dart`, `lib/l10n/generated/`) is **not committed**
(ADR-0004). A fresh clone needs the first two commands before anything else
works.

### Remote/cloud sessions

No Flutter SDK is preinstalled there. Install the pinned one (about 1.5 GB,
a couple of minutes), then use the commands above:

```bash
source tool/setup_remote_flutter.sh
```

There is no Android SDK or emulator in that environment: `flutter analyze` and
`flutter test` work, `flutter run` and `flutter build apk` do not. The Android
build is proven by the `build-android` CI job, which also uploads a debug APK.
Anything that needs a real phone (notifications, sensors, timing a real
onboarding) must be verified by the owner — say so instead of claiming it.

## CI

`.github/workflows/ride-doctor-ci.yml` (repo root), on every push that touches
`ride_doctor/`: format check → analyze → test → coverage thresholds; a secret
scan; an Android debug build; a web preview build. A phase is not done until
it is green.

`.github/workflows/deploy-ride-doctor-web.yml` publishes the web preview to
GitHub Pages at `/ride-doctor/` (the owner approved this on 2026-11-24). It is
public. This environment cannot reach the Pages site, so a deploy can be
confirmed here only by the workflow run and the contents of `gh-pages`.

## Architecture rules

Feature-first clean architecture (PROMPT.md section 5).

```
lib/
  app/        bootstrap, router, startup screens, theme, shared widgets
  core/
    science/  PURE DART formulas, constants, sources
    units/    PURE DART unit conversion and number formatting
    database/ encrypted drift database, key storage; storage/ picks the
              phone or web-preview implementation at compile time
    app/      clock and id providers
    rules/    PURE DART diagnosis rule engine (Phase 4)
  features/<feature>/{data, domain, presentation}
              onboarding, profile, calculators, race_prep, settings, today,
              plan, weather, reminders, dev
  l10n/       app_en.arb (template), app_fil.arb
test/         mirrors lib/
tool/         check_coverage.dart, setup_remote_flutter.sh,
              fetch_web_sqlite.sh
web/          the web preview's page shell; flutter_bootstrap.js keeps
              fallback fonts from being fetched from Google
docs/         DECISIONS.md, SCIENCE.md, PRIVACY.md, PLAN.md (the plan's
              rules, each labelled research or coaching convention)
```

1. **`domain/`, `core/science/` and `core/rules/` never import Flutter**, a UI
   package, Riverpod or go_router. Enforced by
   `test/architecture/layer_boundaries_test.dart`.
2. Every calculation returns its value **plus** a confidence
   (`Measured` / `Estimated` / `Rough`) and an explanation (inputs, formula
   name, source key). No bare numbers reach the UI.
3. Every external dependency (database, weather, sensors, clock) sits behind an
   interface provided by Riverpod, so tests can replace it.
4. Dependencies are added in the phase that first uses them (ADR-0003).
5. The rule engine makes diagnoses. An LLM, if ever added, only rephrases.
6. The rider-profile stream is the app's state machine: loading → starting
   screen, error → startup-error screen, no profile → onboarding, profile →
   the app. The rule is the pure function `redirectFor` in `app_router.dart`.
7. Everything is stored and calculated in metric. Conversion happens only at
   the edges, through `DisplayUnits`.
8. Changing a table (ADR-0023): edit `tables.dart`, bump `schemaVersion`, add
   an `if (from < n)` step in `app_database.dart`, then
   `dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/`
   and `dart run drift_dev schema generate drift_schemas/ test/generated_migrations/`,
   and extend `test/core/database/migration_test.dart`. Never edit a released
   schema in place.

## Conventions

- **Material widgets come from `package:material_ui/material_ui.dart`**, not
  the deprecated `package:flutter/material.dart` (ADR-0002). In tests this
  means `tester.pageBack()` does not work — tap `find.byType(BackButton)`.
- **Dart 3.14 constructor syntax:** the lints require `const new({super.key});`
  instead of repeating the class name. `dart fix --apply` converts for you.
- **No hard-coded user-facing strings.** Add the key to `app_en.arb` (with an
  `@description`) *and* `app_fil.arb`; `test/l10n/arb_parity_test.dart` fails
  otherwise. Use `context.l10n.someKey`. Only exception: labels in
  `features/dev/` that describe the design system itself.
- Lints: `very_good_analysis`. Relax a rule only in `analysis_options.yaml`
  with a written reason.
- Accessibility is tested, not hoped for: 48 dp tap targets, labelled controls,
  no overflow at 200% text on a 320×568 screen, WCAG AA text contrast for every
  theme (`test/app/app_test.dart`, `test/app/theme/contrast_test.dart`).
  Colour is never the only signal — pair it with an icon and a label.
- Use `test/helpers/tap_targets.dart`, not `androidTapTargetGuideline`: the
  built-in matcher skips controls touching a screen edge, which is most of ours.
- **A screen with a `Form` uses `ScrollingColumn`, never `ListView`** — a lazy
  list drops off-screen fields, which then skip validation (ADR-0018). Use
  `LabelValue` for "label ... value" lines; a `Row` overflows at large text.
- A new formula needs, in the same change: the function returning
  `Explained<T>`, its `Formula` value, title/how/limits strings in both ARB
  files, an entry in `sources.dart` with an honest `SourceStatus`, an entry in
  `docs/SCIENCE.md`, and tests against independently worked values.
- Widget tests start the whole app with `pumpApp` (in-memory database, fixed
  clock) and assert on what is in the database, not only on what is on screen.
  Large numbers are rich text: find them with `findRichText: true`.
- In widget tests, take the app down before closing its database (pumpApp
  does). Closing it under a still-mounted app hangs the run when a test fails.
- **Never use an ICU plural to mean "exactly one"** (`=1{...}`). Filipino's
  "one" category covers 1, 2, 3, 5, 7... Choose exact cases in Dart
  (ADR-0021).
- **Above form fields, show things with `InlineError` or `Visibility`, never
  `if`.** Inserting a sibling rebuilds the fields below and wipes their
  validation messages (ADR-0022).
- A "Saved" snack bar covers the bottom of the screen for four seconds. The
  test helpers `tapText`/`tapButton` wait it out; a bare `tester.tap` after a
  save may land on it instead.
- Run `dart fix --apply` then `dart format lib test tool` before analysing.
- **After editing an ARB file, run `flutter gen-l10n`.** `flutter test` does
  not regenerate the strings, and a stale class fails with confusing errors.
- **Dates are `CalendarDay`, times of day `ClockTime`** (`core/time/`), never
  bare `DateTime` arithmetic: a day plus `Duration(days: 1)` is not always
  the next day.
- **The plan is a pure function** (`buildPlan`, ADR-0029). Every rule may only
  lower a day; property tests in `test/features/plan/plan_builder_test.dart`
  enforce it. A new rule needs a scenario test there, and its wording a
  label (research, coaching rule or safety rule) in `plan_text.dart`.
- **Three rules the Phase 3 review left behind (ADR-0030):**
  1. A week's *layout* (which days ride, how many are hard, the minutes)
     never depends on what a check-in **says**, only on whether records
     exist. A rule that reads an answer lowers a day in place. The weather's
     limits are computed for the ride as planned, before check-ins.
  2. Warning signs and severe pain are **add-only** within a day and are
     ordered in time against clearances (`DailyCheckIn.savedOver`,
     `warningAt`, `Clearance.at`). Never write a check-in row except through
     `PlanRepository.saveCheckIn`, `reportWarningSigns` or `markPoorSleep`.
  3. A read and a write that must agree share a transaction in the
     repository. Screens do not read a row from provider state and write it
     back.
- Adding a column to an existing table: the migration step is guarded so it
  skips phones that get the table from an earlier `createTable` in the same
  upgrade (`if (from == 3)` for schema 4). Migration tests upgrade every old
  version to the current one.
- Widget tests never reach the network or the notification plugin:
  `pumpApp` installs a failing `MockClient` and a `FakeReminderScheduler`.
  Pass `httpClient:`, `reminders:` or `now:` to script them. Today is a long
  lazy list: use `revealText` before checking something low on it.

## Never do

From PROMPT.md sections 3 and 10. These are hard rules.

- Never commit secrets, keys or `.env` files. No service-role key in the app.
- Never log personal or health data, and never send it to analytics or crash
  reporting.
- Never store health, body or location data unencrypted, or before the matching
  consent is recorded.
- Never send data off the device without explicit opt-in. Photos and video for
  the fit check stay on the phone.
- Never give medical diagnoses. Red-flag symptoms (chest pain or pressure,
  fainting, unusual breathlessness, palpitations, confusion in heat, sudden
  severe joint pain, swelling) always route to "stop and seek medical care" —
  never to bike-fit advice.
- Never build weight-loss, calorie-restriction or body-image features.
- Never present an unverified formula, threshold or source as fact.
- Never build on the Strava API.
- Never call the network over plain HTTP, or trust an API response unvalidated.
- Never claim something works on a device when it was only run in tests.
- Never put symptom, pain or illness words in a notification (ADR-0027).
  That, not "private" visibility, is what keeps a lock screen safe.
- Never let a later answer remove a warning sign or severe pain, and never
  lift a stop except by the rider's "a medical professional has checked me".
- Never use Open-Meteo's free API commercially (ADR-0026).

## Owner context (PROMPT.md section 13, answered 2026-11-20 and 2026-11-23)

- New app, package `com.ridedoctor.app`. Stack in section 4 confirmed, with
  the owner leaving package-level choices to us.
- Palette: **A, Hi-Vis** (ADR-0006).
- Intent: **future startup** → Open-Meteo's free tier (non-commercial) cannot
  be the shipping weather source without a licence review (ADR-0007).
- Phases 0–6 free and on-device; LLM budget decided at Phase 7.
- English + Filipino from the start. The owner reviews Filipino wording,
  especially safety and medical text. Not yet reviewed.
- **The owner's phone is an iPhone.** They cannot install the Android APK.
  They look at the app through the web preview (ADR-0025). A real iOS build
  needs a Mac and an Apple developer account, which they have not said they
  have.
- Sensors: none yet (planning to buy) → design for phone-only, `Estimated` and
  `Rough` confidence paths first.
- Riding time available: stated as about 20 h/week. That is a ceiling, not a
  prescription — a beginner's plan must start from current load, not from 20 h.
- The owner's first race is done: 10th of 10. A good first real input for the
  Phase 2 debrief.
- Reference bike (also `testBike` in `test/helpers/pump_app.dart`): road bike,
  frame size 48; chainrings 34/50; cassette 11-34 (exact cogs and speed count
  not confirmed); tyre 700×25C (ETRTO 25-622); crank 160 mm; flat pedals;
  saddle height 30 in (762 mm), which the owner confirmed is measured from the
  bottom bracket. That is high for a size-48 frame; the app will show how it
  compares once the owner enters an inseam. Bike brand still unclear.
