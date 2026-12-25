/**
 * How much paper a receipt takes, printed from the browser.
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
