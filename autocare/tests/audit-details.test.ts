/**
 * The activity log in the owner's words (lib/audit-details.ts).
 *
 * Every action the app records is put through it with the details the app
 * really stores, in all six languages: nothing may come out as a code, a
 * database id or a message key.
 *
 * Run with:  npm test
 */

import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { createTranslator } from 'next-intl';
import { AUDIT_ACTIONS, type AuditAction } from '../lib/audit.ts';
import { auditDetails, type Say } from '../lib/audit-details.ts';
import { formatPeso } from '../lib/calc.ts';
import { intlTagFor, localeCodes } from '../i18n/locales.ts';

const DAY = '2026-12-25';

/** What each action stores: copied from the calls to audit() in the code. */
const STORED: Record<AuditAction, unknown[]> = {
  LOGIN: [null],
  LOGOUT: [null],
  ACCEPT_POLICY: [null],
  LOGIN_FAILED: [
    { username: 'jun', reason: 'wrong_password', attempts: 2 },
    { username: 'jum', reason: 'unknown_username' },
    { username: 'jun', reason: 'locked' },
    { username: 'jun', reason: 'inactive' },
  ],
  ACCOUNT_LOCKED: [{ username: 'jun', minutes: 15 }],
  CREATE_JOB: [{ jobNumber: 'JOB-2026-0007', total: 1450.5, status: 'PARTIAL' }],
  UPDATE_JOB: [{ jobNumber: 'JOB-2026-0007', total: 1450.5, status: 'PAID' }],
  DELETE_JOB: [{ jobNumber: 'JOB-2026-0007', customer: 'Connie Peñaflor', total: 850, soft: true }],
  PURGE_JOB: [{ jobNumber: 'JOB-2026-0007', customer: 'Connie Peñaflor', total: 850 }],
  RESTORE_JOB: [{ jobNumber: 'JOB-2026-0007' }],
  CLOSE_REMINDER: [{ jobNumber: 'JOB-2026-0007' }],
  REOPEN_REMINDER: [{ jobNumber: 'JOB-2026-0007' }],
  RECEIVE_PAYMENT: [
    { jobNumber: 'JOB-2026-0007', amount: 600, method: 'CASH', balanceBefore: 1000, balanceAfter: 400 },
    { jobNumber: 'JOB-2026-0007', amount: 400, method: 'GCASH', balanceBefore: 400, balanceAfter: 0 },
  ],
  CREATE_CUSTOMER: [{ fullName: 'Connie Peñaflor' }, { fullName: 'Connie Peñaflor', via: 'job-wizard' }],
  UPDATE_CUSTOMER: [{ fullName: 'Connie Peñaflor' }],
  DELETE_CUSTOMER: [{ fullName: 'Connie Peñaflor' }],
  CREATE_VEHICLE: [{ plateNumber: 'NBC 1234', via: 'job-wizard' }],
  UPDATE_VEHICLE: [{ plateNumber: 'NBC 1234' }],
  DELETE_VEHICLE: [{ plateNumber: 'NBC 1234' }],
  CREATE_SERVICE: [
    { name: 'Change Oil', defaultPrice: 850, isActive: true, remindAfterMonths: 3, remindAfterKm: 5000 },
  ],
  UPDATE_SERVICE: [
    { name: 'Change Oil', defaultPrice: 900, isActive: true, remindAfterMonths: null, remindAfterKm: null },
    { name: 'Change Oil', isActive: false },
  ],
  DELETE_SERVICE: [{ name: 'Change Oil' }],
  CREATE_USER: [{ username: 'jun', role: 'STAFF' }],
  UPDATE_USER: [
    { username: 'jun', isActive: false },
    { username: 'jun', isActive: true },
    { username: 'jun', unlocked: true },
  ],
  DELETE_USER: [{ username: 'jun' }],
  RESET_PASSWORD: [{ username: 'jun' }],
  CHANGE_OWN_PASSWORD: [{ username: 'jun' }],
  SHOP_SETUP: [{ shopName: 'Talyer ni Mang Ben', starterServices: true }],
  UPDATE_SETTINGS: [{ name: 'Talyer ni Mang Ben' }, { accent: 'asul' }, { logo: 'updated' }, { logo: 'removed' }],
  EXPORT_DATA: [{ format: 'csv', count: 1 }, { format: 'json', count: 8 }],
  CREATE_EXPENSE: [
    { amount: 1250, category: 'PARTS', method: 'CASH', spentOn: DAY, note: 'oil filter para sa Vios' },
    { amount: 99, category: 'OTHER', method: 'GCASH', spentOn: '2026-12-12', note: null },
  ],
  DELETE_EXPENSE: [{ amount: 1250, category: 'PARTS', spentOn: DAY }],
  RESTORE_EXPENSE: [{ amount: 1250, category: 'PARTS', spentOn: DAY }],
};

/** Entries about nothing but the person, who is named on the line below. */
const ONLY_WHO: AuditAction[] = ['LOGIN', 'LOGOUT', 'ACCEPT_POLICY'];

function reader(locale: string) {
  const say = createTranslator({
    locale: intlTagFor(locale),
    messages: JSON.parse(readFileSync(`messages/${locale}.json`, 'utf8')),
    onError: (error) => assert.fail(`${locale}: ${error.message}`),
  }) as unknown as Say;
  return (action: string, metadata: unknown) =>
    auditDetails({ action, metadata, day: DAY }, say, {
      money: (amount) => formatPeso(amount, intlTagFor(locale)),
      date: (ymd) => `«${ymd}»`,
    });
}

test('every entry says something, in every language, and nothing in code', () => {
  for (const locale of localeCodes) {
    const read = reader(locale);
    for (const action of AUDIT_ACTIONS) {
      for (const metadata of STORED[action]) {
        const { subject, customer, facts } = read(action, metadata);
        const said = [subject, customer, ...facts].filter((x): x is string => x !== null);
        const where = `${locale} ${action} ${JSON.stringify(metadata)} → ${said.join(' | ')}`;
        assert.equal(said.length > 0, !ONLY_WHO.includes(action), where);
        for (const words of said) {
          assert.ok(words.trim(), where);
          assert.doesNotMatch(words, /undefined|null|NaN|\[object/, where);
          // A stored code (WITH_JOB, wrong_password, PARTIAL) or a message key.
          assert.doesNotMatch(words, /\b[a-z]+_[a-z]+|\b(CASH|GCASH|PAID|UNPAID|PARTIAL|STAFF|PARTS|OTHER)\b/, where);
          assert.doesNotMatch(words, /\b[a-z]+\.[a-z]+[A-Z_]/, where);
        }
      }
    }
  }
});

test('the ones an owner looks for', () => {
  const read = reader('fil');
  const say = (action: AuditAction, i = 0) => {
    const { subject, customer, facts } = read(action, STORED[action][i]);
    return [subject, customer, ...facts].filter(Boolean).join(' · ');
  };
  assert.equal(say('CREATE_JOB'), 'JOB-2026-0007 · Kabuuan: ₱1,450.50 · May bayad pa lang');
  assert.equal(say('DELETE_JOB'), 'JOB-2026-0007 · Connie Peñaflor · Kabuuan: ₱850.00');
  assert.equal(say('RECEIVE_PAYMENT'), 'JOB-2026-0007 · ₱600.00 · Cash · Kulang pa: ₱400.00');
  assert.equal(say('RECEIVE_PAYMENT', 1), 'JOB-2026-0007 · ₱400.00 · GCash · Bayad na');
  assert.equal(say('LOGIN_FAILED'), '@jun · Sunod-sunod na mali: 2');
  assert.equal(say('UPDATE_USER'), '@jun · Naka-off na ang account.');
  // An expense typed in later says which day it was for; one of the day does not.
  assert.equal(say('CREATE_EXPENSE'), 'Piyesa · oil filter para sa Vios · ₱1,250.00 · Cash sa kaha');
  assert.equal(say('CREATE_EXPENSE', 1), 'Iba pa · ₱99.00 · GCash · «2026-12-12»');
});

test('an entry it cannot read is left blank, not printed raw', () => {
  const read = reader('fil');
  const nothing = { subject: null, customer: null, facts: [] };
  assert.deepEqual(read('SOMETHING_NEW', { secretCode: 'x' }), nothing);
  assert.deepEqual(read('CREATE_JOB', null), nothing);
  assert.deepEqual(read('CREATE_JOB', ['a']), nothing);
  assert.deepEqual(read('CREATE_JOB', { jobNumber: 7, total: '850', status: 'NEW_KIND' }), nothing);
});

test('the samples above are what the code stores', () => {
  // Every key handed to audit() in the code has to be in a sample here, so a new
  // detail cannot be stored without deciding how the owner is told.
  const files = (dir: string): string[] =>
    readdirSync(dir, { withFileTypes: true }).flatMap((e) =>
      e.isDirectory() ? files(join(dir, e.name)) : /\.tsx?$/.test(e.name) ? [join(dir, e.name)] : [],
    );
  const known = new Set(
    Object.values(STORED).flat().flatMap((m) => (m ? Object.keys(m as object) : [])),
  );
  const unknown: string[] = [];
  let calls = 0;
  for (const file of ['app', 'lib'].flatMap(files)) {
    const source = readFileSync(file, 'utf8');
    for (const call of source.matchAll(/await audit\(\{([\s\S]*?)\n\s*\}\);/g)) {
      calls += 1;
      const metadata = /metadata: \{([\s\S]*?)\}/.exec(call[1]!)?.[1] ?? '';
      for (const part of metadata.split(/[,\n]/)) {
        const key = /^\s*(\w+)\s*(?::|$)/.exec(part.replace(/\/\/.*/, ''))?.[1];
        if (key && !known.has(key)) unknown.push(`${file}: ${key}`);
      }
    }
  }
  assert.deepEqual(unknown, []);
  assert.ok(calls >= 25, `only ${calls} calls found — is audit() called differently now?`);
});
