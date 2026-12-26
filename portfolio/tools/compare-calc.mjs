#!/usr/bin/env node
// Is js/calc.js still the same function as autocare/lib/calc.ts?
//
// The AutoCare case study runs a hand-made copy of the shop's money function,
// because this site has no build step and cannot import TypeScript. This feeds
// 2,000 generated jobs to both and compares every field of every answer. The
// jobs include empty boxes, words typed where a number belongs, negative
// amounts and the values that trip ordinary decimals (0.07, 1.005).
//
// Needs AutoCare's own node_modules, for its TypeScript compiler.
// Usage, from anywhere: node portfolio/tools/compare-calc.mjs

import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const repo = fileURLToPath(new URL('../../', import.meta.url));
const read = (path) => readFileSync(repo + path, 'utf8');

const ts = createRequire(`${repo}autocare/package.json`)('typescript');
const compiled = ts.transpileModule(read('autocare/lib/calc.ts'), {
  compilerOptions: { module: 'CommonJS', target: 'ES2022' }
}).outputText;
const original = {};
new Function('exports', compiled)(original);

// The copy expects a page. An empty one is enough: it finds no form and stops.
const page = { window: {}, document: { getElementById: () => null }, Intl, Number, Math, String, isFinite };
vm.runInNewContext(read('portfolio/js/calc.js'), page);
const copy = page.window.autocareCalc;

// The same jobs every time, so a failure can be looked at twice.
let seed = 20261226;
const random = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 32);
const pick = (choices) => choices[Math.floor(random() * choices.length)]();
const times = (most, make) => Array.from({ length: Math.floor(random() * most) }, make);

const amount = () => pick([
  () => Number((random() * 5000).toFixed(2)), () => (random() * 5000).toFixed(2), () => random() * 100,
  () => '', () => null, () => 'abc', () => 0.07, () => '1.005', () => -random() * 50
]);
const quantity = () => pick([
  () => Math.floor(random() * 20), () => String(Math.floor(random() * 20)), () => random() * 9,
  () => -3, () => '', () => 'x'
]);

const JOBS = 2000;
let different = 0;
for (let i = 0; i < JOBS; i++) {
  const job = {
    laborCharge: amount(), expenses: amount(), discount: amount(), amountPaid: amount(),
    parts: times(5, () => ({ quantity: quantity(), unitPrice: amount() })),
    services: times(4, () => ({ price: amount() }))
  };
  const expected = JSON.stringify(original.computeJobTotals(job));
  const got = JSON.stringify(copy.computeJobTotals(job));
  if (expected !== got && different++ < 3) console.log('job', JSON.stringify(job), '\n  AutoCare:', expected, '\n  this site:', got);
}
console.log(`${JOBS} jobs compared, ${different} different`);
process.exitCode = different ? 1 : 0;
