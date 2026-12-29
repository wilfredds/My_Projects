/**
 * Two people, one job. The edit screen is open on one phone when the customer
 * pays at the counter on the other. Saving the edit used to put the old "amount
 * paid" back, and the payment just taken was quietly cancelled.
 */
import { test, expect } from './fixtures';
import { t, db, RUN, loginAsOwner, toast, peso } from './helpers';

const name = `Dalawang Telepono ${RUN}`;
let customerId = '';
let jobId = '';

test.beforeAll(async () => {
  const owner = await db.user.findFirstOrThrow({ where: { role: 'ADMIN', isActive: true } });
  const customer = await db.customer.create({
    data: {
      fullName: name,
      createdById: owner.id,
      vehicles: { create: { plateNumber: `DLW ${RUN.slice(-4)}`, make: 'Nissan', model: 'Navara' } },
    },
    include: { vehicles: true },
  });
  customerId = customer.id;
  const job = await db.job.create({
    data: {
      jobNumber: `DALAWA-${RUN}`,
      customerId,
      vehicleId: customer.vehicles[0]!.id,
      createdById: owner.id,
      date: new Date('2026-01-15T00:00:00Z'),
      subtotal: 1500,
      total: 1500,
      amountPaid: 0,
      balance: 1500,
      status: 'UNPAID',
      services: { create: { serviceName: 'Wheel alignment', price: 1500 } },
    },
  });
  jobId = job.id;
});

test.afterAll(async () => {
  await db.job.deleteMany({ where: { customerId } });
  await db.customer.deleteMany({ where: { id: customerId } });
});

test('an edit screen opened before a payment cannot undo it', async ({ page, context }) => {
  await loginAsOwner(page);
  await page.goto(`/jobs/${jobId}/edit`);
  await page.locator('#job-notes').fill('Balikan ang gulong');

  // Meanwhile, at the counter.
  const counter = await context.newPage();
  await counter.goto(`/jobs/${jobId}`);
  await counter.getByRole('button', { name: /^Tumanggap ng bayad/ }).click();
  await counter.locator('#rp-amount').fill('1,000');
  await counter.getByRole('dialog').getByRole('button', { name: t.payments.save }).click();
  await toast(counter, `Natanggap na ang bayad. Kulang pa: ${peso(500)}`);
  await counter.close();

  await page.getByRole('button', { name: t.common.save, exact: true }).click();
  const notice = page.locator('[data-sonner-toast]').filter({ hasText: t.errors.jobChanged });
  await expect(notice).toBeVisible();
  let job = await db.job.findUniqueOrThrow({ where: { id: jobId } });
  expect([Number(job.amountPaid), job.notes]).toEqual([1000, null]);

  // The way out is on the message: load it again, with the payment in it.
  await notice.getByRole('button', { name: t.common.refresh }).click();
  await expect(page.locator('#amount-paid')).toHaveValue('1000.00');
  await page.locator('#job-notes').fill('Balikan ang gulong');
  await page.getByRole('button', { name: t.common.save, exact: true }).click();
  await toast(page, t.jobs.updated);
  await expect(page).toHaveURL(new RegExp(`/jobs/${jobId}$`));

  job = await db.job.findUniqueOrThrow({ where: { id: jobId } });
  expect([Number(job.amountPaid), Number(job.balance), job.notes]).toEqual([1000, 500, 'Balikan ang gulong']);
  const payments = await db.payment.findMany({ where: { jobId } });
  expect(payments.map((p) => [p.kind, Number(p.amount)])).toEqual([['COLLECTED', 1000]]);
});

test('changes not saved yet are still there after a refresh, and can be thrown away', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto(`/jobs/${jobId}/edit`);
  await page.locator('#job-notes').fill('Hindi pa tapos ito');
  await page.reload();
  await expect(page.getByText(t.jobs.editsResumed)).toBeVisible();
  await expect(page.locator('#job-notes')).toHaveValue('Hindi pa tapos ito');

  await page.getByRole('button', { name: t.jobs.editsDiscard }).click();
  await expect(page.locator('#job-notes')).toHaveValue('Balikan ang gulong');
  await page.reload();
  await expect(page.locator('#job-notes')).toHaveValue('Balikan ang gulong');
  await expect(page.getByText(t.jobs.editsResumed)).toHaveCount(0);
});
