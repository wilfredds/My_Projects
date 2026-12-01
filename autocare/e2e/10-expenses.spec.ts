/**
 * Gastos — money that left the shop: the owner records what was spent, it
 * comes off the cash drawer in the day's closing and off income in the
 * reports; a wrong one is removed (asked first, undoable); and staff record
 * their own without seeing anyone else's.
 *
 * Other tests and other days have their own figures, so every total here is
 * checked as a before/after difference.
 */
import bcrypt from 'bcryptjs';
import type { Page } from '@playwright/test';
import { test, expect } from './fixtures';
import { t, db, RUN, login, loginAsOwner, toast, peso, amountIn } from './helpers';
import { addDays, dateToYmd, shopToday } from '../lib/reminders';

test.describe.configure({ mode: 'serial' });

const today = shopToday();
const yesterday = addDays(today, -1);
const partsNote = `Oil filter ${RUN}`;
const oldNote = `Kahapon ${RUN}`;
const staffNote = `Basahan ${RUN}`;
const staff = {
  username: `e2e-exp-${RUN.toLowerCase()}`,
  password: 'E2e#Gastos2026',
  name: `Staff Gastos ${RUN}`,
};
let staffId = '';

const before = { drawer: 0, cashOut: 0, reportExpenses: 0, reportNet: 0 };

async function closingFigures(page: Page) {
  await page.goto('/reports/day');
  await expect(page.getByTestId('closing-day')).toBeVisible();
  return {
    drawer: await amountIn(page.getByTestId('drawer-expected')),
    cashOut: await amountIn(page.getByTestId('drawer-cash-out')),
  };
}

async function reportFigures(page: Page) {
  await page.goto('/reports');
  await expect(page.getByTestId('report-income')).toBeVisible();
  return {
    expenses: await amountIn(page.getByTestId('report-expenses')),
    net: await amountIn(page.getByTestId('report-net')),
  };
}

async function dayTotals(page: Page) {
  return {
    total: await amountIn(page.getByTestId('expenses-day-total')),
    drawer: await amountIn(page.getByTestId('expenses-from-drawer')),
  };
}

/** Fill the form and save. `method` is left at "Cash sa kaha" unless given. */
async function record(
  page: Page,
  expense: { amount: string; category: string; method?: string; note?: string },
) {
  await page.locator('#expense-amount').fill(expense.amount);
  // "Iba pa" is a kind and a method, so each is found inside its own group.
  await page
    .getByRole('group', { name: t.expenses.category })
    .getByRole('button', { name: expense.category, exact: true })
    .click();
  if (expense.method) {
    await page
      .getByRole('group', { name: t.expenses.method })
      .getByRole('button', { name: expense.method, exact: true })
      .click();
  }
  if (expense.note) await page.locator('#expense-note').fill(expense.note);
  await page.getByRole('button', { name: t.expenses.save }).click();
  await toast(page, t.expenses.saved);
}

const row = (page: Page, note: string) => page.getByTestId('expense-row').filter({ hasText: note });

test.beforeAll(async () => {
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
  await db.shopExpense.deleteMany({
    where: { OR: [{ note: { contains: RUN } }, { recordedById: staffId }] },
  });
  await db.user.deleteMany({ where: { id: staffId } });
});

test('the owner records what was spent, and the day adds up', async ({ page }) => {
  await loginAsOwner(page);
  Object.assign(before, await closingFigures(page));
  const report = await reportFigures(page);
  before.reportExpenses = report.expenses;
  before.reportNet = report.net;

  // The menu leads to it.
  await page.goto('/dashboard');
  await page.getByRole('button', { name: t.nav.menu }).click();
  await page.locator('#mobile-nav').getByRole('link', { name: t.nav.expenses }).click();
  await expect(page).toHaveURL(/\/expenses$/);
  await expect(page.getByRole('heading', { level: 1, name: t.expenses.title })).toBeVisible();
  const start = await dayTotals(page);

  // Nothing filled in: it says what is missing, and saves nothing.
  const count = await db.shopExpense.count();
  await page.getByRole('button', { name: t.expenses.save }).click();
  await expect(page.getByText(t.errors.invalidNumber)).toBeVisible();
  await expect(page.getByText(t.errors.requiredField)).toBeVisible();
  expect(await db.shopExpense.count()).toBe(count);

  // ₱350 of parts, from the drawer (cash is already chosen).
  await record(page, { amount: '350', category: t.expenses.category_PARTS, note: partsNote });
  await expect(row(page, partsNote)).toContainText(peso(350));
  await expect(row(page, partsNote)).toContainText(t.expenses.category_PARTS);
  await expect(row(page, partsNote)).toContainText(t.expenses.method_CASH);
  await expect(row(page, partsNote)).toContainText('E2E Owner');
  // The form is clean for the next one.
  await expect(page.locator('#expense-amount')).toHaveValue('');
  await expect(page.locator('#expense-note')).toHaveValue('');

  // ₱480.50 of electricity, by GCash: spent, but not out of the drawer.
  await record(page, {
    amount: '480.50',
    category: t.expenses.category_UTILITIES,
    method: t.expenses.method_GCASH,
    note: `Meralco ${RUN}`,
  });
  await expect(row(page, `Meralco ${RUN}`)).toContainText(peso(480.5));

  const end = await dayTotals(page);
  expect(end.total).toBeCloseTo(start.total + 830.5, 2);
  expect(end.drawer).toBeCloseTo(start.drawer + 350, 2);

  // What was saved is what was typed, on the shop's today.
  const saved = await db.shopExpense.findFirstOrThrow({ where: { note: partsNote } });
  expect(Number(saved.amount)).toBe(350);
  expect(saved.category).toBe('PARTS');
  expect(saved.method).toBe('CASH');
  expect(dateToYmd(saved.spentOn)).toBe(today);
  expect(saved.deletedAt).toBeNull();
});

test('the closing takes cash expenses off the drawer; reports show what was left', async ({ page }) => {
  await loginAsOwner(page);

  // Home shows what went out today, and leads back to Gastos.
  await expect(
    page.getByRole('link', { name: new RegExp(`^${t.dashboard.todayExpenses}`) }),
  ).toHaveAttribute('href', '/expenses');

  // The drawer: ₱350 of cash went out. The GCash bill did not touch it.
  const closing = await closingFigures(page);
  expect(closing.cashOut).toBeCloseTo(before.cashOut - 350, 2);
  expect(closing.drawer).toBeCloseTo(before.drawer - 350, 2);
  const listed = page.getByTestId('closing-expense').filter({ hasText: partsNote });
  await expect(listed).toContainText(peso(350));
  await expect(listed).toContainText(t.expenses.method_CASH);
  await expect(page.getByTestId('closing-left-over')).toBeVisible();

  // On paper too, without the button.
  await page.emulateMedia({ media: 'print' });
  await expect(page.getByTestId('drawer-expected')).toBeVisible();
  await expect(listed).toBeVisible();
  await expect(page.getByRole('link', { name: t.closing.addExpense })).toBeHidden();
  await page.emulateMedia({ media: 'screen' });

  // The closing leads to Gastos.
  await page.getByRole('link', { name: t.closing.addExpense }).click();
  await expect(page).toHaveURL(/\/expenses$/);

  // Reports (this month): both expenses come off what was received.
  const report = await reportFigures(page);
  expect(report.expenses).toBeCloseTo(before.reportExpenses - 830.5, 2);
  expect(report.net).toBeCloseTo(before.reportNet - 830.5, 2);
  await expect(page.getByRole('heading', { name: t.reports.expensesByCategory })).toBeVisible();
});

test('removing asks first, and can be undone', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto('/expenses');
  const start = await dayTotals(page);
  const remove = row(page, partsNote).getByRole('button', { name: /^Burahin ang gastos/ });

  // "No" keeps it.
  await remove.click();
  await expect(page.getByRole('alertdialog')).toContainText(peso(350));
  await page.getByRole('button', { name: t.expenses.removeCancel }).click();
  await expect(row(page, partsNote)).toHaveCount(1);

  // "Yes" takes it out of the list and the totals — but keeps the row.
  await remove.click();
  await page.getByRole('button', { name: t.expenses.removeConfirm }).click();
  await toast(page, t.expenses.removed);
  await expect(row(page, partsNote)).toHaveCount(0);
  expect((await dayTotals(page)).total).toBeCloseTo(start.total - 350, 2);
  const removed = await db.shopExpense.findFirstOrThrow({ where: { note: partsNote } });
  expect(removed.deletedAt).not.toBeNull();

  // "Ibalik" on the toast brings it back.
  await page
    .locator('[data-sonner-toast]')
    .filter({ hasText: t.expenses.removed })
    .getByRole('button', { name: t.expenses.undo })
    .click();
  await toast(page, t.expenses.restored);
  await expect(row(page, partsNote)).toHaveCount(1);
  expect((await dayTotals(page)).total).toBeCloseTo(start.total, 2);
  const restored = await db.shopExpense.findFirstOrThrow({ where: { note: partsNote } });
  expect(restored.deletedAt).toBeNull();
});

test('the owner can record for an earlier day, never a later one', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto('/expenses');
  // Today: no warning, and no "next day".
  await expect(page.getByTestId('expense-recording-for')).toHaveCount(0);
  await expect(page.getByRole('link', { name: t.closing.nextDay })).toHaveCount(0);

  await page.getByRole('link', { name: t.closing.prevDay }).click();
  await expect(page).toHaveURL(new RegExp(`date=${yesterday}$`));
  // The form says plainly that this is not today.
  await expect(page.getByTestId('expense-recording-for')).toBeVisible();
  // Today's expenses are not yesterday's.
  await expect(row(page, partsNote)).toHaveCount(0);

  await record(page, { amount: '99', category: t.expenses.category_OTHER, note: oldNote });
  await expect(row(page, oldNote)).toContainText(peso(99));
  const saved = await db.shopExpense.findFirstOrThrow({ where: { note: oldNote } });
  expect(dateToYmd(saved.spentOn)).toBe(yesterday);

  // Tomorrow, or nonsense, is today.
  await page.goto(`/expenses?date=${addDays(today, 1)}`);
  await expect(page.locator('#day-date')).toHaveValue(today);
  await page.goto('/expenses?date=2026-02-30');
  await expect(page.locator('#day-date')).toHaveValue(today);
});

test('staff record their own, and see nobody else’s', async ({ page }) => {
  await login(page, staff.username, staff.password);
  await expect(page).toHaveURL(/\/dashboard/);
  // The day's spending (wages included) is not on a staff member's Home.
  await expect(
    page.getByRole('link', { name: new RegExp(`^${t.dashboard.todayExpenses}`) }),
  ).toHaveCount(0);

  await page.goto('/expenses');
  // No totals, no other days, none of the owner's expenses.
  await expect(page.getByTestId('expenses-day-total')).toHaveCount(0);
  await expect(page.locator('#day-date')).toHaveCount(0);
  await expect(page.getByRole('link', { name: t.closing.prevDay })).toHaveCount(0);
  await expect(page.getByText(partsNote)).toHaveCount(0);
  await expect(page.getByText(t.expenses.myEmpty)).toBeVisible();

  await record(page, { amount: '120', category: t.expenses.category_SUPPLIES, note: staffNote });
  await expect(row(page, staffNote)).toContainText(peso(120));
  await expect(page.getByTestId('expense-row')).toHaveCount(1);
  const saved = await db.shopExpense.findFirstOrThrow({ where: { note: staffNote } });
  expect(saved.recordedById).toBe(staffId);
  expect(dateToYmd(saved.spentOn)).toBe(today);

  // Asking for another day changes nothing: still today, still only their own.
  await page.goto(`/expenses?date=${yesterday}`);
  await expect(page.getByText(oldNote)).toHaveCount(0);
  await expect(row(page, staffNote)).toHaveCount(1);

  // A slip of their own, today, they can take back themselves.
  await row(page, staffNote).getByRole('button', { name: /^Burahin ang gastos/ }).click();
  await page.getByRole('button', { name: t.expenses.removeConfirm }).click();
  await toast(page, t.expenses.removed);
  await expect(row(page, staffNote)).toHaveCount(0);
});
