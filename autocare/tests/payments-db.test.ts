/**
 * The payment ledger against a real database: what is written when a job is
 * recorded, edited or paid later, that two people cannot over-collect the
 * same job, and that income counts money on the day it arrived.
 *
 * Needs a running database (DATABASE_URL). Run with:
 *   npx tsx tests/payments-db.test.ts
 *
 * Other rows in the database may have payments too, so every income check is
 * a before/after difference over this test's own dates.
 */

import assert from 'node:assert/strict';
import { PrismaClient } from '@prisma/client';
import {
  dayClosing,
  incomeBetween,
  receivePayment,
  recordPaymentForNewJob,
  syncPaymentsAfterEdit,
} from '../lib/payments.ts';
import { dateToYmd, ymdToDate } from '../lib/reminders.ts';
import { newRequestId } from '../lib/request-id.ts';
import { decimalToNumber } from '../lib/utils.ts';

const prisma = new PrismaClient();
const P = 'test-pay';
// Dates far from today, so nothing else in the database lands on them.
const JOB_DAY = '2031-03-10';
const LATER = '2031-03-14';
const MOVED = '2031-03-11';

let passed = 0;
let failed = 0;

async function check(name: string, fn: () => Promise<void> | void) {
  try {
    await fn();
    passed += 1;
    console.log(`  ok   ${name}`);
  } catch (error) {
    failed += 1;
    console.log(`  FAIL ${name}`);
    console.log(`       ${error instanceof Error ? error.message : String(error)}`);
  }
}

async function cleanUp() {
  await prisma.job.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.vehicle.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.customer.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.user.deleteMany({ where: { username: { in: [P, `${P}-2`] } } });
}

let userId = '';
let n = 0;

/** A ₱1,000.00 job (one service) with nothing paid yet. */
async function owedJob(day = JOB_DAY) {
  n += 1;
  return prisma.job.create({
    data: {
      id: `${P}-job-${n}`,
      jobNumber: `${P.toUpperCase()}-${n}`,
      customerId: `${P}-customer`,
      vehicleId: `${P}-vehicle`,
      date: ymdToDate(day),
      subtotal: '1000.00',
      total: '1000.00',
      amountPaid: '0.00',
      balance: '1000.00',
      status: 'UNPAID',
      createdById: userId,
      services: { create: { serviceName: 'Tune-up', price: '1000.00' } },
    },
  });
}

async function ledger(jobId: string) {
  const rows = await prisma.payment.findMany({ where: { jobId }, orderBy: { createdAt: 'asc' } });
  return rows.map((r) => ({
    amount: decimalToNumber(r.amount),
    kind: r.kind,
    on: dateToYmd(r.receivedOn),
    method: r.method,
  }));
}

async function addsUp(jobId: string) {
  const job = await prisma.job.findUniqueOrThrow({ where: { id: jobId } });
  const sum = (await ledger(jobId)).reduce((s, p) => s + Math.round(p.amount * 100), 0);
  assert.equal(sum, Math.round(decimalToNumber(job.amountPaid) * 100), 'payments must add up to amountPaid');
}

async function main() {
  console.log('\nPayment ledger\n');
  await cleanUp();

  const user = await prisma.user.create({
    data: { name: 'Payment Test', username: P, passwordHash: 'x', role: 'STAFF' },
  });
  userId = user.id;
  await prisma.customer.create({
    data: { id: `${P}-customer`, fullName: 'Payment Test Customer', createdById: userId },
  });
  await prisma.vehicle.create({
    data: { id: `${P}-vehicle`, customerId: `${P}-customer`, plateNumber: 'PAY 1' },
  });

  await check('money paid with a new job is one payment, on the job’s date', async () => {
    const job = await owedJob();
    await prisma.$transaction(async (tx) => {
      await tx.job.update({ where: { id: job.id }, data: { amountPaid: '400.00', balance: '600.00', status: 'PARTIAL' } });
      await recordPaymentForNewJob(tx, { jobId: job.id, amountPaid: 400, method: 'CASH', jobDate: job.date, userId });
    });
    assert.deepEqual(await ledger(job.id), [{ amount: 400, kind: 'WITH_JOB', on: JOB_DAY, method: 'CASH' }]);
    await addsUp(job.id);
  });

  await check('nothing paid, nothing written', async () => {
    const job = await owedJob();
    await prisma.$transaction((tx) =>
      recordPaymentForNewJob(tx, { jobId: job.id, amountPaid: 0, method: null, jobDate: job.date, userId }),
    );
    assert.deepEqual(await ledger(job.id), []);
  });

  await check('an edit that changes the amount paid adds the difference, dated that day', async () => {
    const job = await owedJob();
    await prisma.$transaction(async (tx) => {
      await tx.job.update({ where: { id: job.id }, data: { amountPaid: '300.00' } });
      await recordPaymentForNewJob(tx, { jobId: job.id, amountPaid: 300, method: 'CASH', jobDate: job.date, userId });
    });
    // Raised to 1,000 on a later day…
    await prisma.$transaction(async (tx) => {
      await tx.job.update({ where: { id: job.id }, data: { amountPaid: '1000.00' } });
      await syncPaymentsAfterEdit(tx, {
        jobId: job.id,
        before: { amountPaid: 300, date: job.date, method: 'CASH' },
        after: { amountPaid: 1000, date: job.date, method: 'CASH' },
        userId,
        today: LATER,
      });
    });
    // …then corrected down to 900.
    await prisma.$transaction(async (tx) => {
      await tx.job.update({ where: { id: job.id }, data: { amountPaid: '900.00' } });
      await syncPaymentsAfterEdit(tx, {
        jobId: job.id,
        before: { amountPaid: 1000, date: job.date, method: 'CASH' },
        after: { amountPaid: 900, date: job.date, method: 'CASH' },
        userId,
        today: LATER,
      });
    });
    assert.deepEqual(
      (await ledger(job.id)).map((p) => [p.kind, p.amount, p.on]),
      [
        ['WITH_JOB', 300, JOB_DAY],
        ['ADJUSTMENT', 700, LATER],
        ['ADJUSTMENT', -100, LATER],
      ],
    );
    await addsUp(job.id);
  });

  await check('moving the job’s date moves the money that came with it', async () => {
    const job = await owedJob();
    await prisma.$transaction(async (tx) => {
      await tx.job.update({ where: { id: job.id }, data: { amountPaid: '1000.00' } });
      await recordPaymentForNewJob(tx, { jobId: job.id, amountPaid: 1000, method: 'CASH', jobDate: job.date, userId });
    });
    await prisma.$transaction(async (tx) => {
      await tx.job.update({ where: { id: job.id }, data: { date: ymdToDate(MOVED), paymentMethod: 'GCASH' } });
      await syncPaymentsAfterEdit(tx, {
        jobId: job.id,
        before: { amountPaid: 1000, date: job.date, method: 'CASH' },
        after: { amountPaid: 1000, date: ymdToDate(MOVED), method: 'GCASH' },
        userId,
      });
    });
    assert.deepEqual(await ledger(job.id), [{ amount: 1000, kind: 'WITH_JOB', on: MOVED, method: 'GCASH' }]);
  });

  await check('a later payment: recorded, the job recomputed, and never more than is owed', async () => {
    const job = await owedJob();
    const part = await receivePayment(prisma, { jobId: job.id, amount: 250, method: 'GCASH', userId, today: LATER });
    assert.ok(part.ok);
    let row = await prisma.job.findUniqueOrThrow({ where: { id: job.id } });
    assert.equal(decimalToNumber(row.amountPaid), 250);
    assert.equal(decimalToNumber(row.balance), 750);
    assert.equal(row.status, 'PARTIAL');
    assert.equal(row.paymentMethod, 'GCASH');

    const tooMuch = await receivePayment(prisma, { jobId: job.id, amount: 750.01, method: 'CASH', userId, today: LATER });
    assert.deepEqual(tooMuch, { ok: false, reason: 'tooMuch' });
    const zero = await receivePayment(prisma, { jobId: job.id, amount: 0, method: 'CASH', userId, today: LATER });
    assert.deepEqual(zero, { ok: false, reason: 'invalidAmount' });

    const rest = await receivePayment(prisma, { jobId: job.id, amount: 750, method: 'CASH', userId, today: LATER });
    assert.ok(rest.ok);
    row = await prisma.job.findUniqueOrThrow({ where: { id: job.id } });
    assert.equal(decimalToNumber(row.balance), 0);
    assert.equal(row.status, 'PAID');
    assert.deepEqual(
      (await ledger(job.id)).map((p) => [p.kind, p.amount, p.on]),
      [
        ['COLLECTED', 250, LATER],
        ['COLLECTED', 750, LATER],
      ],
    );
    await addsUp(job.id);
  });

  await check('two people taking the full balance at once: exactly one succeeds', async () => {
    const job = await owedJob();
    const results = await Promise.all([
      receivePayment(prisma, { jobId: job.id, amount: 1000, method: 'CASH', userId, today: LATER }),
      receivePayment(prisma, { jobId: job.id, amount: 1000, method: 'CASH', userId, today: LATER }),
    ]);
    assert.equal(results.filter((r) => r.ok).length, 1);
    assert.equal(results.filter((r) => !r.ok && r.reason === 'tooMuch').length, 1);
    const row = await prisma.job.findUniqueOrThrow({ where: { id: job.id } });
    assert.equal(decimalToNumber(row.amountPaid), 1000);
    await addsUp(job.id);
  });

  await check('the same payment sent again, or five times at once, is taken once', async () => {
    const job = await owedJob();
    const send = { jobId: job.id, amount: 300, method: 'CASH' as const, userId, requestId: newRequestId(), today: LATER };
    const first = await receivePayment(prisma, send);
    const again = await receivePayment(prisma, send);
    assert.ok(first.ok && again.ok);
    assert.deepEqual([first.repeated, again.repeated], [false, true]);
    // The phone is told how the job stands, not that something went wrong.
    assert.equal(again.after.balance, 700);

    const atOnce = { ...send, amount: 100, requestId: newRequestId() };
    const results = await Promise.all(Array.from({ length: 5 }, () => receivePayment(prisma, atOnce)));
    assert.ok(results.every((r) => r.ok));
    assert.equal(results.filter((r) => r.ok && !r.repeated).length, 1);

    // The same amount again, as a new payment, is a new payment.
    assert.ok((await receivePayment(prisma, { ...send, requestId: newRequestId() })).ok);
    assert.deepEqual((await ledger(job.id)).map((p) => p.amount), [300, 100, 300]);
    await addsUp(job.id);
  });

  await check('the last payment sent twice still says "paid", not "that is too much"', async () => {
    const job = await owedJob();
    const send = { jobId: job.id, amount: 1000, method: 'CASH' as const, userId, requestId: newRequestId(), today: LATER };
    assert.ok((await receivePayment(prisma, send)).ok);
    const again = await receivePayment(prisma, send);
    assert.ok(again.ok && again.repeated && again.after.status === 'PAID');
    await addsUp(job.id);
  });

  await check('taking a payment back keeps the way it came in, so that day still adds up', async () => {
    const job = await owedJob();
    await prisma.$transaction(async (tx) => {
      await tx.job.update({ where: { id: job.id }, data: { amountPaid: '1000.00', paymentMethod: 'GCASH' } });
      await recordPaymentForNewJob(tx, { jobId: job.id, amountPaid: 1000, method: 'GCASH', jobDate: job.date, userId });
    });
    // "Hindi pa pala bayad": nothing paid, so no method either.
    await prisma.$transaction(async (tx) => {
      await tx.job.update({ where: { id: job.id }, data: { amountPaid: '0.00', paymentMethod: null } });
      await syncPaymentsAfterEdit(tx, {
        jobId: job.id,
        before: { amountPaid: 1000, date: job.date, method: 'GCASH' },
        after: { amountPaid: 0, date: job.date, method: null },
        userId,
        today: LATER,
      });
    });
    assert.deepEqual(await ledger(job.id), [
      { amount: 1000, kind: 'WITH_JOB', on: JOB_DAY, method: 'GCASH' },
      { amount: -1000, kind: 'ADJUSTMENT', on: LATER, method: 'GCASH' },
    ]);
  });

  await check('a job in the Trash cannot be paid', async () => {
    const job = await owedJob();
    await prisma.job.update({ where: { id: job.id }, data: { deletedAt: new Date() } });
    const result = await receivePayment(prisma, { jobId: job.id, amount: 100, method: 'CASH', userId, today: LATER });
    assert.deepEqual(result, { ok: false, reason: 'notFound' });
  });

  await check('income counts money on the day it arrived, and not a trashed job’s', async () => {
    const before = await incomeBetween(prisma, '2031-04-01', '2031-04-30');
    const job = await owedJob('2031-03-20');
    await receivePayment(prisma, { jobId: job.id, amount: 600, method: 'CASH', userId, today: '2031-04-05' });
    // The job is March's; the money is April's.
    assert.equal(await incomeBetween(prisma, '2031-04-01', '2031-04-30'), before + 600);
    assert.equal(await incomeBetween(prisma, '2031-04-05', '2031-04-05') >= 600, true);
    await prisma.job.update({ where: { id: job.id }, data: { deletedAt: new Date() } });
    assert.equal(await incomeBetween(prisma, '2031-04-01', '2031-04-30'), before);
  });

  await check('the day’s closing: each payment, the cash line, who took it, old debt apart', async () => {
    // A day nothing else in this file touches.
    const DAY = '2031-05-06';
    const other = await prisma.user.create({
      data: { name: 'Payment Test', username: `${P}-2`, passwordHash: 'x', role: 'STAFF' },
    });
    assert.deepEqual((await dayClosing(prisma, DAY)).summary.count, 0);

    // Today's job, ₱400 cash paid with it.
    const withJob = await owedJob(DAY);
    await prisma.$transaction(async (tx) => {
      await tx.job.update({ where: { id: withJob.id }, data: { amountPaid: '400.00', balance: '600.00', status: 'PARTIAL' } });
      await recordPaymentForNewJob(tx, { jobId: withJob.id, amountPaid: 400, method: 'CASH', jobDate: withJob.date, userId });
    });
    // ...and ₱100 more of it later the same day, by GCash.
    await receivePayment(prisma, { jobId: withJob.id, amount: 100, method: 'GCASH', userId, today: DAY });
    // Last week's job, paid in full today, in cash, to someone else with the same name.
    const old = await owedJob('2031-04-29');
    await receivePayment(prisma, { jobId: old.id, amount: 1000, method: 'CASH', userId: other.id, today: DAY });
    // Today's job, paid tomorrow: tomorrow's money, not today's.
    const tomorrow = await owedJob(DAY);
    await receivePayment(prisma, { jobId: tomorrow.id, amount: 1000, method: 'CASH', userId, today: '2031-05-07' });
    // A job in the Trash: its money is not counted.
    const trashed = await owedJob(DAY);
    await receivePayment(prisma, { jobId: trashed.id, amount: 700, method: 'CASH', userId, today: DAY });
    await prisma.job.update({ where: { id: trashed.id }, data: { deletedAt: new Date() } });

    // From before overpaying was refused: ₱1,500 recorded on a ₱1,000 job.
    const overpaid = await owedJob(DAY);
    await prisma.job.update({
      where: { id: overpaid.id },
      data: { amountPaid: '1500.00', balance: '-500.00', status: 'PAID' },
    });

    const closing = await dayClosing(prisma, DAY);
    assert.deepEqual(
      closing.payments.map((p) => [p.jobNumber, p.amount, p.method, p.jobDay]),
      [
        [withJob.jobNumber, 400, 'CASH', DAY],
        [withJob.jobNumber, 100, 'GCASH', DAY],
        [old.jobNumber, 1000, 'CASH', '2031-04-29'],
      ],
    );
    assert.equal(closing.payments[0]!.customer, 'Payment Test Customer');
    assert.equal(closing.payments[0]!.plate, 'PAY 1');
    assert.equal(closing.summary.total, 1500);
    assert.equal(closing.summary.cash, 1400);
    assert.deepEqual(closing.summary.byMethod.GCASH, { amount: 100, count: 1 });
    assert.equal(closing.summary.collected, 1000);
    // Same name, two accounts: two lines.
    assert.deepEqual(
      closing.summary.byReceiver.map((r) => [r.id, r.name, r.total, r.cash]),
      [
        [other.id, 'Payment Test', 1000, 1000],
        [userId, 'Payment Test', 500, 400],
      ],
    );
    // The closing agrees with the income figure the dashboard shows.
    assert.equal(await incomeBetween(prisma, DAY, DAY), closing.summary.total);
    // The work of the day: three live jobs dated today (the trashed one left
    // out). The ₱500 paid too much on one is not taken off what another owes.
    assert.deepEqual(closing.jobs, { count: 3, billed: 3000, unpaid: 500 });

    await prisma.job.deleteMany({
      where: { id: { in: [withJob.id, old.id, tomorrow.id, trashed.id, overpaid.id] } },
    });
    await prisma.user.delete({ where: { id: other.id } });
  });

  await cleanUp();
  console.log(`\n  ${passed} passed, ${failed} failed\n`);
  if (failed > 0) process.exitCode = 1;
}

main()
  .catch(async (error) => {
    console.error(error);
    process.exitCode = 1;
    await cleanUp().catch(() => {});
  })
  .finally(() => prisma.$disconnect());
