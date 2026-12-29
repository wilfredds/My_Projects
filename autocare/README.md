# AutoCare

An information management system for **HI-OCTEN CAR CARE SERVICES**.

It replaces the shop's paper notebook. The owner taps through seven short
screens to record a finished job; the running total is calculated for him and
can never be typed by hand. Every job can be printed or downloaded as a PDF
receipt. A job half-typed survives the phone's Back button, a refresh, a dropped
signal and a login that ran out.

It is not tied to HI-OCTEN. Each shop gets its own install and its own
database, sets itself up on first visit, and carries its own name, logo, colour
and TIN — see **[INSTALL-NEW-SHOP.md](INSTALL-NEW-SHOP.md)** for installing it
at another talyer or car-care shop.

---

## Table of contents

1. [What it does](#what-it-does)
2. [Requirements](#requirements)
3. [Local setup](#local-setup)
4. [Logging in](#logging-in)
5. [Deploying to Vercel + Neon](#deploying-to-vercel--neon)
6. [How the money maths works](#how-the-money-maths-works)
7. [Nothing typed is lost](#nothing-typed-is-lost)
8. [Finding people](#finding-people)
9. [Service reminders (Babalikan)](#service-reminders-babalikan)
10. [On the phone's home screen](#on-the-phones-home-screen)
11. [Security](#security)
12. [Languages](#languages)
13. [Tests](#tests)
14. [Project layout](#project-layout)

---

## What it does

| Screen | Who | What it is for |
| --- | --- | --- |
| **Home** | everyone | Today's jobs and the money received today and this month, the unpaid total, last 10 jobs, and one very large **Record New Job** button. |
| **Record New Job** | everyone | The seven-step wizard. One decision per screen. Also takes the odometer reading and sets when the car is due back. |
| **Jobs** | everyone | Find any job by name, plate or phone number, or filter by status and date; open one to print or download its receipt. |
| **Babalikan** (Due Back) | everyone | Cars due back for their next service, with Call and Text buttons that use the phone's own dialler and messaging app. |
| **Singilin** (To Collect) | everyone | Customers who still owe money, oldest debt first, with Call / Text and **Tumanggap ng bayad** (receive a payment) on each job. |
| **Customers / Vehicles** | everyone | Add and edit people and their vehicles; see a customer's full history. |
| **Services** | admin edits, staff views | The catalog of repeatable services, their usual prices, and how often each one comes back. |
| **Reports** | admin | Daily and monthly income, expenses and what was left, most-used spare parts, top customers, CSV/JSON backup. |
| **Gastos** (Expenses) | everyone records; admin sees all | Money that left the shop — parts, supplies, wages, bills — in three taps. Staff see only what they recorded today. |
| **Pagsasara ng araw** (Daily closing) | admin | One day's money on one sheet: the total, the **cash that should be in the drawer** (cash received less cash expenses), GCash, who received what, the day's expenses and every payment in order. An ordinary day prints on one page. |
| **Users** | admin | Create staff accounts, turn them on and off, change passwords, unlock accounts. |
| **Settings** | admin | The shop's logo and colour, the details and TIN printed on receipts, and your own language. |
| **Activity Log** | admin | Every login and every change anyone made, day by day and in words: which job, how much, by whom. |

### Not built in v1 (by design)

Public customer sign-up, online payments, sending SMS or email from the server,
inventory stock levels, payroll and multi-branch support are **not**
implemented. (Gastos records that wages were paid; it does not compute them.)
(Reminders are texted from the shop's own phone — see
[Service reminders](#service-reminders-babalikan).) The database schema leaves room
for all of them — see the notes at the top of `prisma/schema.prisma`.

---

## Requirements

- **Node.js 20 or newer** (`node --version`)
- **PostgreSQL** — either Docker, or a free [Neon](https://neon.tech) database

---

## Local setup

### 1. Install

```bash
cd autocare
npm install
```

### 2. Start a database

**Option A — Docker (easiest):**

```bash
docker compose up -d
```

This starts PostgreSQL 16 on `localhost:5432` with user/password/database all
set to `autocare`.

**Option B — Neon (no Docker needed):** create a free project at
[neon.tech](https://neon.tech) and copy its connection string.

### 3. Configure

```bash
cp .env.example .env
```

Open `.env` and set two values:

- `DATABASE_URL` — the first line of `.env.example` already matches the Docker
  option above. For Neon, paste your connection string instead.
- `AUTH_SECRET` — generate one with:

  ```bash
  openssl rand -base64 32
  ```

### 4. Create the tables and demo data

```bash
npx prisma migrate dev
npm run seed
```

The seed prints the two admin usernames and their temporary passwords **once**.
Write them down.

### 5. Run it

```bash
npm run dev
```

Open <http://localhost:3000>.

### All five commands together

```bash
npm install && npx prisma migrate dev && npm run seed && npm run dev
```

---

## Logging in

The seed creates the two owner accounts:

| Name | Username | Temporary password |
| --- | --- | --- |
| RAUL V. SANTOS | `raul` | `HiOcten#2026raul` |
| Francis Wilfred Antiporda | `france` | `HiOcten#2026france` |

Both are **ADMIN**. Both are also flagged `mustChangePassword`, so the first
login goes straight to **My Account** and no other page opens until a private
password has been set. The passwords above are printed in this README, which is
exactly why that flag exists — treat them as public.

To seed different passwords instead, set them before running the seed:

```bash
SEED_RAUL_PASSWORD='...' SEED_FRANCE_PASSWORD='...' npm run seed
```

So a first login runs: **Rules of Use** (tick the box — the app will not go
further until you do) → **My Account** (choose your own password) → dashboard.
Changing a password signs out every *other* phone or computer; the browser
doing the changing stays signed in.

Afterwards, anyone can change their own password at any time under
**My Account**, which asks for the current password first — so someone who
finds an unlocked phone cannot lock the real owner out of the account. An admin
can still reset someone else's password under **Users**, and that reset both
signs the other person out everywhere and forces them to pick a new password on
their next login.

---

## Deploying to Vercel + Neon

This is how HI-OCTEN's own copy is deployed, with its seeded owner accounts.
**For any other shop, follow [INSTALL-NEW-SHOP.md](INSTALL-NEW-SHOP.md)
instead** — it seeds nothing and uses the first-run setup page.

Follow these in order. It takes about fifteen minutes.

### Step 1 — Create the database on Neon

1. Go to <https://neon.tech> and sign up (the free tier is enough).
2. Click **New Project**. Name it `autocare`. Pick the region closest to the
   Philippines (Singapore is usually the best choice).
3. When it finishes, Neon shows a **Connection string**. Copy it:

   ```
   postgresql://user:password@ep-xxxx.ap-southeast-1.aws.neon.tech/neondb?sslmode=require
   ```

   Neon has two for every database: a direct one, and a pooled one with
   `-pooler` in the host. Either will do. The app runs on the one you paste, and
   the build uses the direct one for migrations by itself (see
   [If a later deploy needs a schema change](#if-a-later-deploy-needs-a-schema-change)).

4. Keep this tab open — you need that string in Step 3.

### Step 2 — Put the code on GitHub

If it is not there already:

```bash
git add .
git commit -m "AutoCare"
git push
```

### Step 3 — Create the Vercel project

1. Go to <https://vercel.com> and sign in with GitHub.
2. Click **Add New → Project** and pick this repository.
3. **Important:** set **Root Directory** to `autocare` (this repo holds more
   than one project). Click **Edit** next to Root Directory and choose it.
4. Framework Preset should already say **Next.js**. Leave the build settings
   alone.
5. Open **Environment Variables** and add these two:

   | Name | Value |
   | --- | --- |
   | `DATABASE_URL` | the connection string from Step 1 |
   | `AUTH_SECRET` | run `openssl rand -base64 32` and paste the result |

   Optionally also add `SHOP_TIMEZONE` = `Asia/Manila`.

6. Click **Deploy** and wait for it to finish.

### Step 4 — Create the tables on Neon

The production deploy creates the tables itself (`npm run build:vercel` runs
`prisma migrate deploy` first), but it creates no accounts. Option B adds them
to those tables. Option A is only for a database that is still completely
empty — for example one you set up before deploying — because it creates the
tables as well and fails if they already exist.

**Option A — paste one file into Neon (no local setup needed).**

1. In Neon, open your project and click **SQL Editor**.
2. Open [`prisma/bootstrap.sql`](prisma/bootstrap.sql), copy the whole file,
   paste it in, and press **Run**.

That creates the schema, the two owner accounts, the service catalog and two
sample jobs in one go. It also records the migration as applied, so a later
`npx prisma migrate deploy` correctly reports "No pending migrations".

**Option B — from your own computer** (needs Node and a clone of this repo):

```bash
cd autocare
npm install
DATABASE_URL="<your Neon connection string>" npx prisma migrate deploy
DATABASE_URL="<your Neon connection string>" npm run seed
```

Write down the passwords the seed prints. (`migrate deploy` is harmless if the
deploy already applied everything — it reports "No pending migrations".)

Either way, verify it worked by running this in the Neon SQL Editor — it should
return two users and two jobs:

```sql
SELECT (SELECT count(*) FROM "User") AS users,
       (SELECT count(*) FROM "Job")  AS jobs;
```

### Step 5 — Log in

Open the URL Vercel gave you and log in as `raul` or `france`. The app walks
you through it: **Rules of Use** (tick the box), then **My Account**, which
will not let you reach any other page until you have replaced the temporary
password with one of your own. Do this for *both* owner accounts — the starting
passwords are printed in this README and should be treated as public.

### Step 6 (optional) — Your own domain

In Vercel: **Project → Settings → Domains → Add**, then follow the instructions
for your domain registrar.

### If a later deploy needs a schema change

Migrations apply themselves on Vercel. `vercel.json` points the Build Command
at `npm run build:vercel`, which runs `scripts/vercel-build.ts`. For a
production deploy that means:

1. check the settings (`scripts/install-settings.ts`). A missing `DATABASE_URL`
   or `AUTH_SECRET`, or an address pasted with something around it, stops the
   build and is explained at the end of its log;
2. `prisma migrate deploy`, over the database's direct address;
3. `prisma generate` and `next build`. A preview does only this step.

So the flow for a schema change is: edit `prisma/schema.prisma`, run
`npx prisma migrate dev` locally to create the migration, commit it, push, and
merge. The **production** deploy applies it to Neon before it builds.

Things worth knowing about that:

- **Only production migrates.** Preview and production share one
  `DATABASE_URL`, so without the `VERCEL_ENV` guard every preview build would
  reach into the live database — meaning an unreviewed branch could alter
  production data before anyone merged it. That is not hypothetical: the first
  build after this script was added was a *preview*, and it applied a pending
  migration to the production database. The guard is why that cannot happen
  again.
- **The cost of that guard:** a preview of a branch carrying a new migration
  runs against the old schema, so it will error at runtime. Merge it to test
  it. Acceptable here because previews are barely used; if that changes, give
  previews their own Neon branch and set `DATABASE_URL` per environment
  instead.
- **Migrate runs first on purpose.** If it fails, the build fails and the old
  deployment keeps serving. That is the outcome you want — a build that
  succeeded while the migration failed would put code live against a schema it
  cannot read, which takes the site down rather than degrading it. Verified:
  pointing `DATABASE_URL` at an unreachable host exits 1 without ever reaching
  `next build`.
- **`npm run build` is unchanged** and still just `prisma generate && next
  build`. Local and CI builds do not touch anybody's database; only the Vercel
  production path migrates.
- **Migrations never go through Neon's pooler.** Prisma holds a lock on one
  connection while it migrates. A pooler (Neon's is PgBouncer) keeps that
  connection, lock and all, after Prisma has gone. Reproduced with a real
  PgBouncer: a new shop's first deploy worked; the next one, made while the app
  was in use, got another connection and gave up waiting for the lock after ten
  seconds; and from then on the direct address was blocked too, until the
  pooler let go. So the build takes `-pooler` out of the host before it
  migrates. It needs no second variable (`DIRECT_URL`) that somebody has to
  remember. The app itself is fine on the pooler: the database checks and the
  browser suite pass with everything behind PgBouncer in transaction mode.
- **The app runs in Singapore** (`regions` in `vercel.json`), next to the
  database. Vercel's own default is Washington, D.C., and every page makes
  several queries.

---

## How the money maths works

All of it lives in one file: **`lib/calc.ts`**. The browser imports it to show
the live total, and the server imports the *same* function to compute what it
stores. They cannot disagree.

```
subtotal = laborCharge + expenses + sum(part.quantity x part.unitPrice) + sum(service.price)
total    = subtotal - discount
balance  = total - amountPaid
status   = PAID if balance <= 0 ; UNPAID if amountPaid == 0 ; otherwise PARTIAL
```

Two rules are enforced rather than merely intended:

- **The total is never an input.** In the UI it is rendered text
  (`components/wizard/total-bar.tsx`), never a form field.
- **The server never trusts the client.** `jobSchema` in `lib/validation.ts`
  does not even *accept* `subtotal`, `total`, `balance` or `status` — a client
  that posts them has them silently dropped, and `saveJobAction` recomputes
  everything from the line items before writing. There is a test for this
  (`tests/job-integrity.test.ts`).

Arithmetic is done in whole centavos, so adding ten ₱0.07 lines gives exactly
₱0.70.

**Reading what was typed is part of the maths.** `parseAmount` in `lib/calc.ts`
is the only thing that turns typed text into money, on the screen and on the
server: `1,450.50`, `₱ 1 450.50` and `1450,50` are all ₱1,450.50, and `12abc`
is refused rather than read as 12. There used to be two readers. The one on the
screen took a comma to mean "not a number", so the total read out to the
customer was short while the record saved behind it was right.

**Nobody can pay more than the job costs.** If ₱1,000 is handed over for a ₱850
job, the wizard shows the change (*Sukli: ₱150.00*) and asks for the ₱850 to be
recorded. Recording the ₱1,000 used to be allowed, and the ₱150 given back was
then counted as income and expected in the drawer. Jobs saved that way before
are still there, and say so on their page. They owe nothing: `sumOwed` leaves
them out of what is owed, so that one customer's extra ₱4,150 does not hide
₱2,670.50 of other people's utang, and their receipt says *Sobrang bayad*
instead of a minus.

### When money counts: the payment ledger

`amountPaid` says how much a job has been paid; the `Payment` table says
*when*. Every peso is one row — paid with the job (`WITH_JOB`), collected
later with **Tumanggap ng bayad** (`COLLECTED`), or changed by editing the job
(`ADJUSTMENT`, possibly negative) — dated on the shop's calendar day it
arrived. The rule, kept inside every transaction that writes either table, is

```
sum(Payment.amount for a job) == Job.amountPaid
```

and `tests/payments-db.test.ts` checks it after every kind of write.

- **Income is money received, on the day it arrived.** "Pera ngayong araw",
  the monthly chart and the reports' "Perang natanggap" sum payments by
  `receivedOn`, so utang collected today is today's money even if the job was
  last month's. Payments of a job in the Trash do not count. "Kabuuang
  siningil" (billed) and the parts and customer lists still follow the job's
  date — sales by job date, collections by payment date.
- **"Today" is the shop's day** (`SHOP_TIMEZONE`, default Asia/Manila), for
  the dashboard and the reports' default range. A server in UTC would
  otherwise still be on yesterday until 8 a.m.
- **A new job is dated the shop's day.** The wizard is handed `shopToday()`
  by the server (`emptyDraft(today)`); it used to read the device's clock, so
  a phone or browser on another timezone dated the job a day off for part of
  every day. `e2e/11-shop-day.spec.ts` records a job from a browser that is on
  a different calendar date and checks the job's date.
- **Times of day are the shop's too.** `formatDateTime` and `formatTime` in
  `lib/utils.ts` always format in `SHOP_TIMEZONE`. The server runs in UTC, so
  without it every time on a job, a payment or the activity log read eight
  hours early. (`formatDate` is for calendar dates and takes no timezone, on
  purpose.)
- **Pagsasara ng araw** (`/reports/day`, owner only) is the ledger read for one
  shop day: `dayClosing` in `lib/payments.ts` lists every payment received
  that day, and the pure `summarizePayments` adds them up in centavos — in
  all, by method, and by the account that took the money. The Cash line is
  what the drawer should hold from the day's takings. "Old debts collected"
  goes by the job's date, not the payment's kind, so a balance settled later
  the same afternoon is not called an old debt. Corrections are netted in.
  Its total is, by construction, the same figure as "Pera ngayong araw". The
  drawer line is cash received less the day's cash expenses (see Gastos,
  below). It shows what was *recorded*; it does not know about a starting
  float or change left in the drawer.
- **Gastos — money that left the shop** (`/expenses`, `lib/expenses.ts`). A
  `ShopExpense` row is one outgoing on a shop calendar day: an amount, one of
  six kinds, and where the money came from (`CASH` means out of the drawer).
  It has nothing to do with `Job.expenses`, an extra charge billed to a
  customer, and it never touches a job's totals. Three things read it: the
  Gastos page, the daily closing (cash expenses come off the drawer) and the
  reports (all expenses come off income: "Natira").
  - *Who sees what.* Everyone can record one. The owner sees every expense of
    any day; staff see only what they themselves recorded today — wages are
    in there.
  - *Which day.* Today, unless the owner moves the page to an earlier day;
    never a future one (`resolveExpenseDay`).
  - *Removing.* A soft delete, asked first and undoable from the toast. The
    owner can remove anything; staff only their own, on the day it is for
    (`canRemoveExpense`, decided from the database row, not the page).
  - The database itself refuses an amount of zero or less (a CHECK
    constraint), and removed rows are left out of every total.
- **A save happens once, however often it is sent.** When the signal drops, the
  phone cannot know whether the server got the job, so people tap **I-save**
  again. Each new job, payment and expense carries an id the phone made up
  (`lib/request-id.ts`, a unique column in the database); the same id again
  gives back what the first one made, and writes nothing.
- **An old edit screen cannot undo a payment.** The edit page sends back the
  job's `updatedAt` as it was when the page was opened. If the job has changed
  since — usually because a payment was taken on another phone — nothing is
  saved and the person is asked to reload (`updateJob` in `lib/save-job.ts`).
  Without that, the old amount paid went back in and the payment just taken
  was cancelled by a "correction" nobody had made.
- **A later payment can never exceed what is owed**, and two people taking the
  same payment at once cannot both succeed: `receivePayment` in
  `lib/payments.ts` locks the job's row (`SELECT … FOR UPDATE`) and recomputes
  the totals from the line items with `lib/calc.ts`. The test that fires two
  payments at once fails without the lock.
- **Existing data was carried over** by the migration that added the table:
  every job with money paid got one `WITH_JOB` payment for that amount on the
  job's own date, so past totals did not move.

---

## Nothing typed is lost

A job is typed in between customers, on a phone, in a shop with bad signal. The
wizard (`components/wizard/`) is built for being interrupted:

- **Each step is an entry in the browser's history** (`?step=parts`), so the
  phone's own Back button goes back one step. It used to leave the page and
  take the whole job with it.
- **The unfinished job is kept on the phone** (`saved-draft.ts`, in
  `localStorage`, per account, for a day) and picked up again the next time the
  wizard is opened, with a notice and a way to start over. The edit screen does
  the same, unless the job has changed in the meantime.
- **A failed save keeps the screen.** Every form calls its server action through
  `callAction` (`lib/call-action.ts`), which turns "no signal", "logged out" and
  "the app was updated" into an answer the form can show. Unhandled, React
  replaces the page with an error screen. `useFailure` (`lib/use-failure.ts`)
  says it in words, with the way out as a button: *Mag-log in* comes back to the
  same step.
- **What is wrong is said on its own step**, next to the field, when Next is
  pressed (`findProblems` in `draft.ts`). The same rules run again on the
  server; `tests/wizard-draft.test.ts` tries 2,420 combinations of input and
  checks that the two agree on what may be saved, and on the total.

What is kept is what was typed, on that device only, and it is removed as soon
as the job is saved.

## Finding people

One set of rules (`lib/search.ts`): words in any order, no need for the ñ or
accents, plates with or without the space, phone numbers with 0 or +63. They
exist once more as SQL for the list pages (`lib/search-queries.ts`), and
`tests/search-db.test.ts` asks both the same few hundred questions and expects
the same answers. A customer who is found on one screen and not on another gets
recorded twice.

Before a second customer is saved under the same name, or a second car under the
same plate, the form asks. It does not refuse: there are two Juan dela Cruzes,
and cars are sold.

---

## Service reminders (Babalikan)

Repeat customers keep a talyer going, and a change-oil customer who is not
reminded often goes elsewhere. So a job can carry the date — and the km — at
which the car is due back:

- **The catalog knows how often each service repeats.** Change oil: 3 months
  or 5,000 km. Tune-up, alignment, brakes: 6 months or 10,000 km. Aircon: 6
  months. The owner can change these on the Services page.
- **The wizard fills it in.** The vehicle step asks for the odometer reading
  (optional). The review step shows the next visit worked out from the
  shortest interval among the services done, and one tap changes it (1, 3, 6
  or 12 months, or none). `lib/reminders.ts` holds the rules as pure functions,
  so the browser and the server agree; dates are calendar dates, months are
  added on the calendar (30 November + 3 months = 28 February).
- **The receipt prints it** in a dashed box, like the change-oil sticker on a
  windshield.
- **The Babalikan page lists who is due**: overdue first, then anyone due in
  the next two weeks. Call and Text are `tel:` and `sms:` links, so the call
  or message goes from the shop's own phone and number — no SMS service, no
  cost, and the text is already written. **Tapos na** takes a car off the
  list, with an undo in the toast.
- **A car drops off the list by itself when it comes back for the service**:
  the new change oil sets a new date, and that replaces the old reminder. A
  visit that sets no date — a carwash — leaves the reminder standing, so a
  carwash never cancels a change-oil reminder. Moving the newer job to the
  Trash brings the old reminder back. This rule is one parameterised SQL
  query in `lib/reminder-queries.ts`, shared by the list and the dashboard
  count.
- "Today" is the shop's date (`SHOP_TIMEZONE`, default Asia/Manila), not the
  server's — a server in UTC would otherwise still be on yesterday until
  8 a.m. Manila time.

The migration that added this also filled in the intervals for the common
service names already in an existing catalog (Oil Change, Tune-up, …), so the
feature works at an existing shop without anyone configuring it first.

---

## On the phone's home screen

AutoCare installs to a phone like an app — **Add to Home screen** in Chrome
or Safari — and what lands there is the shop's own: its name under the icon,
and its logo (or its initials on the shop's colour) as the icon.

- `app/manifest.ts` serves `/manifest.webmanifest`, built from the shop's
  settings by `lib/app-install.ts`: name, a short name that fits under an
  icon, `display: standalone`, and long-press shortcuts to Record a Job,
  Singilin and Babalikan.
- `app/icons/[file]/route.tsx` draws the icons (192, 512, a maskable 512 and a
  180 for iOS) with `next/og`. A logo is fitted on white, never cropped; the
  maskable one keeps everything inside the safe middle.
- The icon addresses carry `?v=<hash of name, colour and logo>`, so they are
  cached for a week and a new logo still reaches an already-installed app.
- Both are public: a phone fetches them without the user's cookies. They show
  only what the login page already shows.
- **My Account** has an *Ilagay sa Home screen* card: one button where the
  browser offers an install prompt, the two taps to do it by hand elsewhere.
- There is deliberately **no service worker and no offline mode**. This app
  shows money, and a cached page with yesterday's balance would be worse than
  one that says it cannot connect. Chrome no longer requires a service worker
  to install; the e2e suite asks Chromium directly and gets no installability
  errors.

---

## Security

| Control | Where |
| --- | --- |
| bcrypt password hashing, cost 12 | `lib/password.ts` |
| Password policy: 8+ chars, upper, lower, number, symbol | `lib/validation.ts` (server) + `components/forms/password-fields.tsx` (live checklist) |
| Lockout after 5 failed logins, for 15 minutes | `lib/auth-logic.ts` |
| Rate limit on the login route | `lib/rate-limit.ts` |
| JWT sessions in httpOnly + secure + sameSite cookies, 30-minute idle timeout | `auth.config.ts` |
| RBAC in middleware **and** re-checked server-side | `middleware.ts`, `lib/rbac.ts`, `lib/session.ts` |
| Zod validation on every mutation | `lib/validation.ts` |
| Audit logging | `lib/audit.ts` |
| Static security headers (HSTS, frame, isolation) | `next.config.mjs` |
| Nonce-based Content-Security-Policy, built per request | `lib/security-headers.ts` + `middleware.ts` |
| Immediate session revocation (`tokenVersion`) | `prisma/schema.prisma`, `lib/session.ts` |
| Logging out revokes that sign-in for good (`RevokedSession`) | `auth.config.ts`, `app/actions/sign-out.ts`, `lib/session.ts` |
| First-run setup, open only to an empty database holding a setup code | `lib/setup.ts`, `app/(auth)/setup/` |
| Forced password change on first login | `mustChangePassword`, `middleware.ts`, `app/(app)/account/` |
| Self-service password change | `app/(app)/account/` |
| Recoverable delete (Trash) instead of destroying records | `lib/jobs.ts`, `app/(app)/trash/` |
| Acceptable Use Policy, acknowledged on first login | `app/policy/` |

A few things worth knowing:

- **The middleware is a convenience, not the boundary.** It sends people
  somewhere sensible instead of rendering a page they cannot use. The real
  control is `requireUser` / `requireAdmin` / `requireCapability` in
  `lib/session.ts`, called inside every server action and route handler,
  because a request can always be aimed straight at an endpoint.
- **A session is re-checked against the database on every request.** The JWT
  alone is not trusted. `getSessionUser()` re-reads the `User` row and refuses
  the request if the account has been disabled, locked, or had its password
  reset since the token was minted — that last one via a `tokenVersion` counter
  the token carries a copy of. Cost: one indexed primary-key lookup. Benefit:
  turning an account off logs it out *now* rather than up to 30 minutes later.
- **The CSP carries a per-request nonce and does not contain
  `script-src 'unsafe-inline'`.** That directive is the one that makes a CSP
  stop being an XSS defence, and a static header cannot avoid it because
  Next.js needs to boot its own inline scripts. So the policy is generated in
  middleware with a fresh 128-bit nonce, which Next.js stamps onto its script
  tags; nothing else can execute. It is set in exactly one place, because two
  CSP headers make the browser enforce the intersection of both — a confusing
  way to break a page.
- **Deleting a job hides it; it does not destroy it.** Jobs are the shop's
  financial record, so `deleteJobAction` sets `deletedAt` and `deletedById`.
  The job leaves every list, total and report immediately, and an admin can
  restore it from **Trash**. Permanently erasing it is a separate, confirmed
  action on that page — the only irreversible one in the system.
- **A session cannot be handed new claims.** A browser may ask for its token to
  be refreshed, and what it sends along is ignored: the claims are read again
  from the account, and only for a sign-in that is still good
  (`refreshedClaims` in `lib/session-user.ts`). Taking the browser's word for
  them would let a session cut off by a password reset give itself the new
  `tokenVersion` and carry on.
- **The middleware lets server actions answer for themselves.** A redirect to
  the login page is something a form cannot read, so an expired login used to
  lose what was typed. The action says "log in again" instead. That makes the
  check inside each action the only one, so `tests/requests.test.ts` reads
  every action and fails if one has none.
- **After logging in, only a page of this app is opened.** `?next=` is checked
  by `safeNextPath` (`lib/safe-path.ts`); `/\evil.example` looks like a local
  path and is not one.
- **CSRF** is handled by Next.js Server Actions, which verify the `Origin`
  header against the `Host` header on every call. If you put the app behind a
  proxy or a second domain, list it in `ALLOWED_ORIGINS`.
- **The login rate limiter is per server instance** (an in-memory map). On
  Vercel several instances may serve traffic, so it is a cheap first line of
  defence, not a hard global cap. The durable control is the per-account
  lockout, which lives in Postgres and is therefore shared. To make the IP
  limit global too, swap `hit()` in `lib/rate-limit.ts` for a Redis `INCR` —
  the signature is designed to stay the same.
  The per-IP count is cleared by a successful login, so a shop where everyone
  signs in from one Wi-Fi is not locked out by its own normal day — only
  failures accumulate.
- **Logging out is final.** Each sign-in carries its own id (`sid`) inside the
  JWT. Logging out records that id in `RevokedSession`, which every request
  checks, so even a cookie that a request still in flight writes back after
  logout is refused. Only that device is signed out; the user's other phones
  stay signed in. A refused cookie is sent to `/api/session/end`, which deletes
  it and goes to the login page — without that, a revoked cookie would bounce
  between the login page and the app forever.
- **First-run setup cannot be reused.** `/setup` creates the first owner
  account, and only while the database has no users at all; it checks that
  inside a transaction holding a Postgres advisory lock, so two people
  submitting at once cannot both succeed. It also needs `SETUP_CODE` (8+
  characters) from the server's environment, so whoever finds a fresh install
  first cannot claim it. Once an account exists the page is a 404.
- **Passwords are never logged.** There is a test asserting no audit row ever
  contains one.
- `bcryptjs` is used rather than the native `bcrypt` binding: it is the same
  algorithm and hash format, and it deploys to Vercel's serverless runtime
  without a native build step.

---

## Languages

Filipino is the default; English, Spanish, Japanese, Korean and Chinese ship
alongside it. All six catalogs are complete — `tests/messages.test.ts` checks
that they have the same keys, that each message takes the same values in every
language, and that every key the code asks for exists — and no UI text is
hardcoded. The PDF receipt is printed in Filipino, English or Spanish; the PDF
font has no Chinese, Japanese or Korean characters, so those three get an
English PDF (the on-screen and printed receipt stay in the reader's language).

### Adding another language

1. Copy `messages/en.json` to `messages/<code>.json` and translate it.
2. Add one entry to the `locales` array in `i18n/locales.ts`.

That is the whole procedure. Any key you have not translated yet falls back to
English automatically (`i18n/request.ts` deep-merges over the English base), so
a partly finished file is safe to ship.

The language is stored in a cookie and, for signed-in users, on their `User`
record, so it follows them to a new device. URLs stay clean — there is no
`/fil/...` prefix.

---

## Tests

```bash
npm test         # money, dates, search, messages, the wizard's rules… — no database needed
npm run test:db  # saving, payments, access control, setup, search… — needs DATABASE_URL
npm run test:all
npm run typecheck
npm run build && npm run test:e2e   # the whole app in a real browser
```

207 checks in 25 files, all against real code:

| File | What it proves |
| --- | --- |
| `tests/calc.test.ts` (12) | `lib/calc.ts`: rounding, the status rule, float drift, negative input, and that a job once paid for too much is not taken off what others owe |
| `tests/branding.test.ts` (6) | accent names, the initials shown without a logo, and the logo checks (real PNG, size, dimensions) |
| `tests/job-integrity.test.ts` (9) | the client cannot dictate a total — the server recomputes it; a list with too many rows is refused before any of them is read |
| `tests/security.test.ts` (11) | the real lockout, audit and hashing code, against a live database |
| `tests/access-control.test.ts` (20) | session revocation (including per-device logout), that a session cut off cannot refresh itself back to life, soft delete and restore, the capability map |
| `tests/setup.test.ts` (10) | first-run setup on a throwaway empty database: the code, the one-owner rule, two at once, starter services |
| `tests/reminders.test.ts` (11) | the next-visit rules: calendar months, shortest interval, the shop's "today", call/text links, server-side validation; times shown on the shop's clock |
| `tests/reminders-db.test.ts` (9) | the Babalikan list against a real database: due and coming up, a carwash in between, the car coming back, Trash, "Tapos na" and undo |
| `tests/collections.test.ts` (5) | Singilin's grouping (per customer, oldest first, centavo sums), days waiting, income by month |
| `tests/app-install.test.ts` (4) | the home-screen name, the icon version, the manifest, and which icon files exist |
| `tests/closing.test.ts` (7) | the day's closing sums: cash kept apart from GCash, centavos, who received it (by account, not name), corrections netted, old debt by the job's date |
| `tests/expenses.test.ts` (7) | Gastos: the sums (cash apart, by kind, centavos), who may remove what, which day it is recorded for, what the form may send |
| `tests/expenses-db.test.ts` (11) | Gastos against a real database: what staff are shown, removal and undo, two removals at once, the same expense sent twice, the CHECK on the amount, the drawer after cash expenses |
| `tests/payments-db.test.ts` (12) | the payment ledger: new job, edits, later payments, never more than owed, two at once, the same payment sent twice, taking one back, Trash, income by day, the day's closing |
| `tests/typed-money.test.ts` (13) | what people type: amounts with commas and peso signs, dates, quantities, blank fields; formulas and phone numbers in the Excel export |
| `tests/hostile-input.test.ts` (1) | every field of every form answers a very long value at once, so one request cannot tie up the server |
| `tests/wizard-draft.test.ts` (11) | 2,420 combinations of what can be typed are either stopped with a reason or saved with the total shown; the unfinished job kept on the phone |
| `tests/save-job-db.test.ts` (13) | saving against a real database: the same save five times at once, an edit against a payment, an edit screen opened before one, refusals that leave nothing behind |
| `tests/search.test.ts` (8), `tests/search-db.test.ts` (5) | the search rules, and that the pages (SQL) and the wizard (JavaScript) find the same people; duplicate names and plates |
| `tests/requests.test.ts` (4) | every server action checks who is asking; what a lost signal, a new version and a crash each say; where a login may lead |
| `tests/messages.test.ts` (3) | six languages with the same keys and values, and every key the code uses |
| `tests/receipt-pdf.test.ts` (3) | an ordinary job's PDF is one page, with everything filled in; an overpaid one never says the customer owes a minus |
| `tests/audit-details.test.ts` (4) | the activity log in words: every action the app records, in six languages, with no code, id or message key left in |
| `tests/install.test.ts` (8) | a new shop's settings: what is missing or pasted wrong stops the build and is named, without repeating a password; migrations take the direct address |

### End-to-end tests

`e2e/` holds 69 Playwright tests that use the built app the way the shop does
— on a phone-sized screen in Filipino, plus a desktop pass — and fail on any
browser error or blocked script. They cover logging in, lockout and logout; a
job recorded through every wizard step, its receipt, PDF, edit, partial
payment, delete and restore from Trash; customers and vehicles; services, staff
accounts and a new staff member's first day; settings, logo and colour;
reports and exports; the activity log; a brand-new install set up from
`/setup`; and service reminders, from the odometer reading to the Babalikan
list's Call, Text and Done; and collecting utang on Singilin, from a part
payment to paid in full, with the money showing in today's income; and
installing to a phone — the manifest and icons, Chromium's own installability
check, and that two shops' installs are two different apps; and the daily
closing — money taken by GCash and cash landing in the right lines at the
shop's time of day, moving between days, the printed sheet, and staff turned
away; and Gastos — an expense recorded, coming off the drawer in the closing
and off income in the reports, removed and brought back, recorded for an
earlier day, and staff seeing only their own; and a job recorded on a device
set to another timezone still being dated the shop's day.

The last four files are the ways a real day goes wrong: amounts with commas and
a bill bigger than the total; the phone's Back button, a refresh, no signal, an
answer that never came back, a login that ran out; two phones on one job; the
same customer or plate recorded twice; and a receipt that takes two sheets of
short bond (`page.pdf()`, with the pages counted), or that prints a minus for a
job recorded before overpaying was refused.

`npm run test:e2e` first runs `e2e/prepare.ts`, which adds its own test
accounts to the database in `.env` and creates a second, empty database
(`<name>_e2e_fresh`) for the setup tests, then starts two production servers
(ports 3200 and 3201; `E2E_PORT` moves both, so two halves of the suite can run
side by side on databases of their own). Run `npm run build` first. It needs a local or CI
database, never a shop's real one. A passing run deletes the customer, car and
job it made, but leaves one test staff account behind, because accounts can
only be turned off, never deleted.

`tests/access-control.test.ts` is the one to read if you change anything about
sessions or deleting: it asserts that disabling an account kills its live
session, that a password reset invalidates tokens issued before it, that a
deleted job disappears from the totals but keeps its figures, and that restoring
brings it back unchanged.

### Continuous integration

`.github/workflows/autocare-ci.yml` runs on every push to `main` and every pull
request that touches `autocare/**`. It spins up a throwaway PostgreSQL service
container and runs the whole sequence for real — lint, type-check, unit tests,
`prisma migrate deploy`, seed, the database-backed tests, the production
build, and the end-to-end tests in Chromium. Nothing is mocked or skipped. If
the end-to-end tests fail, the Playwright report is attached to the run.

The workflow ignores changes to the other projects in this repository, and its
`DATABASE_URL` / `AUTH_SECRET` are throwaway values scoped to the runner.

### Regenerating the bootstrap SQL

`prisma/bootstrap.sql` is generated, not hand-written. After adding a migration
or changing the seed, regenerate it so the two stay in step:

```bash
npx tsx scripts/make-bootstrap-sql.ts
```

It embeds every migration in `prisma/migrations/`, computes each one's SHA-256
checksum for the `_prisma_migrations` bookkeeping table, and hashes the admin
passwords with bcrypt at cost 12 — the plaintext is never written to the file.

### Dependency overrides

`package.json` pins three transitive dependencies via `overrides`:

| Package | Why |
| --- | --- |
| `sharp` → 0.35.5 | Next ships an older `sharp` for image optimization, which carries libvips CVEs. This app does not use Next's image optimizer (the logo is a small PNG shown with a plain `<img>`), but the override clears the advisory without a Next major bump. |
| `postcss` → 8.5.25 | Next pins `postcss@8.4.31` internally, which has path-traversal and XSS advisories. 8.5.25 is the same major and is already what Tailwind and autoprefixer use here. |
| `brace-expansion` → 1.1.22 (under `minimatch@3`) | ESLint 8's `minimatch@3` pulls in an older `brace-expansion` with a published advisory. 1.1.22 is the patched release of the same major. Development-only — it never ships to the server. |

All are same-major bumps. Re-check them when upgrading Next — if a later
release ships patched versions itself, the overrides can be dropped.

`npm audit` still reports two findings, both fixed only in a new major
version, so they are deliberately left for a planned upgrade:

| Package | Advisory | Why it is acceptable for now |
| --- | --- | --- |
| `prisma` 6 (via `@prisma/config` → `effect`, `deepmerge-ts`) | ReDoS in `effect`'s schema regex; stack exhaustion in `deepmerge-ts` | Both sit in the Prisma *command-line tool's* config loader, which runs at build time on our own config. The app's runtime client does not use them, and no user input reaches them. Fixed in Prisma 7, which changes how the client is generated and configured. |
| `zod` 3 | Memory exhaustion validating oversized constrained collections | This one is in the request path, and was reachable by anyone logged in: Zod 3 checks a list's `.max(100)` and then every row anyway, so one 1 MB request (the most Next.js lets through) of 350,000 empty rows took 5 s and 1.5 GB. `listUpTo` in `lib/validation.ts` refuses a list that is too long before looking at its rows: 0.02 s and nothing to speak of. Use it, not `z.array().max()`, for any list a browser sends. The advisory stays listed until the move to Zod 4, which stops by itself but changes the error-message API that every schema and form here uses. |

Next.js 16 is the upgrade to do first. Version 15 still gets security releases
(15.5.31, December 2026) but came out in October 2024 and is near the end of
them. It also carries a React bug that only 16 has the fix for: when a page is
still arriving on a weak signal, React can lose its place in it (`Minified React
error #418`) and draw the page again. Nothing flashes or moves, but text typed
in the moment before that is lost — about one load in six at 1.6 Mbps, none in
120 loads at 9 Mbps.

Each of these is a contained piece of work, but not a dependency bump — do it on
its own branch, with `npm run test:all` and `npm run test:e2e`.

---

## Project layout

```
app/
  (auth)/login/          login page + its server action
  (auth)/setup/          first-run setup for a new shop
  (app)/                 the signed-in shell (top bar, nav, footer)
    dashboard/           home screen
    jobs/                list, new (wizard), [id] detail, edit, print
    reminders/           Babalikan — cars due back, with Call / Text / Done
    collect/             Singilin — who still owes, Call / Text, receive a payment
    expenses/            Gastos — money that left the shop
    reports/day/         Pagsasara ng araw — one day's money, to count the drawer against
    trash/               deleted jobs — restore or erase (admin only)
    account/             change your own password
    customers/ vehicles/ services/ reports/ users/ settings/ audit/
  policy/                Acceptable Use Policy + first-login gate
  api/
    auth/[...nextauth]/  Auth.js endpoints
    jobs/[id]/receipt/   PDF receipt
    export/              CSV / JSON backup
    session/end/         clears a refused session cookie, then goes to /login
  manifest.ts            the web app manifest, in the shop's name
  icons/[file]/          home-screen icons drawn from the shop's logo or initials
components/
  ui/                    buttons, inputs, dialogs — all 64px+ tap targets
  wizard/                the New Job wizard and its steps; draft.ts — its rules;
                         saved-draft.ts — the unfinished job kept on the phone
  forms/  receipt/  app-shell/
lib/
  calc.ts                the money engine (the important one), and the reading of typed amounts
  save-job.ts            writing a job: once per save, and never over a newer change
  request-id.ts          the id that makes a repeated save harmless
  call-action.ts  use-failure.ts   what a form does when a save fails, and what it says
  search.ts              how people and plates are matched; search-queries.ts — the same in SQL
  validation.ts          every Zod schema
  session.ts  session-user.ts  rbac.ts   authorization
  auth-logic.ts          login rules, lockout
  security-headers.ts    the per-request CSP and its nonce
  setup.ts               first-run setup and the starter services
  branding.ts  logo.ts   the shop's colour choices; the logo checks
  reminders.ts           next-visit rules (pure); reminder-queries.ts — the Babalikan list
  odometer.ts            last recorded reading per car
  payments.ts            the payment ledger; income by the day money arrived; the day's closing
  expenses.ts            Gastos — the shop's own spending, its sums and who may remove what
  collections.ts         Singilin — owed jobs grouped by customer
  app-install.ts         the manifest, the short name and the icon version
  audit.ts               writes the activity log; audit-details.ts — puts an entry in the owner's words
  prisma.ts  settings.ts  jobs.ts  password.ts  rate-limit.ts
  pdf/receipt-pdf.tsx    the A4 PDF
messages/                fil, en, es, ja, ko, zh
i18n/                    locale registry + next-intl request config
prisma/                  schema, migrations, seed
scripts/                 vercel-build.ts (what Vercel runs), install-settings.ts, helpers
tests/                   unit and database tests
e2e/                     Playwright tests of the whole app
```

### Elderly-first UI rules, and where they are enforced

- Body text 18px, money 24px bold, the grand total 36px — `tailwind.config.ts`
  (`text-base`, `text-money`, `text-total`).
- Every interactive element at least 64px tall — the `min-h-tap` token; the
  `Button` component has no icon-only variant, so buttons always carry a label.
- WCAG AA contrast — the colour tokens at the top of `app/globals.css`.
  `node scripts/check-contrast.mjs` measures every pairing the theme uses
  (text 4.5:1, field/button edges and focus ring 3:1) and exits non-zero if
  any falls short. Run it after touching a colour.
- One orange action per screen — orange is the owner's colour and means "press
  this next"; everything else is ink-on-white or outlined. Green, red and amber
  appear only on money (paid / unpaid / partly paid), and every status badge
  carries an icon too, so it never relies on colour alone.
- The running total is the meter (`components/ui/meter.tsx`): a dark panel with
  big white digits, like a fuel pump. Plates are drawn as plates
  (`components/ui/plate.tsx`), and lists of jobs share one row layout
  (`components/jobs/job-row.tsx`) so a long customer name is never squeezed.
- Fonts are self-hosted from npm (`@fontsource/…`) because the CSP allows only
  `font-src 'self'`: IBM Plex Sans Condensed for headings and figures,
  Atkinson Hyperlegible Next for body text. Money is always set in Plex
  Condensed (the `.num` / `.money` classes) because it has the peso sign (₱);
  Atkinson does not, so the body stack lists Plex Condensed second to catch a
  stray ₱ in running text instead of dropping to a system font mid-number.
- Confirmation before every delete — `components/ui/confirm-dialog.tsx`, which
  offers two full-width buttons reading "Yes, delete it" / "No, keep it".

---

## For the owner

A short guide in plain Filipino: **[GABAY-PARA-SA-MAY-ARI.md](GABAY-PARA-SA-MAY-ARI.md)**
