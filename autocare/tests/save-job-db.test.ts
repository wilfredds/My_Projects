/**
 * Saving a job against a real database: the same save sent twice, two phones
 * at the same moment, and an old edit screen that would undo a payment.
 *
 * These are the ones that cost a shop money without anybody noticing. The
 * signal drops, "I-save" is tapped again, and there are two jobs — or a payment
 * taken on the counter phone is wiped out by a page left open on the other one.
 *
 * Needs a running database (DATABASE_URL). Run with:
 *   npx tsx tests/save-job-db.test.ts
 */

import assert from 'node:assert/strict';
import { PrismaClient } from '@prisma/client';
import { datedWithin, notDeleted } from '../lib/jobs.ts';
import { receivePayment } from '../lib/payments.ts';
import { dateToYmd, ymdToDate } from '../lib/reminders.ts';
import { newRequestId } from '../lib/request-id.ts';
import { createJob, updateJob } from '../lib/save-job.ts';
import { decimalToNumber } from '../lib/utils.ts';
import { jobSchema, type JobInput } from '../lib/validation.ts';

const prisma = new PrismaClient();
const P = 'test-save';
// A year nothing else uses, so its job numbers can be counted.
const YEAR = 2033;
const DAY = `${YEAR}-02-10`;
const TODAY = `${YEAR}-02-15`;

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
  await prisma.job.deleteMany({ where: { customerId: { startsWith: P } } });
  await prisma.vehicle.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.customer.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.user.deleteMany({ where: { username: { startsWith: P } } });
  await prisma.jobCounter.deleteMany({ where: { year: YEAR } });
}

let userId = '';
let otherId = '';

/** What the wizard sends, through the same check the server puts it through. */
function typed(over: Record<string, unknown> = {}): JobInput {
  return jobSchema.parse({
    customerId: `${P}-customer`,
    vehicleId: `${P}-vehicle`,
    date: DAY,
    services: [{ serviceName: 'Change Oil', price: '850' }],
    parts: [{ partName: 'Oil filter', quantity: '1', unitPrice: '1,150.50' }],
    ...over,
  });
}

/** 2,000.50 in all. */
async function saveNew(over: Record<string, unknown> = {}) {
  const result = await createJob(prisma, { data: typed(over), userId, today: TODAY });
  assert.ok(result.ok);
  return prisma.job.findUniqueOrThrow({ where: { id: result.job.id } });
}

const stored = (id: string) =>
  prisma.job.findUniqueOrThrow({ where: { id }, include: { payments: true, parts: true, services: true } });

/** The payments of a job, checked against its amount paid. */
async function ledger(id: string) {
  const job = await stored(id);
  const cents = job.payments.reduce((sum, p) => sum + Math.round(decimalToNumber(p.amount) * 100), 0);
  assert.equal(cents, Math.round(decimalToNumber(job.amountPaid) * 100), 'payments add up to the amount paid');
  return job.payments
    .sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime())
    .map((p) => [p.kind, decimalToNumber(p.amount), dateToYmd(p.receivedOn)]);
}

const jobsOf = (day: string) => prisma.job.count({ where: { customerId: `${P}-customer`, date: ymdToDate(day) } });

async function main() {
  console.log('\nSaving a job\n');
  await cleanUp();

  userId = (
    await prisma.user.create({
      data: { name: 'Save Test', username: P, passwordHash: 'x', role: 'STAFF' },
    })
  ).id;
  otherId = (
    await prisma.user.create({
      data: { name: 'Save Test Two', username: `${P}-2`, passwordHash: 'x', role: 'STAFF' },
    })
  ).id;
  for (const who of ['', '-other']) {
    await prisma.customer.create({
      data: { id: `${P}-customer${who}`, fullName: `Save Test${who}`, createdById: userId },
    });
    await prisma.vehicle.create({
      data: { id: `${P}-vehicle${who}`, customerId: `${P}-customer${who}`, plateNumber: `SAVE${who}` },
    });
  }

  await check('a new job: its lines, its totals and the money that came with it', async () => {
    const result = await createJob(prisma, {
      data: typed({ laborCharge: '500', discount: '100', amountPaid: '1,000', paymentMethod: 'CASH' }),
      userId,
      today: TODAY,
    });
    assert.ok(result.ok);
    assert.equal(result.repeated, false);
    assert.equal(result.job.jobNumber, `JOB-${YEAR}-0001`);
    const job = await stored(result.job.id);
    assert.equal(decimalToNumber(job.total), 2400.5);
    assert.equal(decimalToNumber(job.balance), 1400.5);
    assert.equal(job.status, 'PARTIAL');
    assert.equal(job.createdById, userId);
    assert.deepEqual([job.services.length, job.parts.length], [1, 1]);
    assert.deepEqual(await ledger(job.id), [['WITH_JOB', 1000, DAY]]);
  });

  /* ---------------------------------------------------- the same save twice */

  await check('the same save sent again gives back the job it made, and makes no other', async () => {
    const day = `${YEAR}-02-01`;
    const send = { data: typed({ date: day, amountPaid: '500', paymentMethod: 'CASH' }), userId, requestId: newRequestId(), today: TODAY };
    const first = await createJob(prisma, send);
    const again = await createJob(prisma, send);
    assert.ok(first.ok && again.ok);
    assert.equal(again.job.id, first.job.id);
    assert.deepEqual([first.repeated, again.repeated], [false, true]);
    assert.equal(await jobsOf(day), 1);
    assert.deepEqual(await ledger(first.job.id), [['WITH_JOB', 500, day]]);
  });

  await check('sent five times at the same moment: one job, one payment, no number skipped', async () => {
    const day = `${YEAR}-02-02`;
    const { lastNumber: before } = await prisma.jobCounter.findUniqueOrThrow({ where: { year: YEAR } });
    const send = { data: typed({ date: day, amountPaid: '500', paymentMethod: 'CASH' }), userId, requestId: newRequestId(), today: TODAY };
    const results = await Promise.all(Array.from({ length: 5 }, () => createJob(prisma, send)));
    assert.equal(new Set(results.map((r) => r.ok && r.job.id)).size, 1, 'all five are told of the same job');
    assert.equal(results.filter((r) => r.ok && !r.repeated).length, 1);
    assert.equal(await jobsOf(day), 1);
    const { lastNumber: after } = await prisma.jobCounter.findUniqueOrThrow({ where: { year: YEAR } });
    assert.equal(after, before + 1);
  });

  await check('two different jobs that look the same are two jobs', async () => {
    const day = `${YEAR}-02-03`;
    for (let i = 0; i < 2; i += 1) {
      const r = await createJob(prisma, { data: typed({ date: day }), userId, requestId: newRequestId(), today: TODAY });
      assert.ok(r.ok && !r.repeated);
    }
    assert.equal(await jobsOf(day), 2);
  });

  await check('another person’s request id opens nothing of theirs', async () => {
    const requestId = newRequestId();
    const theirs = await createJob(prisma, { data: typed(), userId: otherId, requestId, today: TODAY });
    assert.ok(theirs.ok);
    await assert.rejects(createJob(prisma, { data: typed(), userId, requestId, today: TODAY }));
  });

  /* ------------------------------------------------------ an old edit screen */

  await check('an edit screen opened before a payment cannot undo that payment', async () => {
    const job = await saveNew({ amountPaid: '500', paymentMethod: 'CASH' });
    // The edit screen is open on one phone. On the other, the customer pays.
    const paid = await receivePayment(prisma, { jobId: job.id, amount: 1500.5, method: 'GCASH', userId: otherId, today: TODAY });
    assert.ok(paid.ok);

    const save = await updateJob(prisma, {
      id: job.id,
      data: typed({ amountPaid: '500', paymentMethod: 'CASH', notes: 'Palit gulong sa susunod' }),
      userId,
      expectedUpdatedAt: job.updatedAt,
      today: TODAY,
    });
    assert.deepEqual(save, { ok: false, reason: 'changed' });

    const after = await stored(job.id);
    assert.equal(decimalToNumber(after.amountPaid), 2000.5);
    assert.equal(after.status, 'PAID');
    assert.equal(after.notes, null, 'and nothing else of it was saved');
    assert.deepEqual(await ledger(job.id), [
      ['WITH_JOB', 500, DAY],
      ['COLLECTED', 1500.5, TODAY],
    ]);

    // Opened again, it saves, and the payment stays.
    const retry = await updateJob(prisma, {
      id: job.id,
      data: typed({ amountPaid: '2,000.50', paymentMethod: 'GCASH', notes: 'Palit gulong sa susunod' }),
      userId,
      expectedUpdatedAt: after.updatedAt,
      today: TODAY,
    });
    assert.ok(retry.ok && !retry.repeated);
    assert.equal((await ledger(job.id)).length, 2);
  });

  await check('an edit and a payment at the same moment: one after the other, never one over the other', async () => {
    for (let round = 0; round < 6; round += 1) {
      const job = await saveNew({ amountPaid: '500', paymentMethod: 'CASH' });
      const [edit, payment] = await Promise.all([
        updateJob(prisma, {
          id: job.id,
          data: typed({ amountPaid: '500', paymentMethod: 'CASH', laborCharge: '300' }),
          userId,
          expectedUpdatedAt: job.updatedAt,
          today: TODAY,
        }),
        receivePayment(prisma, { jobId: job.id, amount: 1000, method: 'CASH', userId: otherId, today: TODAY }),
      ]);
      assert.ok(payment.ok, 'the money is always recorded');
      const after = await stored(job.id);
      assert.equal(decimalToNumber(after.amountPaid), 1500);
      // Either the edit got in first, or it was told to look again.
      assert.equal(decimalToNumber(after.total), edit.ok ? 2300.5 : 2000.5);
      if (!edit.ok) assert.equal(edit.reason, 'changed');
      await ledger(job.id);
    }
  });

  await check('the same edit sent twice is one edit', async () => {
    const job = await saveNew();
    const send = {
      id: job.id,
      data: typed({ amountPaid: '800', paymentMethod: 'CASH', notes: 'Ok na', odometerKm: '45,210' }),
      userId,
      expectedUpdatedAt: job.updatedAt,
      today: TODAY,
    };
    const first = await updateJob(prisma, send);
    // The answer never reached the phone, so it is sent as it was.
    const again = await updateJob(prisma, send);
    assert.ok(first.ok && again.ok);
    assert.deepEqual([first.repeated, again.repeated], [false, true]);
    assert.deepEqual(await ledger(job.id), [['ADJUSTMENT', 800, TODAY]]);
  });

  /* --------------------------------------------------------------- refusals */

  await check('refused: another customer’s car, a day to come, a job in the Trash', async () => {
    const wrongCar = { data: typed({ vehicleId: `${P}-vehicle-other` }), userId, today: TODAY };
    assert.deepEqual(await createJob(prisma, wrongCar), { ok: false, reason: 'vehicle' });

    const tomorrow = { data: typed({ date: `${YEAR}-02-16` }), userId, today: TODAY };
    assert.deepEqual(await createJob(prisma, tomorrow), { ok: false, reason: 'futureDate' });
    assert.ok((await createJob(prisma, { ...tomorrow, today: `${YEAR}-02-16` })).ok, 'and fine once it is that day');

    const job = await saveNew();
    const edit = (data: JobInput) =>
      updateJob(prisma, { id: job.id, data, userId, expectedUpdatedAt: job.updatedAt, today: TODAY });
    assert.deepEqual(await edit(wrongCar.data), { ok: false, reason: 'vehicle' });
    assert.deepEqual(await edit(tomorrow.data), { ok: false, reason: 'futureDate' });
    await prisma.job.update({ where: { id: job.id }, data: { deletedAt: new Date() } });
    assert.deepEqual(await edit(typed()), { ok: false, reason: 'notFound' });
  });

  await check('a refused save leaves nothing behind, not even a used job number', async () => {
    const { lastNumber: before } = await prisma.jobCounter.findUniqueOrThrow({ where: { year: YEAR } });
    await createJob(prisma, { data: typed({ vehicleId: `${P}-vehicle-other` }), userId, requestId: newRequestId(), today: TODAY });
    const { lastNumber: after } = await prisma.jobCounter.findUniqueOrThrow({ where: { year: YEAR } });
    assert.equal(after, before);
  });

  /* ------------------------------------------------------------ what changes */

  await check('clearing a field on the edit screen clears it', async () => {
    const job = await saveNew({ notes: 'Mali ito', odometerKm: '45210', nextVisitOn: `${YEAR}-05-10`, nextVisitKm: '50210' });
    assert.equal(job.notes, 'Mali ito');
    const save = await updateJob(prisma, {
      id: job.id,
      data: typed({ notes: '', odometerKm: '', nextVisitOn: '', nextVisitKm: '' }),
      userId,
      expectedUpdatedAt: job.updatedAt,
      today: TODAY,
    });
    assert.ok(save.ok);
    const after = await stored(job.id);
    assert.deepEqual(
      [after.notes, after.odometerKm, after.nextVisitOn, after.nextVisitKm],
      [null, null, null, null],
    );
  });

  await check('a new "next visit" puts the car back on the Babalikan list; other edits do not', async () => {
    const job = await saveNew({ nextVisitOn: `${YEAR}-05-10` });
    const done = await prisma.job.update({ where: { id: job.id }, data: { reminderDoneAt: new Date() } });

    const other = await updateJob(prisma, {
      id: job.id, data: typed({ nextVisitOn: `${YEAR}-05-10`, notes: 'x' }), userId, expectedUpdatedAt: done.updatedAt, today: TODAY,
    });
    assert.ok(other.ok);
    const still = await stored(job.id);
    assert.ok(still.reminderDoneAt);

    const moved = await updateJob(prisma, {
      id: job.id, data: typed({ nextVisitOn: `${YEAR}-08-10`, notes: 'x' }), userId, expectedUpdatedAt: still.updatedAt, today: TODAY,
    });
    assert.ok(moved.ok);
    assert.equal((await stored(job.id)).reminderDoneAt, null);
  });

  /* --------------------------------------------------------- dates in a list */

  await check('a range of dates takes in both its first and its last day', async () => {
    const days = [`${YEAR}-01-09`, `${YEAR}-01-10`, `${YEAR}-01-11`, `${YEAR}-01-12`];
    for (const date of days) await saveNew({ date });
    const found = async (from: string | null, to: string | null) =>
      (
        await prisma.job.findMany({
          where: { ...notDeleted, customerId: `${P}-customer`, ...datedWithin({ from, to }), AND: { date: { in: days.map(ymdToDate) } } },
          orderBy: { date: 'asc' },
          select: { date: true },
        })
      ).map((j) => dateToYmd(j.date));
    assert.deepEqual(await found(days[1]!, days[2]!), [days[1], days[2]]);
    assert.deepEqual(await found(days[2]!, days[2]!), [days[2]]);
    assert.deepEqual(await found(null, days[1]!), [days[0], days[1]]);
    assert.deepEqual(await found(days[2]!, null), [days[2], days[3]]);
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
