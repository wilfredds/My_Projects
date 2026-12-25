/**
 * Searching against a real database, and the "is this somebody we already
 * have?" checks.
 *
 * The rules for a match are written twice: in lib/search.ts, for the customer
 * list inside the wizard, and as SQL in lib/search-queries.ts, for the pages.
 * If they drift apart, a customer is found on one screen and "wala" on the
 * other, and gets recorded a second time. So both are asked the same questions
 * here, and have to give the same answers.
 *
 * Needs a running database (DATABASE_URL). Run with:
 *   npx tsx tests/search-db.test.ts
 */

import assert from 'node:assert/strict';
import { PrismaClient } from '@prisma/client';
import { customerMatches } from '../lib/search.ts';
import { findByText, findPlate, findSameName } from '../lib/search-queries.ts';

const prisma = new PrismaClient();
const P = 'test-find';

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

const PEOPLE = [
  { key: 'connie', fullName: "Ma. Concepción 'Connie' Peñaflor", phone: '+63 917 123 4567', plates: ['NBC 1234'] },
  { key: 'juan', fullName: 'Juan Dela Cruz, Jr.', phone: '0918-765-4321', plates: ['nbd-1234', '1301-0012345'] },
  { key: 'juan2', fullName: 'JUAN  DELA CRUZ JR', phone: null, plates: [] },
  { key: 'office', fullName: 'Tanza Hauling & Trucking 100%', phone: '(046) 123 4567', plates: ['FLEET_01', 'FLEET-02'] },
  { key: 'nophone', fullName: 'Sofía Ángeles', phone: '', plates: ['ABC1234'] },
  { key: 'kanji', fullName: '田中 太郎', phone: '639175550000', plates: [] },
  { key: 'landline', fullName: 'Nena', phone: '6346 416 0000', plates: ['X 1'] },
];

const idOf = (key: string) => `${P}-${key}`;
const vehicleId = (key: string, i: number) => `${P}-${key}-car-${i}`;

async function cleanUp() {
  await prisma.vehicle.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.customer.deleteMany({ where: { id: { startsWith: P } } });
  await prisma.user.deleteMany({ where: { username: P } });
}

/** The people a search brings up on the customers page, of the ones made here. */
async function onThePage(query: string): Promise<string[]> {
  const found = await findByText(prisma, query);
  return PEOPLE.filter(
    (p) =>
      found.customerIds.includes(idOf(p.key)) ||
      p.plates.some((_, i) => found.vehicleIds.includes(vehicleId(p.key, i))),
  ).map((p) => p.key);
}

/** The same, by the rule the wizard's own list uses. */
const inTheWizard = (query: string) =>
  PEOPLE.filter((p) =>
    customerMatches(
      { fullName: p.fullName, phone: p.phone, vehicles: p.plates.map((plateNumber) => ({ plateNumber })) },
      query,
    ),
  ).map((p) => p.key);

async function main() {
  console.log('\nSearching\n');
  await cleanUp();

  const user = await prisma.user.create({
    data: { name: 'Search Test', username: P, passwordHash: 'x', role: 'STAFF' },
  });
  for (const p of PEOPLE) {
    await prisma.customer.create({
      data: { id: idOf(p.key), fullName: p.fullName, phone: p.phone, createdById: user.id },
    });
    for (const [i, plateNumber] of p.plates.entries()) {
      await prisma.vehicle.create({
        data: { id: vehicleId(p.key, i), customerId: idOf(p.key), plateNumber },
      });
    }
  }

  await check('by name, plate and phone, the way each is typed', async () => {
    assert.deepEqual(await onThePage('penaflor'), ['connie']);
    assert.deepEqual(await onThePage('PEÑAFLOR ma'), ['connie']);
    assert.deepEqual(await onThePage('nbc1234'), ['connie']);
    assert.deepEqual(await onThePage('NBC-1234'), ['connie']);
    assert.deepEqual(await onThePage('09171234567'), ['connie']);
    assert.deepEqual(await onThePage('+63 918 765'), ['juan']);
    assert.deepEqual(await onThePage('046 123'), ['office']);
    assert.deepEqual(await onThePage('sofia angeles'), ['nophone']);
    assert.deepEqual(await onThePage('田中'), ['kanji']);
    assert.deepEqual(await onThePage('walang ganito'), []);
  });

  await check('the page and the wizard find the same people', async () => {
    const pieces = [
      ...PEOPLE.flatMap((p) => [p.fullName, p.phone ?? '', ...p.plates]),
      ...PEOPLE.flatMap((p) => p.fullName.split(' ')),
      'a', 'e', 'x', '1', '12', '123', '1234', '0', '09', '091', '0917', '639', '63917', '+63', '+63917',
      '46', '046', '63464', '0464', 'cruz juan', 'juan cruz jr', 'juan cruz, jr.', 'nena x', 'x1', 'x 1',
      '%', '_', '100%', 'fleet_0', 'fleet', "'", "connie'", '"', '\\', '(046)', '.', ',', '-', '&', '  ',
      "'; DROP TABLE \"Customer\"; --", '.*', '^', '$1', '\\0',
    ];
    const queries = new Set([
      ...pieces,
      ...pieces.map((q) => q.toUpperCase()),
      ...pieces.map((q) => q.toLowerCase()),
      ...pieces.map((q) => q.slice(1)),
      ...pieces.map((q) => q.slice(0, -1)),
    ]);
    let found = 0;
    for (const q of queries) {
      // Nothing typed is every customer in the wizard, and no search on a page.
      if (!q.trim()) continue;
      const page = await onThePage(q);
      assert.deepEqual(page, inTheWizard(q), `searching for ${JSON.stringify(q)}`);
      found += page.length;
    }
    assert.ok(queries.size > 150 && found > 200, `${queries.size} searches, ${found} matches`);
  });

  await check('nothing typed finds nobody, and touches nothing', async () => {
    for (const q of ['', '   ']) {
      assert.deepEqual(await findByText(prisma, q), { customerIds: [], vehicleIds: [] });
    }
  });

  /* ---------------------------------------------------------- already there */

  await check('a plate already in use is found however it is typed', async () => {
    for (const plate of ['NBC 1234', 'nbc1234', ' NBC-1234 ']) {
      const [found] = await findPlate(prisma, plate);
      assert.equal(found?.id, vehicleId('connie', 0), plate);
      assert.equal(found?.owner, "Ma. Concepción 'Connie' Peñaflor");
    }
    assert.deepEqual(await findPlate(prisma, 'NBC 123'), [], 'part of a plate is another plate');
    assert.deepEqual(await findPlate(prisma, ' - '), []);
    // Saving a car under its own plate is not a duplicate.
    assert.deepEqual(await findPlate(prisma, 'NBC 1234', vehicleId('connie', 0)), []);
  });

  await check('a customer already recorded is found through capitals, spaces and punctuation', async () => {
    const same = async (name: string, except?: string) =>
      (await findSameName(prisma, name, except))
        .filter((c) => c.id.startsWith(P))
        .map((c) => c.id.slice(P.length + 1));
    assert.deepEqual(await same('juan dela cruz jr'), ['juan', 'juan2']);
    assert.deepEqual(await same('Juan Dela Cruz, Jr.', idOf('juan')), ['juan2']);
    assert.deepEqual(await same('ma concepcion connie penaflor'), ['connie']);
    assert.deepEqual(await same('田中 太郎'), ['kanji']);
    assert.deepEqual(await same('Juan Dela Cruz'), [], 'the father is not the son');
    assert.deepEqual(await same('...'), []);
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
