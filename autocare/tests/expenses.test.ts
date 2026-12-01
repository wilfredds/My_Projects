import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  EXPENSE_CATEGORIES,
  canRemoveExpense,
  lessExpenses,
  resolveExpenseDay,
  summarizeExpenses,
} from '../lib/expenses';
import { expenseSchema } from '../lib/validation';

const TODAY = '2026-12-02';

test('no expenses add up to nothing', () => {
  assert.deepEqual(summarizeExpenses([]), { total: 0, count: 0, cash: 0, byCategory: [] });
});

test('the drawer figure is only what was paid in cash', () => {
  const s = summarizeExpenses([
    { amount: 350, category: 'PARTS', method: 'CASH' },
    { amount: 1200, category: 'SALARY', method: 'CASH' },
    { amount: 480.5, category: 'UTILITIES', method: 'GCASH' },
    { amount: 99, category: 'OTHER', method: 'OTHER' },
  ]);
  assert.equal(s.total, 2129.5);
  assert.equal(s.count, 4);
  assert.equal(s.cash, 1550);
});

test('by what it was for: only the categories used, largest first', () => {
  const s = summarizeExpenses([
    { amount: 100, category: 'PARTS', method: 'CASH' },
    { amount: 900, category: 'SALARY', method: 'CASH' },
    { amount: 250, category: 'PARTS', method: 'GCASH' },
  ]);
  assert.deepEqual(s.byCategory, [
    { category: 'SALARY', amount: 900, count: 1 },
    { category: 'PARTS', amount: 350, count: 2 },
  ]);
  // A tie keeps the order the buttons are in.
  const tie = summarizeExpenses([
    { amount: 50, category: 'OTHER', method: 'CASH' },
    { amount: 50, category: 'PARTS', method: 'CASH' },
  ]);
  assert.deepEqual(
    tie.byCategory.map((c) => c.category),
    ['PARTS', 'OTHER'],
  );
});

test('centavos are added as whole numbers, so nothing drifts', () => {
  const s = summarizeExpenses([
    { amount: 0.1, category: 'OTHER', method: 'CASH' },
    { amount: 0.2, category: 'OTHER', method: 'CASH' },
  ]);
  assert.equal(s.total, 0.3);
  assert.equal(s.cash, 0.3);
  assert.equal(lessExpenses(0.3, 0.1), 0.2);
  assert.equal(lessExpenses(1000, 1550), -550);
  assert.equal(lessExpenses(5580, 0), 5580);
});

test('who may remove an expense: the owner anything, staff only their own of today', () => {
  const owner = { id: 'u-raul', role: 'ADMIN' as const };
  const staff = { id: 'u-france', role: 'STAFF' as const };
  const mineToday = { recordedById: 'u-france', spentOn: TODAY };
  const mineYesterday = { recordedById: 'u-france', spentOn: '2026-12-01' };
  const someoneElses = { recordedById: 'u-raul', spentOn: TODAY };
  const nobodys = { recordedById: null, spentOn: TODAY };

  for (const e of [mineToday, mineYesterday, someoneElses, nobodys]) {
    assert.equal(canRemoveExpense(owner, e, TODAY), true);
  }
  assert.equal(canRemoveExpense(staff, mineToday, TODAY), true);
  assert.equal(canRemoveExpense(staff, mineYesterday, TODAY), false);
  assert.equal(canRemoveExpense(staff, someoneElses, TODAY), false);
  assert.equal(canRemoveExpense(staff, nobodys, TODAY), false);
});

test('what the form may send: a real amount, one of the six kinds, a real day', () => {
  const ok = expenseSchema.parse({ amount: '1,250.50', category: 'PARTS', method: 'GCASH', note: '  Oil filter  ' });
  assert.equal(ok.amount, 1250.5);
  assert.equal(ok.method, 'GCASH');
  assert.equal(ok.note, 'Oil filter');
  assert.equal(ok.spentOn, null);

  // Cash is assumed; an empty note is no note; today is left to the server.
  const bare = expenseSchema.parse({ amount: 80, category: 'OTHER', note: '   ', spentOn: '' });
  assert.equal(bare.method, 'CASH');
  assert.equal(bare.note, null);
  assert.equal(bare.spentOn, null);

  for (const amount of ['', '0', '-5', 'abc', '0.004', '100000000']) {
    assert.equal(expenseSchema.safeParse({ amount, category: 'PARTS' }).success, false, `amount ${amount}`);
  }
  assert.equal(expenseSchema.safeParse({ amount: '10', category: 'BRIBE' }).success, false);
  assert.equal(expenseSchema.safeParse({ amount: '10' }).success, false);
  assert.equal(expenseSchema.safeParse({ amount: '10', category: 'PARTS', method: 'CARD' }).success, false);
  assert.equal(expenseSchema.safeParse({ amount: '10', category: 'PARTS', spentOn: '2026-02-30' }).success, false);
  assert.equal(expenseSchema.parse({ amount: '10', category: 'PARTS', spentOn: '2026-12-01' }).spentOn, '2026-12-01');

  // A remark longer than the form allows is cut, not refused.
  assert.equal(expenseSchema.parse({ amount: '10', category: 'PARTS', note: 'x'.repeat(500) }).note!.length, 200);
  // Every category the page offers is one the server accepts.
  for (const category of EXPENSE_CATEGORIES) {
    assert.equal(expenseSchema.safeParse({ amount: '1', category }).success, true);
  }
});

test('the day an expense is recorded for: today, an earlier day for the owner only, never tomorrow', () => {
  const owner = { today: TODAY, canBackdate: true };
  const staff = { today: TODAY, canBackdate: false };
  assert.deepEqual(resolveExpenseDay({ requested: null, ...staff }), { ok: true, day: TODAY });
  assert.deepEqual(resolveExpenseDay({ requested: TODAY, ...staff }), { ok: true, day: TODAY });
  assert.deepEqual(resolveExpenseDay({ requested: '2026-12-01', ...staff }), { ok: false, reason: 'forbidden' });
  assert.deepEqual(resolveExpenseDay({ requested: '2026-12-01', ...owner }), { ok: true, day: '2026-12-01' });
  assert.deepEqual(resolveExpenseDay({ requested: '2026-12-03', ...owner }), { ok: false, reason: 'future' });
  assert.deepEqual(resolveExpenseDay({ requested: '2026-12-03', ...staff }), { ok: false, reason: 'future' });
});
