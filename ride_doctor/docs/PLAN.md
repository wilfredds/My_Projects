# The daily plan: rules

This is the specification `lib/features/plan/domain/` implements. It was
merged on 2026-11-29 from two independent designs (a safety-first coach and a
race-performance coach), scored by three independent judges (safety and
evidence, implementability, value to the rider), and reconciled with the
verified research summarised in `SCIENCE.md`. Every rule is labelled:

- **[R: …]** research, with the `SCIENCE.md` entry that holds the source and
  how far it was checked;
- **[C]** a coaching convention — our own choice, never shown to the rider as
  science.

Nothing here is medical advice. The numbers are for beginners and need a
qualified coach's review before release (`SCIENCE.md`, open list).

## Principles

1. **The plan is computed, never stored.** `buildPlan(inputs)` is a pure
   function: same inputs, same plan. What is stored are the rider's own
   records and choices (rides, check-ins, settings, "move", "skip", "make it
   easier", clearances). ADR-0029.
2. **Start from what the rider does now.** The baseline is rides per week ×
   typical ride length, then logged rides. Hours available are only a
   ceiling. [R: 7.9 and "Plan structure" — start low, increase gradually.]
3. **Data only ever makes a day easier.** Check-ins, weather and load can
   lower or remove a session; nothing raises one. Each rule is a
   constraint, and the most restrictive value of each constraint wins, so
   the order rules run in cannot matter (tested as a property).
4. **Pain and warning signs outrank the plan, the race and the weather.**
5. **Every session has an effort target.** Heart rate and power appear only
   when the rider can measure them.

## 1. Inputs

| Input | Source | When missing |
|---|---|---|
| now | clock | — |
| profile: birth year, rides/week, typical ride minutes, hours/week, years riding, goal, HR/FTP numbers | Phase 1 | required |
| pedals | bike | flat |
| sensors | garage | none |
| readiness "yes" | Phase 1 screening | no |
| races, debriefs | Phase 2 | none |
| **plan settings** (new): riding days, long-ride day, usual time slot, indoor trainer, trainer room cooled, heat answer and its date, plan start | Plan setup sheet | days from rides/week (below); no slot; no trainer; heat answer "no"; start = first opened |
| **rides** (new): date, minutes, effort 0–10, kind, indoors | evening check-in or "log a ride" | none |
| **check-ins** (new): date, sleep, soreness, pain, pain changes movement, illness, warning signs | evening check-in; warning signs and "slept badly" at any time | unknown (never counted as fine) |
| **choices** (new): make today easier, skip, ride indoors, ride at my usual time, move (from → to) | Today | none |
| **clearances** (new): hard training, warning sign — each dated | the cards that ask for them | none |
| forecast + freshness | weather service | no forecast |

Default riding days by rides/week [C]: 0–2 → Wed, Sun; 3 → Tue, Thu, Sun;
4 → Tue, Thu, Sat, Sun; 5 → Tue, Wed, Thu, Sat, Sun; 6 → Tue–Sun; 7 → all.
Long-ride day: Sunday if a riding day, else Saturday, else the last riding
day; none with fewer than 3 riding days.

Time slots [C]: early morning 05:00–08:00, morning 08:00–11:00, midday
11:00–14:00, afternoon 14:00–17:00, evening 17:00–20:00.

**What a day can see.** The plan for day *t* uses rides and check-ins dated
before *t*, plus anything recorded on *t* itself (a warning sign, "slept
badly", "make today easier"). Days after tomorrow are marked provisional.

## 2. The week

Weeks run **Monday to Sunday** (`CalendarDay.weekStart`). The plan shows
today and the next 6 days, which can span two weeks; each week is worked out
on its own.

### 2.1 Baseline weekly minutes B [C]

- A **logged week** has at least one ride or check-in (as in `loadTrend`).
- A **reduced week** contains a race day or a taper day, or is a recovery
  week (2.4). Reduced weeks never feed the baseline.
- `L4(w)` = the median riding minutes of the most recent (up to) 4 logged,
  non-reduced weeks among the 6 before week *w*; defined when there are at
  least 2.
- `B(w)` = `min(L4(w), round5(1.10 × L4(w−1)))` when `L4(w)` is defined
  (with `L4(w−1)` replaced by the profile baseline when it is not);
  otherwise the **profile baseline** `ridesPerWeek × typicalRideMinutes`.
- Confidence: Rough from the profile; Estimated from logs.

So B falls at once to what was ridden, rises at most 10% a week, and one
odd week does not move the median. [C. The 10% figure is a convention: a
10%-rule programme did not reduce injuries in novice runners — SCIENCE.md,
plan structure.]

### 2.2 Rider level [C]

With W = B and Y = years riding, the first row that matches:
starter (W < 120 or Y < 0.25), beginner (W < 240 or Y < 1), developing
(W < 480 or Y < 2), experienced.

### 2.3 Quality sessions a week Q [C]

| Level | 1 day | 2 days | 3–4 days | 5–7 days |
|---|---|---|---|---|
| starter | 0 | 0 | 0 | 0 |
| beginner | 0 | 1 | 1 | 1 |
| developing | 0 | 1 | 1 | 2 |
| experienced | 0 | 1 | 2 | 2 |

Then: a second quality day needs at least 4 logged weeks; under 18 → at most
1; goal caps (section 5); recovery week → starters and beginners 0, others
Q − 1. "Mostly easy" follows [R: plan structure — competitive athletes do
about 75–80% of sessions easy; the cap for beginners is C].

### 2.4 Week kind and step [C]

`k` = whole weeks from the week the plan started.

| Kind | When | Dose step |
|---|---|---|
| settle-in | k < 2 | 0 |
| recovery | k ≥ 2 and (k − 2) mod 4 = 3 | 0 |
| normal | otherwise | (k − 2) mod 4 + 1, so 1, 2, 3 |

Beginners stop at step 1 for hard types and step 2 for tempo. Three building
weeks then one easier week is a convention [C; no trial of the pattern was
found].

### 2.5 Weekly target M [C]

`cap` = hours/week × 60.

| Kind | M |
|---|---|
| settle-in | min(B, cap) |
| normal | min(cap, 720, round5(1.10 × B)); min(B, cap) while a hold applies |
| recovery | round5(0.70 × B) |

**Holds (no growth):** B is from the profile; the big-week flag is on; 2+
rides in the last 7 days rated 2 or more above their kind's expected
maximum; any pain or illness, or 3+ poor nights, in the last 7 days; a
clearance under 7 days old; returning (below). `ridePainFree` grows by 1.05.

**Returning [C]:** the rider has logged before but nothing in the last 14
days → this week M = round5(0.70 × B), no quality, and a "welcome back,
easing in" note.

### 2.6 Long ride cap [C]

`longest` = max(typical ride minutes, longest ride in the last 28 days).
`longCap` = min(300, max(longest + 5, floor5(1.10 × longest)),
max(60, round5(0.40 × M))). [C, extrapolated from running: a single run over
10% longer than the longest of the previous 30 days was linked to overuse
injury — SCIENCE.md, plan structure. Not studied in cyclists.]

## 3. Weekly template [C]

Cyclic distance between weekdays: `min(|a−b|, 7−|a−b|)`.

1. **Long ride** on the long-ride day if there are 3+ riding days.
2. **Quality days**: choose Q riding days other than the long day, each at
   least 2 days from the long day and from each other; prefer the largest
   minimum distance, then the largest total distance, then the earliest
   weekday. If impossible, lower Q.
3. **Recovery spin** on any remaining day right after a key day, with 5+
   riding days.
4. **Skills day** (goal finishFirstRace or raceFaster, or any race on the
   calendar; level not starter; goal not ridePainFree): the remaining easy
   day not right after a key day that is farthest from the key days.
5. Other riding days easy; other days rest.
6. **Strength** on up to 2 rest days whose next day is not a key day
   (farthest apart, earliest first); other rest days **mobility**.
7. **Minutes**: share M by weight (long 1.5, buildEndurance 2.0; quality,
   skills, easy 1.0; recovery 0.5); fix days outside their type's bounds at
   the bound and re-share; round to 5; close the rounding gap 5 min at a
   time (easy and skills days first). The total never exceeds M. If M is
   too small for every riding day's minimum, the latest riding days become
   rest until it fits.

Bounds (minutes): recovery 20–45; easy 30–(starter 45, beginner 75,
developing 105, experienced 120); skills 40–75; tempo, threshold and hill
repeats 45–90; accelerations 45–75; long 60–longCap; sharpener 40–60;
openers 30–40.

## 4. Sessions [C unless marked]

Effort scale: Foster's modified CR-10 anchors [R: 7.9, partly checked;
licence for commercial use not yet checked]. Talk cues are ours.

| Type | Class | Purpose | Main set | Effort |
|---|---|---|---|---|
| rest | rest | Let the training sink in | strength or mobility | — |
| recoverySpin | recovery | Loosen the legs without adding fatigue | light gears 80–95 rpm | 1–2 |
| easyEndurance | easy | Build the engine everything else runs on | steady | 2–3 |
| longRide | easy | Endurance, and practise eating and drinking | steady; seated on climbs, easiest gear early | 2–3 (4 on climbs) |
| skills | easy | Make race skills automatic, alone, at low speed | 20–30 min drills (race type) + strides of 8 s at 6–7, seated | 2–3 |
| tempo | moderate | Raise the speed you can hold | reps at 4–5, 5 min easy between | 4–5 |
| threshold | hard | Time-trial and breakaway pace | reps at 6, half the rep easy (≥3 min) | 6 |
| hillRepeats | hard | Climbing power | seated reps uphill at 7, ≥70 rpm, recover down | 7 |
| raceAccelerations | hard | The jump out of every corner | 15 s at 8 from 15–20 km/h, seated, 45 s easy | 8 |
| sharpener | hard | Keep the legs sharp as the week shortens | race-type set | 6–8 |
| openers | easy | Wake the legs for race day | 3 × 30 s at 7, 2 × 10 s at 8 seated | 2–3, efforts 7–8 |
| race | hard | The race | Phase 2 race-day timeline | — |

Doses by step (rest between reps):

| Type | 0 | 1 | 2 | 3 |
|---|---|---|---|---|
| tempo (5 min) | 2 × 10 min | 2 × 12 | 2 × 15 | 2 × 20 |
| threshold (half, ≥3 min) | 3 × 6 min | 3 × 8 | 3 × 10 | 2 × 15 |
| hillRepeats (as long as the rep) | 4 × 3 min | 5 × 3 | 5 × 4 | 6 × 4 |
| raceAccelerations (45 s; 5 min between sets) | 1 × 6 | 1 × 8 | 2 × 6 | 2 × 8 |
| strides in skills | 4 × 8 s | 6 × 8 s | 6 × 8 s | 6 × 8 s |

Every ride: warm-up (10–20 min easy), main set, easy riding to fill, 5–10
min cool-down. Planned efforts never exceed 8 except the race. **Flat
pedals: every effort seated.**

**Targets.** Effort always. Heart rate only with a heart-rate strap or watch,
never for efforts under 2 minutes, and age-based zones (Rough) are only a
guide — effort wins. Power only with a power meter **and** an FTP. Mapping
[C]: effort 1–2 → HR Z1 / L1; 2–3 → Z2 / L2; 4–5 → Z3 / L3; 6 → Z4 / L4;
7 → Z5 / L5.

**Quality type.** Settle-in weeks and beginners: tempo. Otherwise a rotation
from the latest debrief (climbs → hill repeats; accelerations or sprint →
accelerations; pacing → threshold), default hill repeats then threshold; the
week number picks the entry. Time-trial race on the calendar: threshold.
Goals override (section 5). Readiness hold: tempo, capped at effort 4.

**Notes** (the card shows at most 2, ranked: safety, heat, fuel and drink,
the rest; all are in the Why sheet):

| Note | When | Label |
|---|---|---|
| heat warning signs | outdoors at extreme caution or hotter; every race | R: heat illness |
| drink | 60 min or more, or heat caution or hotter: drink to thirst only on short, cool, easy rides; otherwise to a plan; never gain weight | R: 7.11 |
| electrolytes | 60 min or more at extreme caution or hotter, or 120 min or more | R: 7.11 |
| fuel | from `carbohydrateDuringRide` (60 min or more); "riding easy? stay near the low end"; "never try new food on race day" | R: 7.12 |
| UV | UV index (rounded) 3 or more: protect skin; 8 or more: extra protection | R: weather |
| wet roads | rain possible or likely | C |
| cramps | the latest debrief had cramps; long and hard sessions: easier gears on climbs, pacing, endurance, fuel — cramps are "mainly due to premature muscle fatigue" | R: 7.11 (IOC) |
| indoor heat | every indoor session: fan, open windows, coolest room | C |

## 5. Goals [C]

| Goal | Quality | Long ride | Growth |
|---|---|---|---|
| finishFirstRace | rotation; pacing note "finish first, then race" | 1.5 | 1.10 |
| raceFaster | rotation | 1.5 | 1.10 |
| ridePainFree | none until 10 check-ins in 14 days with no pain, then 1, tempo | 1.5, cap ×1.10 | 1.05 |
| buildEndurance | at most 1: tempo (developing and up alternate with threshold) | weight 2.0 | 1.10 |
| generalFitness | at most 1, tempo; aims at 150+ min/week and 2 strength days [R: WHO] | 1.5 | 1.10 |

## 6. Races

The **target race** is the earliest race on or after today. The taper length
comes from the notice (`taperDaysFor`, ADR-0028).

- **Taper volume** [R: 7.13 for the 41–60% cut over 2 weeks with intensity
  kept; the per-day split is C]: with a 14-day taper, days race−14…−8 ×0.65
  and race−7…−1 ×0.45; with a 7-day taper (or a race added under 14 days
  out) race−7…−1 ×0.55. Quality reps are halved (at least 2) in the first
  taper week.
- **Final 7 days** [C]: openers on race−1 if a riding day, else race−2; the
  other of race−1/race−2 is rest with mobility. A sharpener on the latest
  riding day in race−5…−3 that is 3+ days after any earlier race. Every other
  riding day easy; the long ride easy, at most 60 min. No strength from
  race−4.
- **Race day**: the race session only (Phase 2 timeline, checklist, tactics).
- **After** [C]: race+1 recovery spin of at most 30 min on a riding day,
  otherwise rest, no strength; race+2 easy, at most 60 min; no quality before
  race+3 (race under 90 min) or race+4 (90 min or more). Expected duration:
  the race's own, else distance ÷ an assumed speed (crit 30 km/h, road 27,
  TT 30, gravel 20, MTB 12; Rough), else 60 min.
- Races count as key days and toward Q. Where race rules overlap, the
  stricter wins. Two races under 7 days apart get a note.
- **Race-day advice** (the race is never removed; the card adds): warning
  sign → "Do not race. Seek medical care."; pain stop or severe pain → advise
  not racing; whole-body illness → "Don't race with a fever"; extreme danger
  at the start → advise not starting; danger → race only if used to this
  heat; thunder → follow the organiser and get indoors.
- Race-type content: criterium — accelerations lead, cornering skills;
  time trial — threshold, position practice; road race — hills and
  threshold, fuelling on long rides; gravel — tempo, threshold, loose
  surfaces; MTB XC — hills and accelerations, looking ahead.

## 7. Daily adjustments

### 7.1 Check-in rules [C unless marked]

| Rule | Trigger | Effect |
|---|---|---|
| Medical stop | any warning sign, **severe pain**, or debrief dizziness | from that day (today included) until a warning-sign clearance dated on or after it: no session, no exercise text, only "Stop and seek medical care". After the clearance, 3 days with no quality. [Spec non-negotiable.] |
| Pain stop | moderate pain that changes how the rider walks or pedals | no riding, no routine, until a later check-in shows no or mild pain and normal movement: "Please get it checked by a doctor or physiotherapist." |
| Pain yesterday | moderate pain (movement normal) | next day recovery at most, 30 min, "only if pedalling doesn't hurt"; the day after, no quality; mobility only, skip anything that hurts |
| Pain yesterday | mild pain | next day no quality, at most 60 min, no strides; "stop if it gets worse" |
| Pain recurring | pain on 3 of the last 4 check-ins | no quality until 2 pain-free check-ins in a row |
| Ill | whole-body illness (fever, body aches, chest cough, vomiting) | rest, no exercise, until a check-in says well |
| Return | first "well" after illness on day Y | Y+1 recovery at most, 30 min; Y+2 easy at most, 60 min; no quality before Y+3 |
| Cold | mild, above the neck | next day no quality, at most 60 min |
| Readiness hold | readiness "yes" without a hard-training clearance | every day: effort at most 4, no strides or sprints; quality becomes tempo |
| Poor sleep | the night before (morning tap or that day's check-in) | quality becomes easy at 75% (at most 60 min); long ride 80%; no strides |
| Two poor nights | before today and before yesterday | recovery at most, 45 min |
| Very sore | soreness "a lot" | next day recovery at most, 45 min, mobility instead of strength; the day after, no quality |
| Harder than planned | a ride rated 2+ above its kind's expected maximum, or 9+ (not a race) | next day no quality |
| Hard yesterday | a ride yesterday rated 6+, or kind hard or race | no quality today (spacing) |
| Quality done | quality rides this week already reach Q | no more quality this week (sharpener and race excepted) |

Expected maximum effort by ride kind [C]: recovery 2, easy 3, skills 4, long
5, tempo 5, hard 7, race / group / other 10.

### 7.2 The big week

When `loadTrend` is comparable and `bigWeek` (above 1.5×; SCIENCE.md 7.9):
a notice — "Bigger week than usual … if your legs feel heavy or you are
sleeping badly, make your next ride easy" — and no growth. It removes
tomorrow's quality only together with poor sleep, soreness "a lot" or a ride
harder than planned. Never "injury risk".

### 7.3 Heat (PAGASA category of the chosen window)

**Window** [C]: candidates every 30 minutes within daylight, not already
started, long enough for the session (`daylightWindows`). With a usual slot,
the best window inside it is taken first; if it has a storm or reaches the
session's threshold (extreme caution for quality and long rides, danger for
the rest), all daylight is searched, and a strictly cooler (or storm-free)
window becomes the suggestion, marked "earlier/later than usual". The rider
can choose "ride at my usual time"; that window's category then applies.

| Category | Quality | Long | Easy, skills, recovery |
|---|---|---|---|
| not hazardous, caution | as planned | as planned | as planned |
| extreme caution | one rep fewer (min 2), +60 s rest | at most 120 min | at most 90 min |
| danger [spec] | not outdoors: indoors in a cooled room, or outdoor easy ≤ 45 min | as quality | at most 45 min |
| extreme danger [spec] | no outdoor riding: indoors in a cooled room, else rest | as quality | as quality |

- An **indoor session in a room that is not cooled follows the outdoor
  category** [C].
- **Not acclimatised** (heat answer "no", or the answer is over 30 days
  old): at extreme caution, quality becomes easy (at most 60 min) and the
  long ride at most 90 min, with a "your body takes 1–2 weeks to adapt" note
  [R: heat acclimatisation, the 1–2 weeks; the trim is C].
- The PAGASA category is never relabelled.

### 7.4 Rain and storms

- **Storm** in every daylight window: no outdoor riding (indoors if there is
  a trainer, otherwise rest). A storm-free window is preferred whenever one
  exists.
- **Rain likely** in the chosen window: no strides, drills or accelerations
  outdoors; quality goes indoors if there is a trainer, otherwise becomes
  easy; the long ride at most 90 min.
- **Rain possible or likely**: wet-roads note.

### 7.5 No or old forecast

- **Stale** (1–12 h): used, window confidence Rough, "not up to date".
- **None** (no town, no consent, expired, or beyond the forecast): no window;
  outdoor quality and long rides are advised before 10:00 [C: the hottest
  hours in the tropics]; confidence Rough; a prompt to choose a town or
  refresh.

### 7.6 Rider choices

- **Make today easier**: one step down — quality or long → easy at 75%;
  easy or skills → recovery (at most 45); recovery → rest.
- **Skip**: rest. Never made up later.
- **Ride indoors**: needs a trainer.
- **Move** (rider-confirmed only): when weather or poor sleep lowered
  today's quality session or long ride, the earliest later day in the same
  week that is a riding day with an easy session, keeps key days 2 apart,
  is not within 2 days of a race, and has a forecast window at extreme
  caution or cooler without likely rain, is offered. Accepting swaps the two
  days; every rebuild re-checks it and ignores it, saying why, if it no
  longer holds. At most one move a week. Missed sessions are never
  rescheduled.

### 7.7 Combining

Each rule gives a constraint (highest class, most minutes, outdoors allowed,
strides allowed, highest effort, routine). The day is the planned session
clamped by the most restrictive value of each. Clamping: to easy →
`easyEndurance` (a long ride stays long, capped); to recovery →
`recoverySpin` (20–45 min); to rest → rest with what the routine allows;
medical stop → the medical card only.

**Headline order** (only the first is shown on the card; all are in the Why
sheet): medical stop, pain stop, illness, pain limits, readiness, race
structure, weather no-go, big week with another sign, sleep, soreness,
effort and spacing, heat and rain trims, missing forecast, week kind.

## 8. Strength and mobility [C]

Strength (about 20 min; stop each set with 2–3 good reps left): chair squat
2–3 × 8–12; glute bridge 2–3 × 10–15; split squat with a hand on a wall
2 × 6–10 each leg; calf raise 2 × 12–15; forearm plank (on the knees to
start) 2–3 × 20–40 s; side plank 2 × 15–30 s each side; bird-dog 2 × 6–8 each
side; dead bug 2 × 6–8 each side; incline push-up 2 × 6–12. Skip any
exercise that hurts.

Mobility (about 10 min; gentle, never into pain): hip-flexor stretch, towel
hamstring stretch, standing quad stretch, calf stretch, cat–cow, open book,
doorway chest stretch, chin tucks.

Honest copy: "Studies showing strength work makes cyclists faster used heavy
lifting in trained riders. This bodyweight routine is a safe start; adults
are advised to do muscle-strengthening work at least twice a week" [R: WHO;
strength for cyclists]. "Stretching is for comfort and range of movement;
it has not been shown to prevent injury" [R: ACSM].

Moderate pain, soreness "a lot", race−4…−1 → mobility only. Pain stop,
illness, medical stop, race day → none.

## 9. Never

1. Any training or exercise text on a medical-stop day.
2. Riding after a pain stop until a later check-in clears it.
3. A quality session the day after any pain, within 2 days of moderate pain,
   or while pain recurs.
4. Anything but rest during a whole-body illness.
5. Effort above 4 under the readiness hold; planned efforts above 8; standing
   efforts on flat pedals.
6. Two key days on consecutive dates (except two races the rider entered).
7. More quality sessions than Q in a week.
8. Raising a session because of check-ins, weather or load.
9. Volume from hours available; growth over 10% a week; more than 720 min a
   week of growth.
10. Outdoor riding in an extreme-danger window or a thunderstorm; outdoor
    quality or a long ride in a danger window; indoor riding in an uncooled
    room above what the outdoor category allows.
11. Moving or making up a session without the rider's tap.
12. Weight-loss, calorie or body-image content.
13. Symptom, pain or illness words in a notification.
14. A convention presented as research, or a number without its label and
    confidence.

## 10. Deferred

Field tests and benchmark sessions; race simulation and VO2 sessions; the UV
and acclimatisation "+1 category" steps; wind-gust rules and flood copy
(thresholds unverified); exercise exclusions by body area (with the Phase 4
body map); per-day time caps; notification action buttons; race priorities
and training races; persisting sweat tests; the CR-10 licence question
(before release).
