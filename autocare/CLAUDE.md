# AutoCare — working notes

Job-management system for HI-OCTEN CAR CARE SERVICES, also installable for any
other talyer or car-care shop (one install and one database per shop — see
`INSTALL-NEW-SHOP.md`). Replaces a paper notebook: the owner records a finished
job across seven short screens, and the running total is always calculated,
never typed.

**Stack:** Next.js (App Router) · TypeScript · Prisma · PostgreSQL · next-auth ·
Tailwind · Radix/shadcn · next-intl · Zod · react-hook-form

## Commands

```bash
npm run lint        # next lint
npm run typecheck   # tsc --noEmit
npm test            # money, typed amounts, wizard rules, search, messages, action guards, PDF pages… — no database
npm run test:db     # saving, integrity, security, access control, setup, reminders, payments, expenses, search — needs PostgreSQL
npm run test:all    # both
npm run build       # prisma generate && next build
npm run test:e2e    # 69 Playwright tests against the built app — run build first
npm run dev
node scripts/check-contrast.mjs   # WCAG AA for every colour pairing × 4 accents
```

`test:e2e` adds its own test accounts to the `.env` database and recreates a
second, empty database (`<name>_e2e_fresh`) for the first-run setup tests. It
starts `next start` on ports 3200 and 3201, so stop anything else using them
(`E2E_PORT` moves both; with a `DATABASE_URL` each, two halves of the suite can
run at once).
It uses the global Playwright 1.63.0 with the browsers in
`/opt/pw-browsers` — never run `playwright install` here (CI does).

Database:

```bash
npm run db:migrate  # prisma migrate dev
npm run db:deploy   # prisma migrate deploy
npm run seed
npm run db:studio
```

## Database in remote sessions

The SessionStart hook already starts PostgreSQL, applies migrations and exports
`DATABASE_URL`, so `npm run test:db` works with no setup. If the connection is
refused, the cluster is not up:

```bash
su postgres -c "/usr/lib/postgresql/16/bin/pg_ctl -D /var/lib/postgresql/autocare-test -l /var/lib/postgresql/autocare-test/server.log -o '-p 5432 -k /tmp' start"
```

`docker-compose.yml` targets a local Docker Postgres. **Docker's daemon is not
running in this environment**, so use the cluster above instead.

`npm install` runs `prisma generate` via `postinstall`, which reads
`DATABASE_URL` through the schema's `env()` call — so `.env` must exist before
installing. The hook copies `.env.example` if it is missing.

## What matters here

- **The total can never come from the client.** `lib/calc.ts` owns the money
  maths and `tests/calc.test.ts` covers it. `tests/security.test.ts` exists
  specifically to prove a client cannot dictate a total — if you touch pricing,
  pipeline or server actions, run `npm run test:db`, not just `npm test`.
- **Typed money has one reader: `parseAmount` (`lib/calc.ts`).** The screen's
  total and the server's record both go through it, so "1,450.50" can never be
  nothing on one and ₱1,450.50 on the other again. Never call `Number()` on an
  amount somebody typed. `tests/wizard-draft.test.ts` holds the wizard's rules
  (`findProblems`, `components/wizard/draft.ts`) and `jobSchema` to the same
  answer: change one, change the other.
- **More than the total cannot be paid.** The difference is change, not income.
  The wizard shows it and records the total. Shops still have jobs from before
  this rule, with a negative `balance`: add up what is owed with `sumOwed`
  (or `balance: { gt: 0 }` in a query), never by summing `balance`.
- **A save happens once, however often it is sent.** New jobs, payments and
  expenses carry a `requestId` made on the phone (`lib/request-id.ts`, unique
  column); the same id again returns what the first one made. A new form that
  records money needs one too: a new id for each new record, the same id for a
  retry.
- **Jobs are written by `lib/save-job.ts` only.** `updateJob` takes
  `expectedUpdatedAt` and refuses a save from an edit screen older than the
  job. Without it, that save puts the old amount paid back over a payment just
  taken on another phone.
- **Every form calls its action through `callAction` and shows failures with
  `useFailure`.** In React 19 a server action that rejects (no signal) replaces
  the page and everything typed on it. `callAction` turns it into an ordinary
  answer; `useFailure` picks the words and the way-out button.
- **The unfinished job is kept on the phone** (`components/wizard/saved-draft.ts`)
  and each wizard step is a history entry (`?step=`). To leave the wizard or the
  edit screen for good, clear the draft first. If the shape of `JobDraft`
  changes, raise `VERSION` there.
- **Blank and missing are different.** In `lib/validation.ts`, a blank optional
  field is `null` ("there is none"), one that was not sent is `undefined`
  ("leave it"). Treating them alike made clearing a phone number say "Na-save
  na" and keep the number.
- **A list from the browser is `listUpTo(max, row)`, never `z.array().max()`**
  (`lib/validation.ts`). Zod 3 checks every row of a list it has already
  refused, so one request could take 1.5 GB. `tests/hostile-input.test.ts` gives
  every field of every form a very long value and allows 0.3 s; a slow pattern
  fails there too.
- **Search has one set of rules, written twice**: `lib/search.ts` for lists in
  the browser, `lib/search-queries.ts` as SQL. `tests/search-db.test.ts` compares
  them. Never go back to `contains` on a raw name or plate.
- **Dates in an address go through `readRange`** (`lib/reminders.ts`): impossible
  ones are ignored, reversed ones are swapped. Filter jobs with `datedWithin`.
- **An ordinary receipt is one sheet**, the PDF and the browser's print, on A4
  and on short bond (Letter), and so is an ordinary day's closing.
  `tests/receipt-pdf.test.ts`, `e2e/12-receipt.spec.ts` and
  `e2e/09-closing.spec.ts` count pages. Do not put a paper size in `@page`.
- **The activity log is read by the owner.** `lib/audit-details.ts` puts each
  stored entry in words; a new action, or a new key in an entry's `metadata`,
  has to be given words there (the compiler and `tests/audit-details.test.ts`
  insist). Never print `metadata` or an id on the page.
- **Authorization lives in `lib/rbac.ts`**, with `tests/access-control.test.ts`
  asserting that only admins may delete, restore or purge, and that a
  signed-out visitor has no capability at all.
- **Every server action checks for itself.** Middleware lets action requests
  through without a login so that the action can say "log in again" to a form;
  the check inside it is the only one. `tests/requests.test.ts` fails on an
  exported action without `requireUser` / `requireAdmin` / `requireCapability`.
- **A session refresh ignores what the browser sent.** `refreshedClaims`
  (`lib/session-user.ts`) reads the account again. Never merge `update()`'s
  data into the token: `tokenVersion` is what cuts a session off.
- **Sessions are invalidated eagerly.** Deactivating, locking, or resetting a
  password kills live sessions immediately (`lib/session.ts`,
  `lib/auth-logic.ts`). Tests cover each path.
- **Logout revokes one sign-in.** Each JWT carries a `sid`; logging out writes
  it to `RevokedSession`, which `resolveSessionUser` checks. A refused cookie
  is sent to `/api/session/end` (clears it, then `/login`) — not straight to
  `/login`, which would loop because middleware still sees a cookie.
- **No default accounts for other shops.** `lib/setup.ts` + `/setup` create
  the first owner, only while the `User` table is empty and `SETUP_CODE` is
  set. `npm run seed` and `prisma/bootstrap.sql` are HI-OCTEN's alone.
- **Service reminders (Babalikan).** `lib/reminders.ts` is pure (calendar
  months, shortest interval, the shop's "today", tel:/sms: links) and is used
  by both the wizard and the server. `lib/reminder-queries.ts` holds the one
  SQL definition of "on the list" — shared by the page and the dashboard count;
  keep it that way. A reminder drops off when the same car has a newer live
  job with its own next visit (so a carwash never cancels a change-oil
  reminder). Dates are `@db.Date` handled as "YYYY-MM-DD" in UTC — never format them
  with a timezone that could shift the day.
- **The payment ledger.** `Payment` rows say when each peso arrived; the rule
  is `sum(Payment.amount) == Job.amountPaid` for every job, kept inside the
  same transaction as any write to either (`lib/payments.ts`: new job, edit,
  later payment). Never change `amountPaid` without going through it. Income
  (dashboard, reports) sums payments by `receivedOn`, a shop calendar date;
  "today" is `shopToday()`, never the server's date. `receivePayment` locks
  the job row — keep the `FOR UPDATE`; `tests/payments-db.test.ts` fails
  without it.
- **The daily closing reads the ledger, nothing else.** `/reports/day` is
  `dayClosing` + the pure `summarizePayments` (`lib/payments.ts`), so its
  total always equals "Pera ngayong araw". Receivers are grouped by account
  id, never by name. The page adds the day's expenses beside it: the drawer
  line is cash received less cash expenses. Owner only.
- **Gastos is the shop's own spending** (`ShopExpense`, `lib/expenses.ts`,
  `/expenses`) — not `Job.expenses`, which is a charge billed to a customer.
  It never touches a job. Cash expenses come off the drawer in the closing;
  all of them come off income in the reports. Staff see only what they
  recorded today (wages are in that table) — keep the `recordedById` filter
  on the page. Deletes are soft, and who may remove one is decided from the
  database row (`canRemoveExpense`), never from the page.
- **A new job is dated the shop's day, from the server.** `JobWizard` takes
  `today` (`shopToday()`) as a prop; never go back to `new Date()` in the
  browser for it. `e2e/11-shop-day.spec.ts` fails if you do.
- **Moments are shown on the shop's clock.** `formatDateTime` / `formatTime`
  (`lib/utils.ts`) pass `SHOP_TIMEZONE`; the servers run in UTC. Never format
  a timestamp without it — and never give `formatDate` (calendar dates) one.
- **Installable, never offline.** `/manifest.webmanifest` and `/icons/*.png`
  are built per shop (`lib/app-install.ts`) and are public on purpose — a
  phone fetches them without cookies; keep them to what the login page shows.
  Do not add a service worker: stale money figures are worse than no page.
- **Branding is per install, in `ShopSetting`:** `accent` (one of
  `lib/branding.ts`'s four — green, red and amber are reserved for money
  states), `logo` (a PNG data URL checked by `lib/logo.ts`) and `tin`. The
  accent is applied as `<html data-accent>`; `app/globals.css` overrides the
  primary tokens per accent. After touching a colour, run the contrast check.
- **Soft delete.** Deleting a job hides it but preserves money history, and
  deleted jobs are excluded from revenue totals. Do not turn this into a hard
  delete.

## Layout

- `app/(app)` authenticated screens · `app/(auth)` sign-in · `app/actions`
  server actions · `app/api` route handlers
- `lib/` — `calc.ts` (money), `save-job.ts`, `rbac.ts` (authorization), `session.ts`,
  `audit.ts`, `rate-limit.ts`, `security-headers.ts`, `validation.ts`, `pdf/`
- `prisma/schema.prisma` — PostgreSQL; see its header comments for
  deliberately-deferred v2 work (customer portal, inventory, multi-branch)
- `messages/` + `i18n/` — next-intl translations

## CI

`.github/workflows/autocare-ci.yml` runs lint, typecheck, `npm test`, migrate,
seed, `npm run test:db`, build and `npm run test:e2e` against a real PostgreSQL
service container. It is path-filtered to `autocare/**`, and uses `npm ci`.

Vercel's production build (`npm run build:vercel` → `scripts/vercel-build.ts`)
checks the shop's settings, runs `prisma migrate deploy`, then builds, so a
merged migration applies itself to every shop's database. Keep migrations
additive. CI builds with the same command.

- **A setting the app cannot run without** goes in `scripts/install-settings.ts`,
  in words an installer understands. A missing one must stop the build, not
  turn up later as "nobody can log in". Never print a value: logs get shared.
- **Never migrate through a pooler** (`-pooler` in the host). It leaves Prisma's
  lock behind and a later deploy hangs on it. `directAddress()` handles it.

## Gotchas

- `npm run lint` prints a Next.js deprecation notice suggesting a codemod to
  the ESLint CLI. It is noise; lint still passes.
- Prisma warns that `package.json#prisma` config is deprecated and will be
  removed in Prisma 7. Worth migrating to `prisma.config.ts` eventually.
