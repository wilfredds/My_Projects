/**
 * How much paper a receipt takes, printed from the browser — and what it says
 * about a job that was once paid for more than it cost.
 *
 * Most shops here print on short bond (8.5 × 11 in), some on A4. An ordinary
 * job has to come out on one sheet of either: the sizes that suit a phone
 * screen put the total on a second sheet, and the last line on a third.
 *
 * tests/receipt-pdf.test.ts does the same for the PDF.
 */
import type { Page } from '@playwright/test';
import { test, expect } from './fixtures';
import { t, db, RUN, loginAsOwner, peso } from './helpers';
import { computeJobTotals, computeLineTotal } from '../lib/calc';

const tag = `print-${RUN}`;

/** A job with everything a receipt can show filled in. */
async function makeJob(services: number, parts: number, ownerId: string) {
  const lines = {
    services: Array.from({ length: services }, (_, i) => ({ serviceName: `Serbisyo ${i + 1}`, price: 850 })),
    parts: Array.from({ length: parts }, (_, i) => ({
      partName: `Piyesa ${i + 1} — harap at likod, Bendix`,
      quantity: 2,
      unitPrice: 1450.5,
      lineTotal: computeLineTotal(2, 1450.5),
    })),
  };
  const money = { laborCharge: 1500, expenses: 200, discount: 350.75, amountPaid: 5000 };
  const { subtotal, total, amountPaid, balance, status } = computeJobTotals({ ...lines, ...money });
  await db.job.create({
    data: {
      id: `${tag}-${services}-${parts}`,
      jobNumber: `PRINT-${RUN}-${services}-${parts}`,
      customerId: tag,
      vehicleId: tag,
      mechanicId: ownerId,
      createdById: ownerId,
      date: new Date('2026-01-12T00:00:00Z'),
      ...money,
      subtotal,
      total,
      amountPaid,
      balance,
      status,
      paymentMethod: 'CASH',
      notes: 'Balikan ang preno sa susunod. Manipis na ang likod.',
      odometerKm: 87450,
      nextVisitOn: new Date('2026-04-12T00:00:00Z'),
      nextVisitKm: 92450,
      services: { create: lines.services },
      parts: { create: lines.parts },
    },
  });
}

test.beforeAll(async () => {
  const owner = await db.user.findFirstOrThrow({ where: { role: 'ADMIN', isActive: true } });
  await db.customer.create({
    data: {
      id: tag,
      fullName: "Ma. Concepción 'Connie' Peñaflor-Villanueva",
      phone: '+63 917 123 4567',
      createdById: owner.id,
      vehicles: {
        create: { id: tag, plateNumber: `PRT ${RUN.slice(-4)}`, make: 'Toyota', model: 'Innova', year: 2018, color: 'Abo' },
      },
    },
  });
  await makeJob(5, 6, owner.id);
  await makeJob(20, 25, owner.id);
});

test.afterAll(async () => {
  await db.job.deleteMany({ where: { customerId: tag } });
  await db.customer.deleteMany({ where: { id: tag } });
});

async function sheets(page: Page, format: 'A4' | 'Letter'): Promise<number> {
  const pdf = await page.pdf({ format });
  return (pdf.toString('latin1').match(/\/Type\s*\/Page(?![s\w])/g) ?? []).length;
}

test('five services and six parts print on one sheet, of A4 or short bond', async ({ page }) => {
  await loginAsOwner(page);
  // From the print view, and from the job's own page with Ctrl+P.
  for (const path of [`/jobs/${tag}-5-6/print`, `/jobs/${tag}-5-6`]) {
    await page.goto(path);
    const receipt = page.locator('.receipt-sheet');
    await expect(receipt).toContainText('Piyesa 6');
    await expect(receipt.locator('.grand-total')).toHaveText(peso(5 * 850 + 6 * 2901 + 1700 - 350.75));
    await expect(receipt).toContainText(t.receipt.notOfficial);
    expect(await sheets(page, 'A4'), `${path} on A4`).toBe(1);
    expect(await sheets(page, 'Letter'), `${path} on short bond`).toBe(1);
  }
});

test('a very long job runs on to a second sheet, and no further', async ({ page }) => {
  await loginAsOwner(page);
  await page.goto(`/jobs/${tag}-20-25/print`);
  expect(await sheets(page, 'A4')).toBe(2);
  expect(await sheets(page, 'Letter')).toBe(2);
});

test('a job once paid for too much: no minus anywhere, and it pays off nobody else', async ({ page }) => {
  // The app refuses this now. Shops have such records from before it did.
  const owner = await db.user.findFirstOrThrow({ where: { role: 'ADMIN', isActive: true } });
  const day = '2026-01-12';
  await db.job.create({
    data: {
      id: `${tag}-over`,
      jobNumber: `PRINT-${RUN}-over`,
      customerId: tag,
      vehicleId: tag,
      createdById: owner.id,
      date: new Date(`${day}T00:00:00Z`),
      subtotal: 850,
      total: 850,
      amountPaid: 5000,
      balance: -4150,
      status: 'PAID',
      paymentMethod: 'CASH',
      services: { create: { serviceName: 'Oil Change', price: 850 } },
    },
  });
  /** What the other jobs still owe, with nothing taken off. */
  const owed = async (where: object) =>
    Number(
      (await db.job.aggregate({ _sum: { balance: true }, where: { deletedAt: null, balance: { gt: 0 }, ...where } }))
        ._sum.balance,
    );
  const thatDay = await owed({ date: new Date(`${day}T00:00:00Z`) });
  expect(thatDay).toBeGreaterThan(0);
  const minus = /[-−]\s?₱/;

  await loginAsOwner(page);
  await page.goto(`/jobs/${tag}-over`);
  const receipt = page.locator('.receipt-sheet');
  await expect(receipt).toContainText(t.receipt.overpaid);
  await expect(receipt).toContainText(peso(4150));
  await expect(receipt).not.toContainText(t.receipt.balance);
  await expect(page.locator('main')).not.toContainText(minus);

  for (const [path, label, amount] of [
    [`/reports?from=${day}&to=${day}`, t.reports.outstanding, thatDay],
    [`/reports/day?date=${day}`, t.closing.newDebt, thatDay],
    [`/customers/${tag}`, t.job.balance, await owed({ customerId: tag })],
  ] as const) {
    await page.goto(path);
    const line = page.locator('main dl > *').filter({ hasText: label }).first();
    await expect(line, path).toContainText(peso(amount));
  }

  // Opened to be corrected, the form says what to do, and the bar below it says
  // the same: change, not a customer who owes a minus.
  await page.goto(`/jobs/${tag}-over/edit`);
  await expect(page.locator('#overpaid')).toContainText(peso(4150));
  await expect(page.locator('.total-bar')).toContainText(peso(4150));
  await expect(page.locator('.total-bar')).not.toContainText(minus);
});
