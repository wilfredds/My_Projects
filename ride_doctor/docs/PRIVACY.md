# Ride Doctor — privacy policy (draft)

> **Draft, not legal advice.** Written in plain language so it can be checked
> against what the app really does. Before any public release it needs review
> against the Philippine Data Privacy Act of 2012 (RA 10173) and, for users
> elsewhere, GDPR-style requirements. Last updated for Phase 3.

## What the app does today (Phase 3)

This section is rewritten at the end of every phase to match the shipped code.

**What is stored, and only on your phone**
- Your profile: name or nickname, birth year, height, weight, riding habits
  and goal; and, only if you add them, sex, inseam, heart-rate numbers and FTP.
- Your answers to the seven readiness questions, and when you answered.
- Your bike: type, tyre size, measurements and gears. Which sensors you own.
- Your choices on this page's permissions, each with its date and the version
  of the text you saw. Withdrawing adds a record; history is not rewritten.
- Your races and debriefs (as in Phase 2).
- **Your rides** (date, minutes, how hard the ride felt, what kind of ride)
  and **your daily check-ins** (sleep, muscle soreness, pain, being unwell,
  and any warning signs). This is health information, covered by the same
  consent as your profile.
- Your plan choices: riding days, usual time, indoor trainer, the heat
  question, and per-day choices such as "make today easier" or "skip".
  The plan itself is not stored; it is worked out each time from these.
  (The words of the coming week's reminders are the one exception: see
  Reminders.)
- Dated records of "a medical professional has checked me" and "I'm cleared
  for hard training", when you tap them.
- **Your town**, only while you allow the location consent: its name and its
  position rounded to about 11 km, and the last forecast fetched for it.
  Withdrawing the consent, "Stop using my town" and "Delete everything"
  delete both. A forecast still on its way when you do is thrown away when
  it arrives, and is not asked for again.
- Reminder settings: which reminders are on and at what time.
- App settings: theme, language, units.

**How it is protected**
- All of it is in one database encrypted on the device. The key is generated
  on first launch and kept in Android's secure keystore. The only thing kept
  outside it is the text of reminders waiting to be shown (see Reminders).
- The app is excluded from Android backup and device-to-device transfer.
- Nothing is written until you finish setup and agree to health data being
  stored. If you do not agree, nothing is saved.

**What leaves the phone**
- **Only weather requests, and only after you allow "Use my town for
  weather".** The name you type to search for your town, and then your
  town's rounded position, go over HTTPS to **Open-Meteo**, a weather
  service, together with your phone's IP address (as with any internet
  request). Open-Meteo says it keeps server logs that may contain the
  coordinates for up to 90 days and shares them with no third party. Nothing
  else is sent: not your profile, rides, check-ins or plan.
- No account, no analytics, no crash reporting.

**Reminders**
- If you switch one on, Android asks for permission to show notifications.
  Reminders are scheduled on the phone; nothing is sent anywhere.
- To show them later, Android's notification system holds the words of the
  reminders already planned — up to a week of "Today: <session>, <minutes>"
  and "Best time <from> to <to> (<heat category>)" — in the app's private
  storage, **outside the encrypted database**, until each one shows or is
  cancelled. Switching reminders off, withdrawing the consent or "Delete
  everything" cancels them. They are not part of Export.
- They never mention pain, illness or other health details. On a day the
  plan has stopped, the reminder only says that your plan is ready.
- What a locked phone shows follows **the phone's own lock-screen setting**:
  with "hide sensitive content" on, Android shows only that a reminder
  arrived; otherwise it shows the words. (From Android's documentation; not
  yet checked on a device.)

**Android permissions the app asks for or declares**
- Internet (for the weather), notifications (asked only when you switch a
  reminder on), and starting after a restart (so reminders come back after
  the phone reboots). No location, camera, microphone or contacts.

**Your rights, in the app (Settings → Privacy and your data)**
- **Export:** shows everything stored as JSON text, with a copy button. Note
  that anything copied to the clipboard can be read by other apps until it is
  replaced.
- **Delete everything:** removes every record and returns the app to its
  first-run state. Deleted content is overwritten, not just unlinked.
- **Withdraw:** location and reminder consent can be switched off any time.
  Health-data consent is withdrawn by deleting everything, since the app
  cannot keep a profile without it.

**The web preview** is a way to look at the app in a browser. It keeps what
you type in that browser tab's memory only: nothing is saved on the device,
and reloading or closing the page erases it. If you allow "Use my town for
weather" there, the browser sends the same weather requests to Open-Meteo
as the phone app would; nothing else is sent anywhere. The page itself is
loaded from wherever it is hosted, like any website, so the host sees an
ordinary page request but none of what you enter. Reminders do not work in
the preview. Characters the built-in font lacks (most emoji, some scripts)
show as empty boxes there: the alternative is fetching fonts from Google's
servers, which the preview is set up not to do.

**Known gaps**
- The health-data consent now names what Phase 3 stores under it (rides and
  daily check-ins). It was widened before the app had been installed on any
  device, so nobody agreed to the narrower text. Once the app is released,
  widening it again needs a new version **and** a screen that asks existing
  riders again; that screen does not exist yet.
- Requests are never redirected: the app treats a redirect as an error, so
  what you allowed to be sent to Open-Meteo is not passed on elsewhere.

**If the encryption key is lost** (for example the phone's secure storage is
reset), the data cannot be recovered by anyone. The app will say so and offer
to start over.

## What we are building toward

These are commitments the later phases are designed around. Each becomes a
statement of fact here only once it is built and tested.

**Your data stays on your phone by default.** Profile, health readiness
answers, bike details, rides and symptom reports will be stored in an encrypted
database on the device. Nothing leaves it unless you turn on an optional
feature that needs to, and that feature says exactly what is sent.

**We ask separately, and you can change your mind.** Health data, location and
notifications each get their own consent, recorded with the date and the
version of the text you agreed to. Each can be withdrawn in Settings.

**We ask only for what a feature needs, when it needs it.** Onboarding asks for
the essentials. Everything else is requested at the moment a feature uses it,
with a short "why we ask".

**You can take your data or delete it.** Settings will offer an export of
everything as a JSON file, and a delete-everything action covering the device
and, if you ever enabled sync, the cloud copy.

**Health data is treated as sensitive.** It will not appear in logs or crash
reports and will not be sent to analytics or advertising services.

**Photos and video for the fit check stay on the phone** and are analysed
there, unless you explicitly choose otherwise.

**Location** is a town you choose, never GPS. If a later version offers GPS,
it will ask separately.

**Weight** is used only for physics (climbing) and fuelling. The app has no
weight-loss, calorie-restriction or body-image features.

## Not a medical device

Ride Doctor is an educational tool. It does not diagnose, treat or prevent any
condition. If you have chest pain or pressure, fainting, unusual shortness of
breath, palpitations, confusion in the heat, sudden severe joint pain or
swelling: stop and seek medical care.

## Open items before release

- Name the personal information controller and a contact for privacy requests.
- Decide the age policy (minimum age, parental consent). The app currently
  accepts ages 13 to 100 as a placeholder.
- Have a medical professional review the readiness questions and the
  red-flag wording.
- Replace clipboard export with a save-to-file flow.
- Name every third party that receives any data, and why (today: Open-Meteo,
  for weather only). Before a commercial release the weather provider may
  change (ADR-0026), and this page with it.
- State retention periods.
- Legal review.
