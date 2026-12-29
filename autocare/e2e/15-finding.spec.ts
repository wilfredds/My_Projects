/**
 * Finding a customer the way people type: no ñ, no space in the plate, +63 or
 * 0 on the phone number. And being asked before the same person or the same
 * car is recorded twice, which is what happens when they are not found.
 */
import type { Page } from '@playwright/test';
import { test, expect } from './fixtures';
import { t, db, RUN, loginAsOwner, toast } from './helpers';

const digits = String(Date.now()).slice(-7);
const name = `Ma. Niña Peñaranda ${RUN}`;
const other = `Berto Iba ${RUN}`;
const plate = `ÑAN ${RUN.slice(-4)}`.replace('Ñ', 'N');
const phone = `+63 917 ${digits.slice(0, 3)} ${digits.slice(3)}`;
let customerId = '';
let otherId = '';
let jobId = '';

test.beforeAll(async () => {
  const owner = await db.user.findFirstOrThrow({ where: { role: 'ADMIN', isActive: true } });
  const customer = await db.customer.create({
    data: {
      fullName: name,
      phone,
      createdById: owner.id,
      vehicles: { create: { plateNumber: plate, make: 'Kia', model: 'Picanto' } },
    },
    include: { vehicles: true },
  });
  customerId = customer.id;
  otherId = (await db.customer.create({ data: { fullName: other, createdById: owner.id } })).id;
  const job = await db.job.create({
    data: {
      jobNumber: `HANAP-${RUN}`,
      customerId,
      vehicleId: customer.vehicles[0]!.id,
      createdById: owner.id,
      date: new Date('2026-01-16T00:00:00Z'),
      subtotal: 250,
      total: 250,
      amountPaid: 0,
      balance: 250,
      status: 'UNPAID',
      services: { create: { serviceName: 'Carwash', price: 250 } },
    },
  });
  jobId = job.id;
});

test.afterAll(async () => {
  const mine = { customerId: { in: [customerId, otherId] } };
  await db.job.deleteMany({ where: mine });
  await db.vehicle.deleteMany({ where: mine });
  await db.customer.deleteMany({ where: { fullName: { contains: RUN } } });
});

/** The ways each of them gets typed. */
const byName = [`penaranda ${RUN}`, `${RUN} NINA`];
const byPlate = [plate.replace(' ', ''), plate.toLowerCase().replace(' ', '-')];
const byPhone = [`0917${digits}`, `0917 ${digits.slice(0, 3)} ${digits.slice(3)}`];

test('found by name, plate or phone, on every list', async ({ page }) => {
  await loginAsOwner(page);
  const lists: [string, string][] = [
    ['/customers', `a[href="/customers/${customerId}"]`],
    ['/vehicles', `main li:has-text("${plate}")`],
    ['/jobs', `a[href="/jobs/${jobId}"]`],
  ];
  for (const [path, row] of lists) {
    for (const q of [...byName, ...byPlate, ...byPhone]) {
      await page.goto(`${path}?q=${encodeURIComponent(q)}`);
      await expect(page.locator(row).first(), `${path} — ${q}`).toBeVisible();
    }
  }

  // And in the wizard, where not finding someone means recording them again.
  await page.goto('/jobs/new');
  const search = page.getByLabel(t.wizard.customerSearch);
  for (const q of [...byName, ...byPlate, ...byPhone]) {
    await search.fill(q);
    await expect(page.getByRole('button', { name: new RegExp(name) }), `wizard — ${q}`).toBeVisible();
  }
  await search.fill(`walang ${RUN}`);
  await expect(page.getByText(t.wizard.customerNoResults)).toBeVisible();
});

async function addCustomer(page: Page, fullName: string) {
  await page.goto('/customers');
  await page.getByRole('button', { name: t.customers.add }).first().click();
  await page.locator('#cf-name').fill(fullName);
  await page.getByRole('dialog').getByRole('button', { name: t.common.save }).click();
}

test('the same name again: asked first, and only saved on "ibang tao ito"', async ({ page }) => {
  await loginAsOwner(page);
  await addCustomer(page, `ma nina PENARANDA ${RUN}`);
  const question = page.getByRole('alertdialog');
  await expect(question).toContainText(t.customers.nameExistsTitle);
  await expect(question).toContainText(name);
  await question.getByRole('button', { name: t.customers.nameExistsCancel }).click();
  expect(await db.customer.count({ where: { fullName: { contains: RUN } } })).toBe(2);

  await addCustomer(page, `ma nina PENARANDA ${RUN}`);
  await question.getByRole('button', { name: t.customers.nameExistsConfirm }).click();
  await toast(page, t.customers.created);
  expect(await db.customer.count({ where: { fullName: { contains: RUN } } })).toBe(3);
});

test('a plate already recorded: whose it is, before it is recorded again', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto('/vehicles');
  await page.getByRole('button', { name: t.vehicles.add }).first().click();
  const form = page.getByRole('dialog');
  await form.locator('#vf-owner').click();
  await page.getByRole('option', { name: new RegExp(other) }).click();
  await form.locator('#vf-plate').fill(plate.replace(' ', '').toLowerCase());
  await form.getByRole('button', { name: t.common.save }).click();
  const question = page.getByRole('alertdialog');
  await expect(question).toContainText(name);
  await question.getByRole('button', { name: t.vehicles.plateExistsCancel }).click();
  expect(await db.vehicle.count({ where: { customerId: otherId } })).toBe(0);

  // Sold to somebody else, say: it can still be recorded.
  await form.getByRole('button', { name: t.common.save }).click();
  await question.getByRole('button', { name: t.vehicles.plateExistsConfirm }).click();
  await toast(page, t.vehicles.created);
  expect(await db.vehicle.count({ where: { customerId: otherId } })).toBe(1);
});

test('a phone number that is cleared is gone', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto(`/customers/${customerId}`);
  await page.getByRole('button', { name: t.common.edit }).first().click();
  await page.locator('#cf-phone').fill('');
  await page.getByRole('dialog').getByRole('button', { name: t.common.save }).click();
  await toast(page, t.customers.updated);
  await expect(page.getByText(phone)).toHaveCount(0);
  expect((await db.customer.findUniqueOrThrow({ where: { id: customerId } })).phone).toBeNull();
});
