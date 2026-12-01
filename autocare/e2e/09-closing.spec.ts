/**
 * Pagsasara ng araw — the day's money, to count the drawer against: an old
 * debt paid today partly by GCash and partly in cash shows up in the right
 * lines, at the shop's time of day; the page moves between days; and it is
 * the owner's alone.
 *
 * Other tests take money today as well, so every figure here is checked as a
 * before/after difference.
 */
import bcrypt from 'bcryptjs';
import { test, expect } from './fixtures';
import { t, db, RUN, login, loginAsOwner, toast, peso } from './helpers';
import { addDays, shopToday, ymdToDate } from '../lib/reminders';

test.describe.configure({ mode: 'serial' });

const name = `Celia Sarado ${RUN}`;
const plate = `CLS ${RUN.slice(-4)}`;
const jobNumber = `E2E-CLS-${RUN}`;
const staff = { username: `e2e-cls-${RUN.toLowerCase()}`, password: 'E2e#Closing2026', name: `Staff Sarado ${RUN}` };
const TOTAL = 1000;
const today = shopToday();

let customerId = '';
let jobId = '';
let staffId = '';

/** The first peso amount written inside a locator, as a number (0 if it is not on the page). */
async function amountIn(locator: import('@playwright/test').Locator): Promise<number> {
  if ((await locator.count()) === 0) return 0;
  const text = await locator.first().innerText();
  const m = text.match(/(−?)₱([\d,]+\.\d{2})/);
  if (!m) return 0;
  return (m[1] ? -1 : 1) * Number(m[2]!.replace(/,/g, ''));
}

async function figures(page: import('@playwright/test').Page) {
  await page.goto('/reports/day');
  await expect(page.getByTestId('closing-day')).toBeVisible();
  return {
    total: await amountIn(page.locator('.closing-sheet .meter-digits')),
    cash: await amountIn(page.getByTestId('method-CASH')),
    gcash: await amountIn(page.getByTestId('method-GCASH')),
    collected: await amountIn(page.getByTestId('collected-debt')),
  };
}

test.beforeAll(async () => {
  const owner = await db.user.findFirstOrThrow({ where: { role: 'ADMIN', isActive: true } });
  const customer = await db.customer.create({
    data: {
      fullName: name,
      createdById: owner.id,
      vehicles: { create: { plateNumber: plate, make: 'Toyota', model: 'Vios' } },
    },
    include: { vehicles: true },
  });
  customerId = customer.id;
  // Work done three days ago, nothing paid yet: an old debt.
  const job = await db.job.create({
    data: {
      jobNumber,
      customerId,
      vehicleId: customer.vehicles[0]!.id,
      date: ymdToDate(addDays(today, -3)),
      subtotal: TOTAL.toFixed(2),
      total: TOTAL.toFixed(2),
      amountPaid: '0.00',
      balance: TOTAL.toFixed(2),
      status: 'UNPAID',
      createdById: owner.id,
      services: { create: { serviceName: 'Tune-up', price: TOTAL.toFixed(2) } },
    },
  });
  jobId = job.id;
  const created = await db.user.create({
    data: {
      username: staff.username,
      name: staff.name,
      role: 'STAFF',
      passwordHash: await bcrypt.hash(staff.password, 10),
      locale: 'fil',
      mustChangePassword: false,
      policyAcceptedAt: new Date(),
    },
  });
  staffId = created.id;
});

test.afterAll(async () => {
  await db.job.deleteMany({ where: { customerId } });
  await db.customer.deleteMany({ where: { id: customerId } });
  await db.user.deleteMany({ where: { id: staffId } });
});

test('money taken today lands in the right lines of the closing', async ({ page }) => {
  await loginAsOwner(page);

  // Home leads to it, under today's money.
  await page.getByRole('link', { name: t.closing.openFromHome }).click();
  await expect(page).toHaveURL(/\/reports\/day$/);
  await expect(page.getByRole('heading', { level: 1, name: t.closing.title })).toBeVisible();
  const before = await figures(page);

  // ₱100 by GCash, then the rest in cash.
  await page.goto(`/jobs/${jobId}`);
  const dialog = page.getByRole('dialog');
  await page.getByRole('button', { name: /^Tumanggap ng bayad/ }).first().click();
  await dialog.locator('#rp-amount').fill('100');
  await dialog.getByRole('button', { name: /GCash/ }).click();
  await dialog.getByRole('button', { name: t.payments.save }).click();
  await toast(page, `Natanggap na ang bayad. Kulang pa: ${peso(TOTAL - 100)}`);
  await page.getByRole('button', { name: /^Tumanggap ng bayad/ }).first().click();
  await dialog.getByRole('button', { name: /^Bayad na lahat/ }).click();
  await dialog.getByRole('button', { name: /^Cash/ }).click();
  await dialog.getByRole('button', { name: t.payments.save }).click();
  await toast(page, t.payments.receivedFull);

  const after = await figures(page);
  expect(after.total).toBeCloseTo(before.total + TOTAL, 2);
  expect(after.gcash).toBeCloseTo(before.gcash + 100, 2);
  expect(after.cash).toBeCloseTo(before.cash + TOTAL - 100, 2);
  // The job is three days old, so all of it is old debt collected.
  expect(after.collected).toBeCloseTo(before.collected + TOTAL, 2);

  // Each payment is listed, with who paid and who took it…
  const rows = page.locator('.closing-sheet li').filter({ hasText: jobNumber });
  await expect(rows).toHaveCount(2);
  await expect(rows.first()).toContainText(name);
  await expect(rows.first()).toContainText(plate);
  await expect(rows.first()).toContainText('GCash');
  await expect(rows.first()).toContainText(peso(100));
  await expect(rows.nth(1)).toContainText(peso(TOTAL - 100));
  await expect(rows.nth(1)).toContainText('E2E Owner');

  // …at the time on the shop's clock, not the server's.
  const payments = await db.payment.findMany({ where: { jobId }, orderBy: { createdAt: 'asc' } });
  const manila = new Intl.DateTimeFormat('fil-PH', {
    hour: 'numeric',
    minute: '2-digit',
    timeZone: 'Asia/Manila',
  }).format(payments[0]!.createdAt);
  await expect(rows.first()).toContainText(manila);

  // The owner's name line shows the cash they should be holding.
  const mine = page.locator('.closing-sheet').getByText('E2E Owner').first();
  await expect(mine).toBeVisible();

  // Reports has the way in, too.
  await page.goto('/reports');
  await page.getByRole('link', { name: t.closing.openFromReports }).click();
  await expect(page).toHaveURL(/\/reports\/day$/);
});

test('moving between days, never past today', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto('/reports/day');
  // Today: there is no "next day".
  await expect(page.getByRole('link', { name: t.closing.nextDay })).toHaveCount(0);
  await expect(page.locator('#closing-date')).toHaveValue(today);

  await page.getByRole('link', { name: t.closing.prevDay }).click();
  const yesterday = addDays(today, -1);
  await expect(page).toHaveURL(new RegExp(`date=${yesterday}$`));
  await expect(page.locator('#closing-date')).toHaveValue(yesterday);
  // The money taken today is not yesterday's.
  await expect(page.locator('.closing-sheet li').filter({ hasText: jobNumber })).toHaveCount(0);
  await page.getByRole('link', { name: t.closing.nextDay }).click();
  await expect(page).toHaveURL(new RegExp(`date=${today}$`));
  await expect(page.locator('.closing-sheet li').filter({ hasText: jobNumber })).toHaveCount(2);

  // A day with nothing says so plainly.
  await page.goto('/reports/day?date=2019-01-01');
  await expect(page.getByText(t.closing.empty)).toBeVisible();

  // Tomorrow, or nonsense, is today.
  await page.goto(`/reports/day?date=${addDays(today, 1)}`);
  await expect(page.locator('#closing-date')).toHaveValue(today);
  await page.goto('/reports/day?date=2026-02-30');
  await expect(page.locator('#closing-date')).toHaveValue(today);
});

test('on paper: the shop’s name, the figures, a line to sign — and no buttons', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto('/reports/day');
  await page.emulateMedia({ media: 'print' });
  const sheet = page.locator('.closing-sheet');
  await expect(sheet.getByText(t.closing.countedBy)).toBeVisible();
  await expect(sheet.getByText(t.closing.printedOn)).toBeVisible();
  await expect(sheet.locator('header')).toBeVisible();
  await expect(page.getByRole('button', { name: t.closing.print })).toBeHidden();
  await expect(page.getByRole('link', { name: t.closing.prevDay })).toBeHidden();
  await expect(sheet.locator('.meter')).toBeHidden();
  await expect(sheet.getByTestId('method-CASH')).toBeVisible();
});

test('the closing is the owner’s: staff are turned away and see no link', async ({ page }) => {
  await login(page, staff.username, staff.password);
  await expect(page).toHaveURL(/\/dashboard/);
  await expect(page.getByRole('link', { name: t.closing.openFromHome })).toHaveCount(0);
  await page.goto('/reports/day');
  await expect(page).toHaveURL(/\/dashboard\?denied=1/);
});
