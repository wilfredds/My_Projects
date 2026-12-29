/**
 * Installing AutoCare for a shop: the settings are checked while the site is
 * being built, and migrations always run over the direct address.
 */
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { checkSettings, directAddress } from '../scripts/install-settings';

const NEON = 'postgresql://neondb_owner:npg_Ab12Cd34Ef56@ep-calm-sun-a1b2c3d4.ap-southeast-1.aws.neon.tech/neondb?sslmode=require&channel_binding=require';
const POOLED = NEON.replace('a1b2c3d4.', 'a1b2c3d4-pooler.');
const READY = { DATABASE_URL: NEON, AUTH_SECRET: 'k3J9'.repeat(11), SETUP_CODE: 'mangben-2026-setup' };

test('migrations run over the direct address, whichever one the shop was given', () => {
  assert.notEqual(POOLED, NEON);
  assert.equal(directAddress(POOLED), NEON);
  assert.equal(directAddress(NEON), NEON);
  // A longer host, as newer Neon regions have.
  assert.equal(
    directAddress('postgresql://u:p@ep-x-1-pooler.c-2.ap-southeast-1.aws.neon.tech/db'),
    'postgresql://u:p@ep-x-1.c-2.ap-southeast-1.aws.neon.tech/db',
  );
});

test('nothing but the host is touched, and other databases are left alone', () => {
  for (const address of [
    'postgresql://autocare:autocare@localhost:5432/autocare?schema=public',
    // The word somewhere else than at the end of the host's first part.
    'postgresql://u:my-pooler.pass@ep-x-1.ap-southeast-1.aws.neon.tech/db-pooler.x',
    'postgresql://postgres.abc:p@aws-0-ap-southeast-1.pooler.supabase.com:5432/postgres',
  ]) {
    assert.equal(directAddress(address), address);
  }
  assert.equal(
    directAddress('postgresql://u:p%40ss@ep-x-1-pooler.sin.neon.tech:5432/db?sslmode=require'),
    'postgresql://u:p%40ss@ep-x-1.sin.neon.tech:5432/db?sslmode=require',
  );
});

test('a shop with everything set has nothing to put right', () => {
  assert.deepEqual(checkSettings(READY), { missing: [], warnings: [] });
  assert.deepEqual(checkSettings({ ...READY, DATABASE_URL: POOLED }), { missing: [], warnings: [] });
  // A shop that is already set up no longer needs its code.
  assert.deepEqual(checkSettings({ ...READY, SETUP_CODE: undefined }), { missing: [], warnings: [] });
  // Auth.js also reads the older name.
  const { AUTH_SECRET, ...rest } = READY;
  assert.deepEqual(checkSettings({ ...rest, NEXTAUTH_SECRET: AUTH_SECRET }), { missing: [], warnings: [] });
});

test('what is missing stops the build, and is named', () => {
  const nothing = checkSettings({});
  assert.equal(nothing.missing.length, 2);
  assert.match(nothing.missing[0]!, /^DATABASE_URL is missing/);
  assert.match(nothing.missing[1]!, /^AUTH_SECRET is missing/);
  assert.equal(checkSettings({ ...READY, AUTH_SECRET: '  ' }).missing.length, 1);
});

test('an address pasted with something around it is caught before it is used', () => {
  for (const pasted of [
    `psql '${NEON}'`,
    `"${NEON}"`,
    `${NEON} `,
    `DATABASE_URL=${NEON}`,
    NEON.replace('postgresql://', ''),
    'https://console.neon.tech/app/projects/calm-sun',
    'postgresql://',
  ]) {
    const { missing } = checkSettings({ ...READY, DATABASE_URL: pasted });
    assert.equal(missing.length, 1, pasted);
    assert.match(missing[0]!, /^DATABASE_URL is not a database address/);
  }
});

test('a weak secret or a short setup code is pointed out, without stopping a shop that runs', () => {
  const { missing, warnings } = checkSettings({ ...READY, AUTH_SECRET: 'talyer123', SETUP_CODE: 'abc' });
  assert.deepEqual(missing, []);
  assert.equal(warnings.length, 2);
  assert.match(warnings[0]!, /^AUTH_SECRET is shorter/);
  assert.match(warnings[1]!, /^SETUP_CODE is shorter/);
});

test('no message repeats what was typed: build logs get shared', () => {
  const typed = { DATABASE_URL: `psql '${NEON}'`, AUTH_SECRET: 'talyer123', SETUP_CODE: 'abc' };
  const { missing, warnings } = checkSettings(typed);
  const log = [...missing, ...warnings].join('\n');
  for (const value of ['npg_', 'neondb_owner', 'ep-calm-sun', 'talyer123', 'abc']) {
    assert.ok(!log.includes(value), value);
  }
});

test('Vercel builds with that script, and runs the app next to the database', () => {
  const vercel = JSON.parse(readFileSync('vercel.json', 'utf8'));
  const scripts = JSON.parse(readFileSync('package.json', 'utf8')).scripts;
  assert.equal(vercel.buildCommand, 'npm run build:vercel');
  assert.equal(scripts['build:vercel'], 'tsx scripts/vercel-build.ts');
  // Singapore. Vercel's own default is Washington, D.C.: every query would
  // cross the Pacific and back.
  assert.deepEqual(vercel.regions, ['sin1']);
});
