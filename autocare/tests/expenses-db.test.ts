/**
 * Gastos against a real database: what is saved, who is shown what, who may
 * remove what, that a removed expense leaves every total, and that the day's
 * closing takes cash expenses off the drawer.
 *
 * Needs a running database (DATABASE_URL). Run with:
 *   npx tsx tests/expenses-db.test.ts
 *
 * Other rows in the database may have expenses too, so everything here happens
 * on dates far in the future that nothing else uses.
 */

import assert from 'node:assert/strict';
import { PrismaClient } from '@prisma/client';
import {
  addExpense,
  expensesBetween,
  expensesOn,
  lessExpenses,
  removeExpense,
  restoreExpense,
  spentBetween,
  summarizeExpenses,
} from '../lib/expenses.ts';
import { dayClosing, receivePayment } from '../lib/payments.ts';
import { ymdToDate } from '../lib/reminders.ts';
import { newRequestId } from '../lib/request-id.ts';

const prisma = new PrismaClient();
const P = 'test-exp';
const DAY = '2032-06-10';
const NEXT = '2032-06-11';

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
  const users = await prisma.user.findMany({
    where: { username: { startsWith: P } },
    select: { id: true },
  });
  const ids = users.map((u) => u.id);
  await prisma.shopExpense.deleteMany({
    where: { OR: [{ recordedById: { in: ids } }, { spentOn: { gte: ymdToDate('2032-06-01'), lte: ymdToDate('2032-06-30') } }] },
  });
  await prisma.job.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.vehicle.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.customer.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.user.deleteMany({ where: { id: { in: ids } } });
}

async function main() {
  console.log('\nGastos (shop expenses)\n');
  await cleanUp();

  const owner = await prisma.user.create({
    data: { name: 'Expense Owner', username: `${P}-owner`, passwordHash: 'x', role: 'ADMIN' },
  });
  const staff = await prisma.user.create({
    data: { name: 'Expense Staff', username: `${P}-staff`, passwordHash: 'x', role: 'STAFF' },
  });
  const other = await prisma.user.create({
    data: { name: 'Expense Staff Two', username: `${P}-staff2`, passwordHash: 'x', role: 'STAFF' },
  });
  const asOwner = { id: owner.id, role: owner.role };
  const asStaff = { id: staff.id, role: staff.role };
  const asOther = { id: other.id, role: other.role };

  let partsId = '';
  let wagesId = '';
  let billId = '';

  await check('an expense is saved on its day, with who recorded it', async () => {
    const parts = await addExpense(prisma, {
      spentOn: DAY, amount: 350, category: 'PARTS', method: 'CASH', note: 'Oil filter', userId: staff.id,
    });
    const wages = await addExpense(prisma, {
      spentOn: DAY, amount: 1200, category: 'SALARY', method: 'CASH', note: null, userId: owner.id,
    });
    const bill = await addExpense(prisma, {
      spentOn: DAY, amount: 480.5, category: 'UTILITIES', method: 'GCASH', note: null, userId: owner.id,
    });
    partsId = parts.id;
    wagesId = wages.id;
    billId = bill.id;
    assert.equal(parts.spentOn, DAY);
    assert.equal(parts.amount, 350);
    assert.equal(parts.recordedById, staff.id);
    assert.equal(parts.recordedBy, 'Expense Staff');

    const all = await expensesOn(prisma, DAY);
    assert.deepEqual(
      all.map((e) => [e.category, e.amount, e.method, e.note]),
      [
        ['PARTS', 350, 'CASH', 'Oil filter'],
        ['SALARY', 1200, 'CASH', null],
        ['UTILITIES', 480.5, 'GCASH', null],
      ],
    );
    const s = summarizeExpenses(all);
    assert.equal(s.total, 2030.5);
    assert.equal(s.cash, 1550);
  });

  await check('staff are shown only what they themselves recorded', async () => {
    const mine = await expensesOn(prisma, DAY, { recordedById: staff.id });
    assert.deepEqual(mine.map((e) => e.id), [partsId]);
    assert.deepEqual(await expensesOn(prisma, DAY, { recordedById: other.id }), []);
  });

  await check('the database itself refuses an expense of nothing or less', async () => {
    for (const amount of ['0.00', '-50.00']) {
      await assert.rejects(
        prisma.shopExpense.create({
          data: { spentOn: ymdToDate(DAY), amount, category: 'OTHER', recordedById: owner.id },
        }),
      );
    }
    assert.equal((await expensesOn(prisma, DAY)).length, 3);
  });

  await check('totals over a range count each day once, and only that range', async () => {
    await addExpense(prisma, {
      spentOn: NEXT, amount: 99.5, category: 'OTHER', method: 'OTHER', note: null, userId: owner.id,
    });
    assert.equal(await spentBetween(prisma, DAY, DAY), 2030.5);
    assert.equal(await spentBetween(prisma, NEXT, NEXT), 99.5);
    assert.equal(await spentBetween(prisma, DAY, NEXT), 2130);
    assert.equal(await spentBetween(prisma, '2032-06-12', '2032-06-20'), 0);
    assert.equal((await expensesBetween(prisma, DAY, NEXT)).length, 4);
    assert.equal(summarizeExpenses(await expensesBetween(prisma, DAY, NEXT)).total, 2130);
  });

  await check('staff cannot remove someone else’s expense, or their own of another day', async () => {
    assert.deepEqual(await removeExpense(prisma, { id: wagesId, user: asStaff, today: DAY }), {
      ok: false,
      reason: 'forbidden',
    });
    assert.deepEqual(await removeExpense(prisma, { id: partsId, user: asOther, today: DAY }), {
      ok: false,
      reason: 'forbidden',
    });
    // Their own — but the day has passed.
    assert.deepEqual(await removeExpense(prisma, { id: partsId, user: asStaff, today: NEXT }), {
      ok: false,
      reason: 'forbidden',
    });
    assert.equal(await spentBetween(prisma, DAY, DAY), 2030.5);
  });

  await check('a removed expense leaves every total, and can be brought back', async () => {
    const removed = await removeExpense(prisma, { id: partsId, user: asStaff, today: DAY });
    assert.ok(removed.ok);
    assert.equal(await spentBetween(prisma, DAY, DAY), 1680.5);
    assert.deepEqual((await expensesOn(prisma, DAY)).map((e) => e.id), [wagesId, billId]);
    assert.deepEqual(await expensesOn(prisma, DAY, { recordedById: staff.id }), []);
    // It is kept, not destroyed.
    const row = await prisma.shopExpense.findUniqueOrThrow({ where: { id: partsId } });
    assert.ok(row.deletedAt);
    assert.equal(row.deletedById, staff.id);
    // Removing it twice does nothing more.
    assert.deepEqual(await removeExpense(prisma, { id: partsId, user: asOwner, today: DAY }), {
      ok: false,
      reason: 'notFound',
    });

    // Another staff member cannot undo it; the one who removed it can.
    assert.deepEqual(await restoreExpense(prisma, { id: partsId, user: asOther, today: DAY }), {
      ok: false,
      reason: 'forbidden',
    });
    assert.ok((await restoreExpense(prisma, { id: partsId, user: asStaff, today: DAY })).ok);
    assert.equal(await spentBetween(prisma, DAY, DAY), 2030.5);
    // Nothing to restore a second time.
    assert.deepEqual(await restoreExpense(prisma, { id: partsId, user: asOwner, today: DAY }), {
      ok: false,
      reason: 'notFound',
    });
  });

  await check('the owner can remove and restore anything, on any day', async () => {
    assert.ok((await removeExpense(prisma, { id: partsId, user: asOwner, today: NEXT })).ok);
    // Removed by the owner: staff cannot bring it back, even though it was theirs.
    assert.deepEqual(await restoreExpense(prisma, { id: partsId, user: asStaff, today: DAY }), {
      ok: false,
      reason: 'forbidden',
    });
    assert.ok((await restoreExpense(prisma, { id: partsId, user: asOwner, today: NEXT })).ok);
    assert.equal(await spentBetween(prisma, DAY, DAY), 2030.5);
  });

  await check('two removals at once: exactly one succeeds', async () => {
    const extra = await addExpense(prisma, {
      spentOn: '2032-06-20', amount: 10, category: 'OTHER', method: 'CASH', note: null, userId: owner.id,
    });
    const results = await Promise.all([
      removeExpense(prisma, { id: extra.id, user: asOwner, today: DAY }),
      removeExpense(prisma, { id: extra.id, user: asOwner, today: DAY }),
    ]);
    assert.equal(results.filter((r) => r.ok).length, 1);
    assert.equal(await spentBetween(prisma, '2032-06-20', '2032-06-20'), 0);
  });

  await check('the same expense sent again, or five times at once, is one expense', async () => {
    const day = '2032-06-21';
    const send = {
      spentOn: day, amount: 75, category: 'PARTS' as const, method: 'CASH' as const, note: null, userId: staff.id, requestId: newRequestId(),
    };
    const first = await addExpense(prisma, send);
    const again = await addExpense(prisma, send);
    assert.equal(again.id, first.id);
    assert.deepEqual([first.repeated, again.repeated], [false, true]);

    const atOnce = { ...send, requestId: newRequestId() };
    const results = await Promise.all(Array.from({ length: 5 }, () => addExpense(prisma, atOnce)));
    assert.equal(new Set(results.map((r) => r.id)).size, 1);
    assert.equal(await spentBetween(prisma, day, day), 150);

    // Somebody else's id gives nothing of theirs away.
    await assert.rejects(addExpense(prisma, { ...send, userId: other.id }));
    await prisma.shopExpense.deleteMany({ where: { spentOn: ymdToDate(day) } });
  });

  await check('the day’s closing: cash received less cash paid out is what the drawer holds', async () => {
    await prisma.customer.create({
      data: { id: `${P}-customer`, fullName: 'Expense Test Customer', createdById: owner.id },
    });
    await prisma.vehicle.create({
      data: { id: `${P}-vehicle`, customerId: `${P}-customer`, plateNumber: 'EXP 1' },
    });
    const job = await prisma.job.create({
      data: {
        id: `${P}-job`,
        jobNumber: `${P.toUpperCase()}-1`,
        customerId: `${P}-customer`,
        vehicleId: `${P}-vehicle`,
        date: ymdToDate(DAY),
        subtotal: '5000.00',
        total: '5000.00',
        amountPaid: '0.00',
        balance: '5000.00',
        status: 'UNPAID',
        createdById: owner.id,
        services: { create: { serviceName: 'Overhaul', price: '5000.00' } },
      },
    });
    await receivePayment(prisma, { jobId: job.id, amount: 3000, method: 'CASH', userId: owner.id, today: DAY });
    await receivePayment(prisma, { jobId: job.id, amount: 2000, method: 'GCASH', userId: owner.id, today: DAY });

    const closing = await dayClosing(prisma, DAY);
    const spent = summarizeExpenses(await expensesOn(prisma, DAY));
    assert.equal(closing.summary.total, 5000);
    assert.equal(closing.summary.cash, 3000);
    // ₱350 parts + ₱1,200 wages left the drawer; the ₱480.50 bill went by GCash.
    assert.equal(lessExpenses(closing.summary.cash, spent.cash), 1450);
    assert.equal(lessExpenses(closing.summary.total, spent.total), 2969.5);
    // An expense never changes what a job was paid.
    const after = await prisma.job.findUniqueOrThrow({ where: { id: job.id } });
    assert.equal(Number(after.amountPaid), 5000);
    assert.equal(Number(after.balance), 0);
  });

  await check('removing the account that recorded an expense keeps the expense', async () => {
    const theirs = await addExpense(prisma, {
      spentOn: '2032-06-21', amount: 75, category: 'SUPPLIES', method: 'CASH', note: null, userId: other.id,
    });
    await prisma.user.delete({ where: { id: other.id } });
    const rows = await expensesOn(prisma, '2032-06-21');
    assert.deepEqual(rows.map((e) => e.id), [theirs.id]);
    assert.equal(rows[0]!.recordedById, null);
    assert.equal(rows[0]!.recordedBy, null);
    assert.equal(await spentBetween(prisma, '2032-06-21', '2032-06-21'), 75);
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
