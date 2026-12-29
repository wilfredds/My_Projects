/**
 * Reading what people type: amounts, dates, phone numbers.
 *
 * The first half is about one promise. An amount is read in two places, by the
 * total on the screen and by the server that saves it, and they must never
 * disagree: "1,450.50" used to be nothing on one and ₱1,450.50 on the other.
 *
 * Run with:  npm test
 */

import test from 'node:test';
import assert from 'node:assert/strict';
import { MAX_AMOUNT, computeJobTotals, parseAmount, toCentavos } from '../lib/calc.ts';
import { readRange } from '../lib/reminders.ts';
import { csvCell, toCsv } from '../lib/utils.ts';
import {
  createUserSchema,
  customerSchema,
  jobSchema,
  money,
  shopSettingsSchema,
  vehicleSchema,
} from '../lib/validation.ts';

const TYPED: [string, number][] = [
  ['1450.50', 1450.5],
  ['1,450.50', 1450.5],
  ['12,345,678.90', 12345678.9],
  ['1,450', 1450],
  ['₱1,450.50', 1450.5],
  [' ₱ 1 450.50 ', 1450.5],
  ['1450,50', 1450.5], // a comma for the decimals
  ['1.450,50', 1450.5],
  ['1,5', 1.5],
  ['.50', 0.5],
  ['5.', 5],
  ['１，４５０', 1450], // full-width digits, from a Japanese or Chinese keyboard
  ['0', 0],
  ['', 0],
  ['   ', 0],
  ['₱', 0],
];
const NOT_AMOUNTS = ['abc', '12abc', '1.2.3', '--5', '1e5', 'Infinity', '0x10', '1/2'];

test('parseAmount reads amounts the way people write them', () => {
  for (const [text, value] of TYPED) assert.equal(parseAmount(text), value, JSON.stringify(text));
  for (const text of NOT_AMOUNTS) {
    assert.ok(Number.isNaN(parseAmount(text)), `${text} is not an amount`);
  }
  assert.equal(parseAmount('-5'), -5);
});

test('a very long amount is refused at once', () => {
  // Reading it used to take four times as long for every doubling: 100,000
  // digits took seconds, and the 1 MB that one request may carry, minutes.
  for (const text of ['1'.repeat(100_000) + 'x', '1,'.repeat(50_000) + 'x', '1 '.repeat(50_000) + 'x']) {
    const start = performance.now();
    assert.ok(Number.isNaN(parseAmount(text)));
    const ms = performance.now() - start;
    assert.ok(ms < 500, `took ${ms.toFixed(0)} ms`);
  }
});

test('the screen and the server read every amount the same', () => {
  for (const [text] of TYPED) {
    const saved = money.parse(text);
    assert.equal(toCentavos(text), Math.round(saved * 100), JSON.stringify(text));
  }
});

test('the server refuses what is not an amount, with a reason that can be shown', () => {
  const reason = (value: string) => money.safeParse(value).error?.issues[0]?.message;
  assert.equal(reason('abc'), 'errors.invalidNumber');
  assert.equal(reason('-5'), 'errors.negativeNumber');
  assert.equal(reason(String(MAX_AMOUNT + 1)), 'errors.invalidNumber');
  assert.equal(reason(String(MAX_AMOUNT)), undefined);
});

test('a whole job typed with commas: the total read out is the total saved', () => {
  const typed = {
    customerId: 'c',
    vehicleId: 'v',
    date: '2026-12-01',
    services: [{ serviceName: 'Overhaul', price: '12,500' }],
    parts: [{ partName: 'Piston ring', quantity: '4', unitPrice: '1,450.50' }],
    laborCharge: '₱ 3,000',
    expenses: '',
    discount: '1,000.00',
    amountPaid: '10,000',
  };
  const onScreen = computeJobTotals(typed);
  const saved = computeJobTotals(jobSchema.parse(typed));
  assert.equal(onScreen.total, 12500 + 4 * 1450.5 + 3000 - 1000);
  assert.deepEqual(saved, onScreen);
});

/* ------------------------------------------------- what a job may not be */

const job = {
  customerId: 'c',
  vehicleId: 'v',
  date: '2026-12-01',
  services: [{ serviceName: 'Carwash', price: '250' }],
};
const refused = (over: Record<string, unknown>): Record<string, string> =>
  Object.fromEntries(
    (jobSchema.safeParse({ ...job, ...over }).error?.issues ?? []).map((i) => [
      i.path.join('.'),
      i.message,
    ]),
  );

test('no more can be paid than the job costs, and no more taken off', () => {
  assert.deepEqual(refused({ amountPaid: '250' }), {});
  assert.deepEqual(refused({ amountPaid: '250.01' }), { amountPaid: 'errors.amountPaidTooHigh' });
  assert.deepEqual(refused({ amountPaid: '1,000' }), { amountPaid: 'errors.amountPaidTooHigh' });
  assert.deepEqual(refused({ discount: '251' }), { discount: 'errors.discountTooHigh' });
  // A job given away: all of it taken off, nothing paid.
  assert.deepEqual(refused({ discount: '250' }), {});
});

test('a job has something in it', () => {
  const [message] = Object.values(refused({ services: [], parts: [] }));
  assert.equal(message, 'errors.jobEmpty');
  assert.deepEqual(refused({ services: [], laborCharge: '300' }), {});
  // A service done for free is still a job.
  assert.deepEqual(refused({ services: [{ serviceName: 'Tingin lang', price: '0' }] }), {});
});

test('a date that was cleared, or cannot be, is refused and never becomes today', () => {
  for (const date of ['', '   ', '2026-02-30', 'kahapon']) {
    assert.deepEqual(refused({ date }), { date: 'errors.invalidDate' }, JSON.stringify(date));
  }
  assert.equal(jobSchema.parse(job).date.toISOString(), '2026-12-01T00:00:00.000Z');
});

test('quantities are whole numbers of at least one', () => {
  const part = (quantity: string) =>
    refused({ parts: [{ partName: 'Oil', quantity, unitPrice: '400' }] })['parts.0.quantity'];
  assert.equal(part('4'), undefined);
  assert.equal(part('2.5'), 'errors.wholeNumber');
  assert.equal(part('0'), 'errors.quantityMin');
});

/* ------------------------------------------------------ optional fields */

test('a field that was cleared is emptied; one that was not sent is left alone', () => {
  const cleared = customerSchema.parse({ fullName: 'Ana', phone: '', address: '  ', notes: '' });
  assert.deepEqual(cleared, { fullName: 'Ana', phone: null, address: null, notes: null });
  assert.equal(customerSchema.parse({ fullName: 'Ana' }).phone, undefined);

  const car = vehicleSchema.parse({ customerId: 'c', plateNumber: 'abc 123', year: '', color: '' });
  assert.equal(car.plateNumber, 'ABC 123');
  assert.equal(car.year, null);
  assert.equal(car.color, null);

  const shop = shopSettingsSchema.parse({ name: 'T', address: 'A', phone: '1', email: '', tin: '' });
  assert.equal(shop.email, null);
  assert.equal(shop.tin, null);
});

test('each refusal says which rule it was', () => {
  const first = (r: { error?: { issues: { message: string }[] } }) => r.error?.issues[0]?.message;
  const car = { customerId: 'c', plateNumber: 'ABC 123' };
  assert.equal(first(vehicleSchema.safeParse({ ...car, year: '20188' })), 'errors.invalidYear');
  assert.equal(first(vehicleSchema.safeParse({ ...car, year: 'luma' })), 'errors.invalidYear');
  assert.equal(first(customerSchema.safeParse({ fullName: 'x'.repeat(121) })), 'errors.tooLong');

  const shop = { name: 'T', address: 'A', phone: '1' };
  assert.equal(first(shopSettingsSchema.safeParse({ ...shop, email: 'mali' })), 'errors.invalidEmail');

  const staff = { name: 'Niño', password: 'Abcdef#2026', role: 'STAFF' };
  for (const username of ['niño', 'jo', 'may espasyo']) {
    assert.equal(first(createUserSchema.safeParse({ ...staff, username })), 'users.usernameRule');
  }
  assert.ok(createUserSchema.safeParse({ ...staff, username: 'nino.2026' }).success);
});

/* ----------------------------------------------------- dates and exports */

test('a range of dates typed backwards is put in order', () => {
  assert.deepEqual(readRange('2026-12-31', '2026-12-01'), { from: '2026-12-01', to: '2026-12-31' });
  assert.deepEqual(readRange('2026-12-01', '2026-12-31'), { from: '2026-12-01', to: '2026-12-31' });
  assert.deepEqual(readRange('2026-12-01', '2026-12-01'), { from: '2026-12-01', to: '2026-12-01' });
  // Not dates: as if left blank.
  assert.deepEqual(readRange('2026-02-30', undefined), { from: null, to: null });
  assert.deepEqual(readRange('', '2026-12-31'), { from: null, to: '2026-12-31' });
});

test('nothing typed into the app runs as a formula in the exported spreadsheet', () => {
  assert.equal(csvCell('=1+1'), "'=1+1");
  assert.equal(csvCell('@SUM(A1)'), "'@SUM(A1)");
  assert.equal(csvCell('+63 917'), "'+63 917");
  assert.equal(csvCell('=HYPERLINK("http://x","y")'), '"\'=HYPERLINK(""http://x"",""y"")"');
  // Amounts stay numbers, below zero too.
  assert.equal(csvCell('-750.00'), '-750.00');
  assert.equal(csvCell(1450.5), '1450.5');
  assert.equal(toCsv(['A', 'B'], [['x, y', null]]), 'A,B\r\n"x, y",');
});
