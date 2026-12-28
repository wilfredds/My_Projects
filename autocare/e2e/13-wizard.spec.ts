/**
 * Recording a job the way it really goes: amounts typed with commas, a bill
 * bigger than the total, the phone's Back button, a page that refreshes itself,
 * a signal that drops on "I-save", and a login that ran out halfway.
 *
 * Each of these used to lose the job, or save something other than what was on
 * the screen.
 */
import type { Page } from '@playwright/test';
import { test, expect } from './fixtures';
import { t, db, RUN, loginAsOwner, peso } from './helpers';
import { OWNER } from './env';

const name = `Lita Tuloy ${RUN}`;
const plate = `TLY ${RUN.slice(-4)}`;
let customerId = '';
let carwash = 0;

test.beforeAll(async () => {
  const owner = await db.user.findUniqueOrThrow({ where: { username: OWNER.username } });
  const customer = await db.customer.create({
    data: {
      fullName: name,
      createdById: owner.id,
      vehicles: { create: { plateNumber: plate, make: 'Suzuki', model: 'Ertiga' } },
    },
  });
  customerId = customer.id;
  carwash = Number((await db.service.findUniqueOrThrow({ where: { name: 'Carwash' } })).defaultPrice);
});

test.afterAll(async () => {
  await db.job.deleteMany({ where: { customerId } });
  await db.customer.deleteMany({ where: { id: customerId } });
});

const next = (page: Page) => page.getByRole('button', { name: t.common.next }).click();
const back = (page: Page) => page.getByRole('button', { name: t.common.back, exact: true }).click();
const meter = (page: Page) => page.locator('.total-bar output');
const onStep = (page: Page, title: string) =>
  expect(page.getByRole('heading', { name: title, exact: true })).toBeVisible();
/** The message on a field, next to where it went wrong. */
const fieldError = (page: Page, text: string) =>
  expect(page.locator('main [role="alert"]').filter({ hasText: text }).first()).toBeVisible();

/** Open the wizard plainly, choose the customer; their one car is chosen for them. */
async function start(page: Page) {
  await page.goto('/jobs/new');
  await page.getByLabel(t.wizard.customerSearch).fill(plate);
  await page.getByRole('button', { name: new RegExp(name) }).click();
  await onStep(page, t.wizard.stepVehicle);
}

/** The jobs saved for this file's customer since the last time it was asked. */
async function newJobs() {
  const jobs = await db.job.findMany({ where: { customerId }, include: { services: true, parts: true } });
  await db.job.deleteMany({ where: { customerId } });
  return jobs;
}

async function save(page: Page) {
  await page.getByRole('button', { name: t.wizard.saveJob }).click();
  await expect(page.getByRole('dialog')).toContainText(t.wizard.savedTitle);
}

test('amounts typed with commas: what is on the screen is what is saved', async ({ page }) => {
  await loginAsOwner(page);
  await start(page);
  await next(page);
  await page.getByRole('button', { name: /^Carwash/ }).click();
  await next(page);
  await page.getByRole('button', { name: t.wizard.partsAdd }).click();
  await page.locator('input[id$="-name"]').fill('Brake pads');
  await page.locator('input[id$="-price"]').fill('1,450.50');
  await expect(meter(page)).toHaveText(peso(carwash + 1450.5));
  await next(page);
  await page.locator('#labor').fill('₱ 1,200');
  await expect(meter(page)).toHaveText(peso(carwash + 2650.5));
  await next(page);
  await page.locator('#amount-paid').fill('1,000');
  await next(page);
  await expect(meter(page)).toHaveText(peso(carwash + 2650.5));
  await save(page);

  const [job] = await newJobs();
  expect(Number(job!.total)).toBe(carwash + 2650.5);
  expect(Number(job!.amountPaid)).toBe(1000);
  expect(Number(job!.balance)).toBe(carwash + 1650.5);
});

test('a bill bigger than the total shows the change, and is not recorded as income', async ({ page }) => {
  await loginAsOwner(page);
  await start(page);
  await next(page);
  await page.getByRole('button', { name: /^Carwash/ }).click();
  for (let i = 0; i < 3; i += 1) await next(page);

  await page.locator('#amount-paid').fill('5,000');
  await expect(page.locator('#overpaid')).toContainText(peso(5000 - carwash));
  // The bar too: on a phone the note is below it while the amount is typed.
  const bar = page.locator('.total-bar');
  await expect(bar).toContainText(new RegExp(`${t.wizard.changeLabel}\\s*${peso(5000 - carwash)}`));
  await expect(bar).not.toContainText(t.job.balance);
  await next(page);
  await onStep(page, t.wizard.stepPayment);
  await fieldError(page, t.errors.amountPaidTooHigh);

  // "Bayad na lahat", as it says.
  await page.getByRole('button', { name: t.wizard.paymentFull }).click();
  await expect(page.locator('#amount-paid')).toHaveValue(carwash.toFixed(2));
  await next(page);
  await save(page);
  const [job] = await newJobs();
  expect(Number(job!.amountPaid)).toBe(carwash);
  expect(job!.status).toBe('PAID');
  expect(job!.paymentMethod).toBe('CASH');
});

test('what is wrong is said on its own step, next to the field', async ({ page }) => {
  await loginAsOwner(page);
  await start(page);
  await next(page);

  // A service of their own, just typed: no "add" to forget.
  await page.getByRole('button', { name: t.wizard.servicesCustom }).click();
  await page.locator('input[id$="-price"]').fill('650');
  await next(page);
  await fieldError(page, t.errors.serviceNameRequired);
  await page.locator('input[id$="-name"]').fill('Palit fan belt');
  await next(page);
  await onStep(page, t.wizard.stepParts);
  await expect(meter(page)).toHaveText(peso(650));

  // Two and a half litres is not twenty-five.
  await page.getByRole('button', { name: t.wizard.partsAdd }).click();
  await page.locator('input[id$="-name"]').fill('Langis');
  await page.locator('input[id$="-qty"]').fill('2.5');
  await page.locator('input[id$="-price"]').fill('400');
  await next(page);
  await fieldError(page, t.errors.wholeNumber);
  await page.locator('input[id$="-qty"]').fill('1');

  // A row added and never filled in does not stand in the way.
  await page.getByRole('button', { name: t.wizard.partsAdd }).click();
  for (let i = 0; i < 3; i += 1) await next(page);
  await onStep(page, t.wizard.stepReview);
  await save(page);
  const [job] = await newJobs();
  expect(job!.services.map((s) => [s.serviceName, Number(s.price)])).toEqual([['Palit fan belt', 650]]);
  expect(job!.parts.map((p) => [p.partName, p.quantity, Number(p.unitPrice)])).toEqual([['Langis', 1, 400]]);
});

test('a job with nothing in it is not saved', async ({ page }) => {
  await loginAsOwner(page);
  await start(page);
  for (let i = 0; i < 4; i += 1) await next(page);
  await onStep(page, t.wizard.stepCharges);
  await fieldError(page, t.errors.jobEmpty);
});

test('the phone’s Back button goes back one step, and the job is still there afterwards', async ({ page }) => {
  await loginAsOwner(page);
  await page.getByRole('link', { name: t.dashboard.recordNewJob }).first().click();
  await page.getByLabel(t.wizard.customerSearch).fill(plate);
  await page.getByRole('button', { name: new RegExp(name) }).click();
  await next(page);
  await page.getByRole('button', { name: /^Carwash/ }).click();
  await next(page);
  await onStep(page, t.wizard.stepParts);

  await page.goBack();
  await onStep(page, t.wizard.stepServices);
  await page.goBack();
  await onStep(page, t.wizard.stepVehicle);
  await page.goBack();
  await onStep(page, t.wizard.stepCustomer);
  await page.goBack();
  await expect(page).toHaveURL(/\/dashboard/);

  // Opened again: at the same place, with everything in it.
  await page.getByRole('link', { name: t.dashboard.recordNewJob }).first().click();
  await expect(page.getByText(t.wizard.resumedTitle)).toBeVisible();
  await expect(meter(page)).toHaveText(peso(carwash));

  // Unless they would rather not.
  await page.getByRole('button', { name: t.wizard.startOver }).click();
  await page.getByRole('alertdialog').getByRole('button', { name: t.wizard.startOverConfirm }).click();
  await onStep(page, t.wizard.stepCustomer);
  await expect(meter(page)).toHaveText(peso(0));
  await page.reload();
  await onStep(page, t.wizard.stepCustomer);
  await expect(page.getByText(t.wizard.resumedTitle)).toHaveCount(0);
});

test('a refresh in the middle loses nothing', async ({ page }) => {
  await loginAsOwner(page);
  await start(page);
  await next(page);
  await page.getByRole('button', { name: /^Carwash/ }).click();
  await next(page);
  await next(page);
  await page.locator('#labor').fill('300');
  await page.reload();
  await onStep(page, t.wizard.stepCharges);
  await expect(page.locator('#labor')).toHaveValue('300');
  await expect(meter(page)).toHaveText(peso(carwash + 300));
  await back(page);
  await onStep(page, t.wizard.stepParts);
});

test('no signal when saving: nothing is lost, and saving again saves it once', async ({ page, context }) => {
  await loginAsOwner(page);
  await start(page);
  await next(page);
  await page.getByRole('button', { name: /^Carwash/ }).click();
  for (let i = 0; i < 4; i += 1) await next(page);
  await context.setOffline(true);
  await page.getByRole('button', { name: t.wizard.saveJob }).click();
  await expect(page.locator('[data-sonner-toast]')).toContainText(t.errors.noSignal);
  await onStep(page, t.wizard.stepReview);

  await context.setOffline(false);
  await save(page);
  expect(await newJobs()).toHaveLength(1);
});

test('the answer that never came back: the job was saved, and tapping again does not save another', async ({ page }) => {
  await loginAsOwner(page);
  await start(page);
  await next(page);
  await page.getByRole('button', { name: /^Carwash/ }).click();
  for (let i = 0; i < 3; i += 1) await next(page);
  await page.getByRole('button', { name: t.wizard.paymentFull }).click();
  await next(page);

  // The server gets the save and does it. The phone hears nothing back.
  let cut = false;
  await page.route('**/jobs/new**', async (route) => {
    if (route.request().method() !== 'POST' || cut) return route.fallback();
    cut = true;
    await route.fetch();
    await route.abort('connectionreset');
  });
  await page.getByRole('button', { name: t.wizard.saveJob }).click();
  await expect(page.locator('[data-sonner-toast]')).toContainText(t.errors.noSignal);
  expect(cut).toBe(true);
  const [first] = await db.job.findMany({ where: { customerId } });
  expect(first, 'the first one did arrive').toBeTruthy();

  await save(page);
  await expect(page.getByRole('dialog')).toContainText(first!.jobNumber);
  const jobs = await db.job.findMany({ where: { customerId }, include: { payments: true } });
  expect(jobs).toHaveLength(1);
  expect(jobs[0]!.payments).toHaveLength(1);
  await newJobs();
});

test('a login that ran out: log in again, and the job is waiting', async ({ page, context }) => {
  await loginAsOwner(page);
  await start(page);
  await next(page);
  await page.getByRole('button', { name: /^Carwash/ }).click();
  for (let i = 0; i < 4; i += 1) await next(page);

  await context.clearCookies();
  await page.getByRole('button', { name: t.wizard.saveJob }).click();
  const notice = page.locator('[data-sonner-toast]').filter({ hasText: t.errors.sessionExpired });
  await expect(notice).toBeVisible();
  await notice.getByRole('button', { name: t.login.submit }).click();
  await expect(page).toHaveURL(/\/login/);
  await page.fill('input[name="username"]', OWNER.username);
  await page.fill('input[name="password"]', OWNER.password);
  await page.getByRole('button', { name: t.login.submit, exact: true }).click();

  // Straight back to the step it was on.
  await expect(page).toHaveURL(/\/jobs\/new/);
  await onStep(page, t.wizard.stepReview);
  await expect(meter(page)).toHaveText(peso(carwash));
  await save(page);
  expect(await newJobs()).toHaveLength(1);
});
