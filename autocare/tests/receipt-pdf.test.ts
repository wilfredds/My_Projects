/**
 * How many sheets of paper the PDF receipt takes, and what it says is owed.
 *
 * Nearly every receipt used to print a second page holding one line, "hindi
 * opisyal na resibo ng BIR". A shop that prints ten a day notices.
 *
 * Run with:  npm test
 */

import test from 'node:test';
import assert from 'node:assert/strict';
import { createElement, type ReactElement, type ReactNode } from 'react';
import { renderToBuffer } from '@react-pdf/renderer';
import { computeJobTotals, computeLineTotal } from '../lib/calc.ts';
import type { SerializedJob } from '../lib/jobs.ts';
import { ReceiptPdf, type ReceiptLabels } from '../lib/pdf/receipt-pdf.tsx';
import type { ShopInfo } from '../lib/settings.ts';
import fil from '../messages/fil.json';

/** A 1×1 PNG: what matters is that a logo takes up its place on the page. */
const LOGO =
  'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

// Everything a shop can fill in, so this is the longest header and footer.
const shop: ShopInfo = {
  name: 'HI-OCTEN CAR CARE SERVICES',
  address: 'Blk 4 Lot 3, Villa Acacia St., Bayview Subd., Amaya I, Tanza, Cavite (going Starfish Beach)',
  phone: '0998 980 0388',
  email: 'shop@example.com',
  footer: 'Salamat po! Balik kayo ulit.',
  tin: '123-456-789-000',
  accent: 'kahel',
  logo: LOGO,
};

const labels = {
  ...fil.receipt,
  paymentMethodValue: fil.job.method_CASH,
  status: fil.job.status,
  statusValue: fil.job.status_PARTIAL,
  nextVisitKm: 'o sa 92,450 km, alinman ang mauna',
} as unknown as ReceiptLabels;

function jobWith(serviceCount: number, partCount: number): SerializedJob {
  const services = Array.from({ length: serviceCount }, (_, i) => ({
    id: `s${i}`,
    serviceName: `Serbisyo ${i + 1}`,
    price: 850,
    serviceId: null,
  }));
  const parts = Array.from({ length: partCount }, (_, i) => ({
    id: `p${i}`,
    partName: `Piyesa ${i + 1} — harap at likod, Bendix`,
    quantity: 2,
    unitPrice: 1450.5,
    lineTotal: computeLineTotal(2, 1450.5),
  }));
  const money = { laborCharge: 1500, expenses: 200, discount: 350.75, amountPaid: 5000 };
  return {
    id: 'j',
    jobNumber: 'JOB-2026-0001',
    date: '2026-12-12T00:00:00.000Z',
    ...computeJobTotals({ ...money, services, parts }),
    paymentMethod: 'CASH',
    notes: 'Balikan ang preno sa susunod. Manipis na ang likod.',
    createdAt: '2026-12-12T03:00:00.000Z',
    odometerKm: 87450,
    nextVisitOn: '2027-03-12',
    nextVisitKm: 92450,
    reminderDoneAt: null,
    customer: {
      id: 'c',
      fullName: "Ma. Concepción 'Connie' Peñaflor",
      phone: '+63 917 123 4567',
      address: null,
    },
    vehicle: {
      id: 'v',
      plateNumber: 'NBC 1234',
      make: 'Toyota',
      model: 'Innova',
      year: 2018,
      color: 'Abo',
    },
    mechanic: { id: 'm', name: 'Benjamin Cruz' },
    createdBy: null,
    parts,
    services,
  };
}

async function pages(job: SerializedJob): Promise<number> {
  const element = createElement(ReceiptPdf, { job, shop, labels, intlTag: 'fil-PH' });
  const pdf = await renderToBuffer(element as Parameters<typeof renderToBuffer>[0]);
  return (pdf.toString('latin1').match(/\/Type\s*\/Page(?![s\w])/g) ?? []).length;
}

test('an ordinary job is one page: five services and six parts, with everything filled in', async () => {
  assert.equal(await pages(jobWith(1, 0)), 1);
  assert.equal(await pages(jobWith(5, 6)), 1);
});

test('a long one runs on to a second page instead of being cut', async () => {
  assert.equal(await pages(jobWith(20, 25)), 2);
});

/** Everything a component prints, as one line of text. */
function printed(node: ReactNode): string {
  if (node == null || typeof node === 'boolean') return '';
  if (typeof node === 'string' || typeof node === 'number') return String(node);
  if (Array.isArray(node)) return node.map(printed).join('');
  const { type, props } = node as ReactElement<{ children?: ReactNode }>;
  if (typeof type === 'function') return printed((type as (p: unknown) => ReactNode)(props));
  return `${printed(props.children)} `;
}

test('a job paid for more than it cost says so, instead of owing a minus', () => {
  const receiptOf = (amountPaid: number) => {
    const job = jobWith(1, 0);
    return printed(
      createElement(ReceiptPdf, {
        job: { ...job, ...computeJobTotals({ services: job.services, amountPaid }) },
        shop,
        labels,
        intlTag: 'fil-PH',
      }),
    ).replace(/\s+/g, ' ');
  };
  const { balance, overpaid } = fil.receipt;

  const over = receiptOf(5000);
  assert.match(over, new RegExp(`${overpaid} PHP 4,150\\.00`));
  assert.ok(!over.includes(balance), 'nothing is owed, so nothing says it is');
  // No minus before an amount, and no ₱: the PDF's font has no such letter.
  assert.doesNotMatch(over, /[-−]\s*PHP|₱/);

  for (const [paid, left] of [[850, '0.00'], [300, '550.00']] as const) {
    const usual = receiptOf(paid);
    assert.match(usual, new RegExp(`${balance} PHP ${left}`));
    assert.ok(!usual.includes(overpaid));
  }
});
