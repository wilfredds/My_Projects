import { test } from 'node:test';
import assert from 'node:assert/strict';
import { summarizePayments, type ClosingPayment } from '../lib/payments';

const DAY = '2026-11-24';
let n = 0;

function payment(over: Partial<ClosingPayment>): ClosingPayment {
  n += 1;
  return {
    id: `p${n}`,
    recordedAt: new Date('2026-11-24T02:00:00Z'),
    amount: 0,
    method: 'CASH',
    kind: 'WITH_JOB',
    jobId: `j${n}`,
    jobNumber: `JOB-${n}`,
    jobDay: DAY,
    customer: 'Customer',
    plate: 'ABC 123',
    receivedById: 'u-raul',
    receivedBy: 'Raul',
    ...over,
  };
}

test('a day with no payments closes at zero, with every method listed', () => {
  const s = summarizePayments([], DAY);
  assert.equal(s.total, 0);
  assert.equal(s.count, 0);
  assert.equal(s.cash, 0);
  assert.equal(s.collected, 0);
  assert.deepEqual(s.byReceiver, []);
  assert.deepEqual(Object.keys(s.byMethod), ['CASH', 'GCASH', 'OTHER', 'NONE']);
  assert.deepEqual(s.byMethod.CASH, { amount: 0, count: 0 });
});

test('the cash line is only the cash: GCash and unspecified money are kept apart', () => {
  const s = summarizePayments(
    [
      payment({ amount: 1000, method: 'CASH' }),
      payment({ amount: 4580, method: 'GCASH' }),
      payment({ amount: 250.5, method: 'CASH' }),
      payment({ amount: 300, method: 'OTHER' }),
      payment({ amount: 120, method: null }),
    ],
    DAY,
  );
  assert.equal(s.total, 6250.5);
  assert.equal(s.count, 5);
  assert.equal(s.cash, 1250.5);
  assert.deepEqual(s.byMethod, {
    CASH: { amount: 1250.5, count: 2 },
    GCASH: { amount: 4580, count: 1 },
    OTHER: { amount: 300, count: 1 },
    NONE: { amount: 120, count: 1 },
  });
  // The methods always add back up to the total.
  const sum = Object.values(s.byMethod).reduce((a, m) => a + Math.round(m.amount * 100), 0);
  assert.equal(sum, Math.round(s.total * 100));
});

test('centavos are added as whole numbers, so nothing drifts', () => {
  // 0.1 + 0.2 is 0.30000000000000004 in floating point.
  const s = summarizePayments(
    [payment({ amount: 0.1 }), payment({ amount: 0.2 }), payment({ amount: 0.7 })],
    DAY,
  );
  assert.equal(s.total, 1);
  assert.equal(s.cash, 1);
});

test('who received it: by account, largest first, with each one’s cash', () => {
  const s = summarizePayments(
    [
      payment({ amount: 500, method: 'CASH', receivedById: 'u-raul', receivedBy: 'Raul' }),
      payment({ amount: 2000, method: 'GCASH', receivedById: 'u-france', receivedBy: 'France' }),
      payment({ amount: 300, method: 'CASH', receivedById: 'u-france', receivedBy: 'France' }),
      payment({ amount: 50, method: 'CASH', receivedById: null, receivedBy: null }),
    ],
    DAY,
  );
  assert.deepEqual(s.byReceiver, [
    { id: 'u-france', name: 'France', total: 2300, cash: 300, count: 2 },
    { id: 'u-raul', name: 'Raul', total: 500, cash: 500, count: 1 },
    { id: null, name: null, total: 50, cash: 50, count: 1 },
  ]);
});

test('two people with the same name are not merged', () => {
  const s = summarizePayments(
    [
      payment({ amount: 100, receivedById: 'u-1', receivedBy: 'Jun' }),
      payment({ amount: 200, receivedById: 'u-2', receivedBy: 'Jun' }),
    ],
    DAY,
  );
  assert.equal(s.byReceiver.length, 2);
  assert.deepEqual(
    s.byReceiver.map((r) => [r.id, r.total]),
    [
      ['u-2', 200],
      ['u-1', 100],
    ],
  );
});

test('a correction is taken off, so every figure is net', () => {
  const s = summarizePayments(
    [
      payment({ amount: 1000, method: 'CASH' }),
      payment({ amount: -200, method: 'CASH', kind: 'ADJUSTMENT' }),
    ],
    DAY,
  );
  assert.equal(s.total, 800);
  assert.equal(s.cash, 800);
  assert.equal(s.count, 2);
  assert.deepEqual(s.byReceiver, [{ id: 'u-raul', name: 'Raul', total: 800, cash: 800, count: 2 }]);
});

test('old debt collected is money for an earlier day’s work, whatever the payment is called', () => {
  const s = summarizePayments(
    [
      // Paid with today's job.
      payment({ amount: 400, kind: 'WITH_JOB', jobDay: DAY }),
      // Today's job, the balance settled later the same afternoon: not an old debt.
      payment({ amount: 600, kind: 'COLLECTED', jobDay: DAY }),
      // Last week's job, paid today: an old debt.
      payment({ amount: 1500, kind: 'COLLECTED', jobDay: '2026-11-17' }),
    ],
    DAY,
  );
  assert.equal(s.total, 2500);
  assert.equal(s.collected, 1500);
});
