import { test } from 'node:test';
import assert from 'node:assert/strict';
import { APP_ICONS, brandVersion, buildManifest, isAppIconFile, shortName } from '../lib/app-install';

const shop = { name: 'HI-OCTEN CAR CARE SERVICES', accent: 'kahel' as const, logo: null };
const labels = { description: 'd', newJob: 'New', collect: 'Collect', reminders: 'Due' };

test('the label under the icon: whole words that fit in 12 characters', () => {
  assert.equal(shortName('HI-OCTEN CAR CARE SERVICES'), 'HI-OCTEN CAR');
  assert.equal(shortName('Talyer ni Mang Ben'), 'Talyer ni');
  assert.equal(shortName('AutoCare'), 'AutoCare');
  assert.equal(shortName('  Jun   Auto  '), 'Jun Auto');
  // One long word is cut rather than dropped.
  assert.equal(shortName('Supercalifragilistic Motors'), 'Supercalifra');
  assert.equal(shortName(''), 'AutoCare');
});

test('the brand version changes with the name, the colour or the logo — and only then', () => {
  const v = brandVersion(shop);
  assert.match(v, /^[a-f0-9]{10}$/);
  assert.equal(brandVersion({ ...shop }), v);
  assert.notEqual(brandVersion({ ...shop, name: 'Other Shop' }), v);
  assert.notEqual(brandVersion({ ...shop, accent: 'asul' }), v);
  assert.notEqual(brandVersion({ ...shop, logo: 'data:image/png;base64,AAAA' }), v);
});

test('the manifest is the shop’s own, installable, with versioned icons', () => {
  const m = buildManifest(shop, labels, 'fil');
  const v = brandVersion(shop);
  assert.equal(m.name, 'HI-OCTEN CAR CARE SERVICES');
  assert.equal(m.short_name, 'HI-OCTEN CAR');
  assert.equal(m.display, 'standalone');
  assert.equal(m.start_url, '/dashboard');
  // What Chrome needs to offer "Install": a 192 and a 512 PNG.
  const sizes = (m.icons ?? []).map((i) => `${i.sizes}:${i.purpose}`);
  assert.deepEqual(sizes, ['192x192:any', '512x512:any', '512x512:maskable']);
  for (const icon of m.icons ?? []) assert.ok(icon.src.endsWith(`?v=${v}`), icon.src);
  assert.deepEqual((m.shortcuts ?? []).map((s) => s.url), ['/jobs/new', '/collect', '/reminders']);
});

test('only the known icon files are served', () => {
  assert.equal(isAppIconFile('192.png'), true);
  assert.equal(isAppIconFile('apple.png'), true);
  assert.equal(isAppIconFile('toString'), false);
  assert.equal(isAppIconFile('../secret.png'), false);
  assert.deepEqual(Object.keys(APP_ICONS).sort(), ['192.png', '512.png', 'apple.png', 'maskable.png']);
});
