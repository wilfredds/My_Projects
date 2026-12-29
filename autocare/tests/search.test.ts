/**
 * Finding people and cars the way they are typed (lib/search.ts).
 *
 * The same rules exist once more as SQL; tests/search-db.test.ts checks that
 * the two give the same answers.
 *
 * Run with:  npm test
 */

import test from 'node:test';
import assert from 'node:assert/strict';
import {
  FOLD_FROM,
  FOLD_TO,
  customerMatches,
  fold,
  nameKey,
  phoneForSheet,
  phoneKey,
  plateKey,
  readQuery,
} from '../lib/search.ts';

const connie = {
  fullName: "Ma. Concepción 'Connie' Peñaflor",
  phone: '+63 917 123 4567',
  vehicles: [{ plateNumber: 'NBC 1234' }, { plateNumber: '1301-0012345' }],
};

test('a customer is found by any part of the name, in any order, with or without the ñ', () => {
  for (const q of ['peñaflor', 'PENAFLOR', 'concepcion', 'penaflor connie', 'ma. con', '  Connie ']) {
    assert.ok(customerMatches(connie, q), q);
  }
  assert.ok(!customerMatches(connie, 'penaflor pedro'), 'every word has to match');
  assert.ok(customerMatches(connie, ''), 'nothing typed shows everyone');
});

test('…by plate, however it is spaced', () => {
  for (const q of ['NBC 1234', 'nbc1234', 'NBC-1234', 'nbc', '1234', '13010012345']) {
    assert.ok(customerMatches(connie, q), q);
  }
  assert.ok(!customerMatches(connie, 'NBD 1234'));
});

test('…by phone, with 0 or with +63', () => {
  for (const q of ['09171234567', '0917 123', '+63 917', '639171234567', '917-123-4567']) {
    assert.ok(customerMatches(connie, q), q);
  }
  assert.ok(!customerMatches(connie, '0918'));
  assert.ok(!customerMatches({ ...connie, phone: null, vehicles: [] }, '0917'));
});

test('one letter or two digits do not match every plate and number', () => {
  assert.deepEqual(readQuery('a'), { words: ['a'], plate: '', phone: '' });
  assert.deepEqual(readQuery('09'), { words: ['09'], plate: '09', phone: '' });
  assert.equal(readQuery('0917').phone, '0917');
  // Letters mean it is not a phone number, whatever digits are in it.
  assert.equal(readQuery('NBC 1234').phone, '');
});

test('names that are the same person written twice compare equal', () => {
  assert.equal(nameKey('Ma. Cruz'), nameKey('ma cruz'));
  assert.equal(nameKey("JUAN  DELA CRUZ, JR."), nameKey('Juan dela Cruz Jr'));
  assert.equal(nameKey('Peñaflor'), nameKey('penaflor'));
  assert.notEqual(nameKey('Juan Cruz'), nameKey('Juana Cruz'));
  // Names in other scripts are kept, not emptied.
  assert.equal(nameKey('田中 太郎'), '田中 太郎');
});

test('plates and phone numbers are reduced to what identifies them', () => {
  assert.equal(plateKey(' nbc-1234 '), 'NBC1234');
  assert.equal(phoneKey('+63 917 123 4567'), '09171234567');
  assert.equal(phoneKey('639171234567'), '09171234567');
  assert.equal(phoneKey('9171234567'), '09171234567');
  assert.equal(phoneKey('0917-123-4567'), '09171234567');
  assert.equal(phoneKey('(046) 123 4567'), '0461234567');
});

test('a phone number keeps its first 0 in a spreadsheet', () => {
  // Excel reads "09171234567" as the number 9171234567. Spaces make it text.
  assert.equal(phoneForSheet('09171234567'), '0917 123 4567');
  assert.equal(phoneForSheet('+639171234567'), '0917 123 4567');
  assert.equal(phoneForSheet('0461234567'), '046 123 4567');
  // Two numbers in one field, or a foreign one: left as they were written.
  assert.equal(phoneForSheet('0917 123 4567 / 0918 765 4321'), '0917 123 4567 / 0918 765 4321');
  assert.equal(phoneForSheet('+81 90 1234 5678'), '+81 90 1234 5678');
  assert.equal(phoneForSheet(null), '');
});

test('the table of marked letters is one letter for one letter', () => {
  // PostgreSQL's translate() pairs them up by position.
  assert.equal(Array.from(FOLD_FROM).length, Array.from(FOLD_TO).length);
  assert.equal(new Set(FOLD_FROM).size, Array.from(FOLD_FROM).length, 'no letter twice');
  assert.equal(fold('ÑOÑO Crème Brûlée'), 'nono creme brulee');
  // The same letter written as two characters (n + a combining tilde).
  assert.equal(fold('Pen\u0303aflor'), 'penaflor');
});
