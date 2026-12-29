/**
 * A new job is dated the shop's day, whatever the device's clock says.
 *
 * The phone or computer recording the job may be set to another timezone (or
 * simply be wrong). The date must still be the shop's calendar day — the same
 * "today" the dashboard, Singilin and the daily closing use — or a job
 * recorded early in the morning lands on yesterday.
 */
import { test, expect } from './fixtures';
import { t, db, RUN, loginAsOwner } from './helpers';
import { addDays, dateToYmd, shopToday } from '../lib/reminders';

/** The calendar date right now in a timezone, as YYYY-MM-DD. */
function dateIn(timeZone: string): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date());
}

// A device timezone that is on a different calendar day from the shop right
// now. American Samoa is 19 hours behind Manila and Kiritimati 6 hours ahead,
// so at any moment at least one of them is on another date.
const today = shopToday();
const deviceZone =
  ['Pacific/Pago_Pago', 'Pacific/Kiritimati'].find((zone) => dateIn(zone) !== today) ??
  'Pacific/Pago_Pago';

test.use({ timezoneId: deviceZone });

const name = `Dayo Orasan ${RUN}`;
let customerId = '';

test.beforeAll(async () => {
  const owner = await db.user.findFirstOrThrow({ where: { role: 'ADMIN', isActive: true } });
  const customer = await db.customer.create({
    data: {
      fullName: name,
      createdById: owner.id,
      vehicles: { create: { plateNumber: `ORS ${RUN.slice(-4)}`, make: 'Honda', model: 'City' } },
    },
  });
  customerId = customer.id;
});

test.afterAll(async () => {
  await db.job.deleteMany({ where: { customerId } });
  await db.customer.deleteMany({ where: { id: customerId } });
});

test('a job recorded on a device in another timezone is dated the shop’s day', async ({ page }) => {
  // The premise: this browser really is on a different date from the shop.
  const deviceDate = await page.evaluate(() => {
    const now = new Date();
    return new Date(now.getTime() - now.getTimezoneOffset() * 60_000).toISOString().slice(0, 10);
  });
  expect(deviceDate).not.toBe(today);

  await loginAsOwner(page);
  await page.goto(`/customers/${customerId}`);
  await page.getByRole('link', { name: t.nav.newJob }).click();
  await page.getByRole('button', { name: t.common.next }).click();
  await page.getByRole('button', { name: /^Carwash/ }).click();
  for (let i = 0; i < 4; i++) await page.getByRole('button', { name: t.common.next }).click();
  await page.getByRole('button', { name: t.wizard.saveJob }).click();
  await page.getByRole('dialog').getByRole('link', { name: t.wizard.viewJob }).click();
  await expect(page).toHaveURL(/\/jobs\/c/);

  const job = await db.job.findFirstOrThrow({ where: { customerId } });
  expect(dateToYmd(job.date)).toBe(today);

  // So an unpaid job recorded just now is owed "since today" on Singilin.
  await page.goto('/collect');
  await expect(page.locator('li').filter({ hasText: name }).first()).toContainText(
    t.collect.sinceToday,
  );
});

test('the report shortcuts mean the shop’s today, and dates typed backwards still work', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto('/reports');
  await page.getByRole('button', { name: t.reports.presetToday }).click();
  await expect(page).toHaveURL(new RegExp(`from=${today}&to=${today}$`));
  await expect(page.locator('#report-from')).toHaveValue(today);

  await page.getByRole('button', { name: t.reports.presetWeek }).click();
  await expect(page).toHaveURL(new RegExp(`from=${addDays(today, -6)}&to=${today}$`));

  // From later, to earlier: the same days, not an empty report.
  await page.locator('#report-from').fill(today);
  await page.locator('#report-to').fill(addDays(today, -3));
  await page.getByRole('button', { name: t.common.apply }).click();
  await expect(page).toHaveURL(new RegExp(`from=${addDays(today, -3)}&to=${today}$`));
  await expect(page.locator('#report-from')).toHaveValue(addDays(today, -3));
  await expect(page.locator('#report-to')).toHaveValue(today);
});
