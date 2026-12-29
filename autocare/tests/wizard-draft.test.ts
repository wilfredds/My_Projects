/**
 * A job being typed (components/wizard/draft.ts), and the unfinished job kept
 * on the phone (components/wizard/saved-draft.ts).
 *
 * One promise runs through the first half: whatever is typed, either the job is
 * stopped with a reason, or the total on the screen is the total that is saved.
 *
 * Run with:  npm test
 */

import test from 'node:test';
import assert from 'node:assert/strict';
import { computeJobTotals } from '../lib/calc.ts';
import { jobSchema } from '../lib/validation.ts';
import {
  amountPaidText,
  draftTotals,
  filledLines,
  findProblems,
  reachableStep,
  toSaveInput,
} from '../components/wizard/draft.ts';
import {
  KEEP_DRAFT_MS,
  clearDraft,
  draftKey,
  latestDraft,
  readDraft,
  resumeOn,
  writeDraft,
  type DraftStore,
} from '../components/wizard/saved-draft.ts';
import { emptyDraft, type JobDraft } from '../components/wizard/wizard-types.ts';

const TODAY = '2026-12-25';
const NO_VISIT = { on: null, km: null };

function draftOf(over: Partial<JobDraft> = {}): JobDraft {
  return {
    ...emptyDraft(TODAY),
    customerId: 'c',
    vehicleId: 'v',
    services: [{ key: 's1', serviceId: 'x', serviceName: 'Change Oil', price: '850' }],
    ...over,
  };
}
const part = (over: Partial<JobDraft['parts'][number]> = {}) => ({
  key: 'p1',
  partName: 'Oil filter',
  quantity: '1',
  unitPrice: '385',
  ...over,
});
/** Problems as "step field message", which is what a person meets. */
const problems = (over: Partial<JobDraft>) =>
  findProblems(draftOf(over), TODAY).map((p) => `${p.step} ${p.field} ${p.messageKey}`);

/* ------------------------------------------------------------- the promise */

test('whatever is typed is stopped with a reason, or saved with the total shown', () => {
  const amounts = ['', '0', '250', '1,450.50', '₱ 99', '1450,50', '-5', 'abc', '.5', '1.999', '100000000'];
  let saved = 0;
  let stopped = 0;
  for (const price of amounts) {
    for (const labor of amounts) {
      for (const discount of ['', '100', '1,000', 'x']) {
        for (const paid of ['', '1,000', '50.25', 'full', '-1']) {
          const draft = draftOf({
            services: [{ key: 's1', serviceId: null, serviceName: 'Tune-up', price }],
            parts: [part({ quantity: '', unitPrice: price }), part({ key: 'p2', partName: '', unitPrice: '' })],
            laborCharge: labor,
            discount,
            amountPaid: paid === 'full' ? '' : paid,
            paidInFull: paid === 'full',
          });
          const found = findProblems(draft, TODAY);
          const server = jobSchema.safeParse(toSaveInput(draft, NO_VISIT));
          const what = JSON.stringify({ price, labor, discount, paid });
          // The phone and the server agree on what may be saved…
          assert.equal(server.success, found.length === 0, `${what} ${found[0]?.messageKey}`);
          if (!server.success) {
            stopped += 1;
            continue;
          }
          // …and on what it comes to.
          assert.deepEqual(computeJobTotals(server.data), draftTotals(draft), what);
          saved += 1;
        }
      }
    }
  }
  assert.ok(saved > 200 && stopped > 200, `${saved} saved, ${stopped} stopped`);
});

/* ------------------------------------------------------------------- lines */

test('a row added and left blank is not there; a blank quantity is one', () => {
  const draft = draftOf({
    services: [
      { key: 's1', serviceId: 'x', serviceName: 'Carwash', price: '250' },
      { key: 's2', serviceId: null, serviceName: '  ', price: '' },
    ],
    parts: [part({ quantity: '' }), part({ key: 'p2', partName: '', unitPrice: '', quantity: '1' })],
  });
  assert.deepEqual(filledLines(draft).services.map((s) => s.key), ['s1']);
  assert.deepEqual(filledLines(draft).parts.map((p) => [p.key, p.quantity]), [['p1', '1']]);
  assert.equal(draftTotals(draft).total, 635);
  assert.deepEqual(findProblems(draft, TODAY), []);
});

test('problems are found on the step and the field they belong to', () => {
  assert.deepEqual(problems({}), []);
  assert.deepEqual(problems({ parts: [part({ partName: '' })] }), ['parts p1-name errors.partNameRequired']);
  assert.deepEqual(problems({ parts: [part({ quantity: '2.5' })] }), ['parts p1-qty errors.wholeNumber']);
  assert.deepEqual(problems({ parts: [part({ quantity: '0' })] }), ['parts p1-qty errors.quantityMin']);
  assert.deepEqual(problems({ parts: [part({ unitPrice: 'abc' })] }), ['parts p1-price errors.invalidNumber']);
  assert.deepEqual(problems({ services: [{ key: 's1', serviceId: null, serviceName: '', price: '50' }] }), [
    'services s1-name errors.serviceNameRequired',
  ]);
  assert.deepEqual(problems({ odometer: 'marami' }), ['vehicle odometer errors.invalidNumber']);
  assert.deepEqual(problems({ discount: '900' }), ['charges discount errors.discountTooHigh']);
  assert.deepEqual(problems({ services: [] }), ['charges labor errors.jobEmpty']);
  assert.deepEqual(problems({ amountPaid: '1,000' }), ['payment amount-paid errors.amountPaidTooHigh']);
  assert.deepEqual(problems({ date: '' }), ['review job-date errors.invalidDate']);
  assert.deepEqual(problems({ date: '2026-12-26' }), ['review job-date errors.futureDate']);
  assert.deepEqual(problems({ customerId: null, vehicleId: null }), [
    'customer customer wizard.missingCustomer',
    'vehicle vehicle wizard.missingVehicle',
  ]);
});

/* ----------------------------------------------------------------- payment */

test('"paid in full" stays in full when a price is corrected afterwards', () => {
  const draft = draftOf({ paidInFull: true, paymentMethod: 'CASH' });
  assert.equal(amountPaidText(draft), '850.00');
  const corrected = { ...draft, services: [{ ...draft.services[0]!, price: '1,200' }] };
  assert.equal(amountPaidText(corrected), '1200.00');
  assert.equal(draftTotals(corrected).balance, 0);
  assert.equal(draftTotals(corrected).status, 'PAID');
  assert.equal(toSaveInput(corrected, NO_VISIT).amountPaid, '1200.00');
});

test('"how it was paid" is only kept when something was paid', () => {
  assert.equal(toSaveInput(draftOf({ amountPaid: '500', paymentMethod: 'GCASH' }), NO_VISIT).paymentMethod, 'GCASH');
  assert.equal(toSaveInput(draftOf({ amountPaid: '', paymentMethod: 'CASH' }), NO_VISIT).paymentMethod, null);
  assert.equal(toSaveInput(draftOf({ amountPaid: '0', paymentMethod: 'CASH' }), NO_VISIT).paymentMethod, null);
});

test('no step past the car opens before there is a customer and a car', () => {
  const nobody = emptyDraft(TODAY);
  assert.equal(reachableStep('review', nobody), 'customer');
  assert.equal(reachableStep('review', { ...nobody, customerId: 'c' }), 'vehicle');
  assert.equal(reachableStep('customer', { ...nobody, customerId: 'c' }), 'customer');
  assert.equal(reachableStep('review', { ...nobody, customerId: 'c', vehicleId: 'v' }), 'review');
});

/* ------------------------------------------------- kept on the phone */

/** localStorage, without a browser. */
function fakeStore(): DraftStore & { items: Map<string, string> } {
  const items = new Map<string, string>();
  return {
    items,
    get length() {
      return items.size;
    },
    key: (i) => Array.from(items.keys())[i] ?? null,
    getItem: (k) => items.get(k) ?? null,
    setItem: (k, v) => void items.set(k, v),
    removeItem: (k) => void items.delete(k),
  };
}
const NOW = Date.UTC(2026, 11, 25, 4);
const kept = (over: Partial<Parameters<typeof writeDraft>[1]> = {}) => ({
  startedOn: TODAY,
  requestId: 'request-1',
  step: 'charges' as const,
  draft: draftOf(),
  ...over,
});

test('an unfinished job is there again, with its step and its request id', () => {
  const store = fakeStore();
  const key = draftKey('user-1', 'new');
  writeDraft(key, kept(), store, NOW);
  const back = readDraft(key, store, NOW + 60_000);
  assert.equal(back?.step, 'charges');
  assert.equal(back?.requestId, 'request-1');
  assert.deepEqual(back?.draft, draftOf());
  clearDraft(key, store);
  assert.equal(readDraft(key, store, NOW), null);
});

test('it is kept for a day and no longer', () => {
  const store = fakeStore();
  const key = draftKey('user-1', 'new');
  writeDraft(key, kept(), store, NOW);
  assert.ok(readDraft(key, store, NOW + KEEP_DRAFT_MS - 1));
  assert.equal(readDraft(key, store, NOW + KEEP_DRAFT_MS), null);
  assert.equal(store.items.size, 0, 'and it is gone from the phone');
});

test('each account has its own; changes to an old job are not "the last new job"', () => {
  const store = fakeStore();
  writeDraft(draftKey('user-1', 'new'), kept({ requestId: 'older' }), store, NOW);
  writeDraft(draftKey('user-1', 'customer=9'), kept({ requestId: 'newer' }), store, NOW + 1000);
  writeDraft(draftKey('user-1', 'edit=j1'), kept({ requestId: 'edit' }), store, NOW + 2000);
  writeDraft(draftKey('user-2', 'new'), kept({ requestId: 'theirs' }), store, NOW + 3000);

  assert.equal(latestDraft('user-1', store, NOW + 4000)?.saved.requestId, 'newer');
  assert.equal(latestDraft('user-2', store, NOW + 4000)?.saved.requestId, 'theirs');
  assert.equal(latestDraft('user-3', store, NOW + 4000), null);
});

test('a job started last night and finished this morning is dated today', () => {
  const saved = { ...kept(), v: 1 as const, savedAt: NOW };
  assert.equal(resumeOn(saved, '2026-12-26').date, '2026-12-26');
  // A date picked by hand is kept.
  const picked = { ...saved, draft: draftOf({ date: '2026-12-20' }) };
  assert.equal(resumeOn(picked, '2026-12-26').date, '2026-12-20');
});

test('damaged storage, or none at all, never breaks the page', () => {
  const store = fakeStore();
  const key = draftKey('user-1', 'new');
  for (const text of [
    'not json',
    'null',
    '{"v":1}',
    JSON.stringify({ ...kept(), v: 99, savedAt: NOW }),
    JSON.stringify({ ...kept({ step: 'nowhere' as never }), v: 1, savedAt: NOW }),
    JSON.stringify({ ...kept(), v: 1, savedAt: NOW, draft: { ...draftOf(), services: [{}] } }),
  ]) {
    store.items.set(key, text);
    assert.equal(readDraft(key, store, NOW), null, text);
    assert.equal(store.items.size, 0, 'and it is cleared away');
  }

  const locked: DraftStore = {
    length: 1,
    key: () => {
      throw new Error('denied');
    },
    getItem: () => {
      throw new Error('denied');
    },
    setItem: () => {
      throw new Error('full');
    },
    removeItem: () => {
      throw new Error('denied');
    },
  };
  writeDraft(key, kept(), locked, NOW);
  assert.equal(readDraft(key, locked, NOW), null);
  assert.equal(latestDraft('user-1', locked, NOW), null);
  assert.equal(readDraft(key, null, NOW), null);
});
