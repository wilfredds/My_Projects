/**
 * One request may carry 1 MB; nobody types that much. Every field of every form
 * is given long values of the kinds that make a careless pattern slow, and has
 * to refuse or accept them at once.
 *
 * Two fields failed this once, both reachable by anyone logged in: an amount
 * of a million digits kept the server busy for minutes, and a job with 350,000
 * empty rows took 1.5 GB of its memory.
 */
import assert from 'node:assert/strict';
import { test } from 'node:test';
import * as validation from '../lib/validation';

/** Long enough that work growing with the square of it takes most of a second. */
const LENGTH = 60_000;
const MAX_MS = 300;

const long = (unit: string, end: string) => unit.repeat(Math.floor(LENGTH / unit.length)) + end;
const HOSTILE: Record<string, unknown> = {
  digits: long('1', 'x'),
  'digits and commas': long('123,', 'x'),
  'digits and spaces': long('1 ', 'x'),
  'digits and points': long('1.', 'x'),
  'digits and dashes': long('1-', 'x'),
  spaces: `a${long(' ', 'a')}`,
  points: long('.', 'x'),
  letters: long('a', '!'),
  'peso signs': long('₱ ', '1'),
  kilometres: long('km', 'x'),
  'an e-mail address': `a@${long('a.', '!')}`,
  'an e-mail address with dashes': `a@${long('a-', '!')}`,
  'empty rows': Array.from({ length: LENGTH / 3 }, () => ({})),
  'rows of nothing': Array.from({ length: LENGTH / 3 }, () => null),
};

interface Checker {
  safeParse(value: unknown): { success: boolean; error?: { issues: unknown[] } };
  shape?: Record<string, Checker>;
  innerType?: () => Checker;
}

/** Each form's fields by name, whatever the form is wrapped in. */
function fieldsOf(schema: Checker): [string, Checker][] {
  let inner = schema;
  while (!inner.shape && typeof inner.innerType === 'function') inner = inner.innerType();
  return inner.shape ? Object.entries(inner.shape) : [['', schema]];
}

const forms = Object.entries(validation).filter(
  (entry): entry is [string, never] => typeof (entry[1] as Partial<Checker>)?.safeParse === 'function',
) as unknown as [string, Checker][];

test('every field of every form answers a very long value at once', () => {
  const slow: string[] = [];
  let tried = 0;
  for (const [form, schema] of forms) {
    for (const [name, field] of fieldsOf(schema)) {
      for (const [kind, value] of Object.entries(HOSTILE)) {
        const start = performance.now();
        const result = field.safeParse(value);
        const ms = performance.now() - start;
        const notes = result.error?.issues.length ?? 0;
        tried += 1;
        if (ms > MAX_MS) slow.push(`${form}.${name}, ${kind}: ${ms.toFixed(0)} ms`);
        // A long list is refused as a whole, not with a note about every row.
        if (notes > 10) slow.push(`${form}.${name}, ${kind}: ${notes} notes`);
      }
    }
  }
  assert.ok(tried > 500, `only ${tried} tried: the forms were not found`);
  assert.deepEqual(slow, []);
});
