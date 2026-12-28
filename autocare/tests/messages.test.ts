/**
 * The words on the screen, in all six languages.
 *
 * A message that is missing, or asks for a value it is not given, shows up only
 * when somebody reaches that exact screen in that exact language: the owner sees
 * "errors.noSignal" instead of a sentence. These checks read the message files
 * and the code instead.
 *
 * Run with:  npm test
 */

import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { TYPE, parse, type MessageFormatElement } from '@formatjs/icu-messageformat-parser';
import { localeCodes } from '../i18n/locales.ts';

type Tree = { [key: string]: string | Tree };

function flatten(tree: Tree, prefix = ''): [string, string][] {
  return Object.entries(tree).flatMap(([key, value]) =>
    typeof value === 'string'
      ? [[prefix + key, value] as [string, string]]
      : flatten(value, `${prefix}${key}.`),
  );
}

const catalogs = new Map(
  localeCodes.map((code) => [
    code,
    new Map(flatten(JSON.parse(readFileSync(`messages/${code}.json`, 'utf8')) as Tree)),
  ]),
);
const english = catalogs.get('en')!;

/** The values a message has to be given. */
function argumentsOf(elements: MessageFormatElement[], found = new Set<string>()): Set<string> {
  for (const el of elements) {
    if (el.type === TYPE.literal || el.type === TYPE.pound) continue;
    found.add(el.value);
    if (el.type === TYPE.plural || el.type === TYPE.select) {
      for (const option of Object.values(el.options)) argumentsOf(option.value, found);
    }
    if (el.type === TYPE.tag) argumentsOf(el.children, found);
  }
  return found;
}

test('every language has the same messages', () => {
  assert.equal(catalogs.size, 6);
  for (const [code, messages] of catalogs) {
    const missing = [...english.keys()].filter((key) => !messages.has(key));
    const extra = [...messages.keys()].filter((key) => !english.has(key));
    assert.deepEqual({ missing, extra }, { missing: [], extra: [] }, code);
    const blank = [...messages].filter(([, text]) => !text.trim()).map(([key]) => key);
    assert.deepEqual(blank, [], `${code}: blank`);
  }
});

test('every message can be read, and needs the same values in every language', () => {
  for (const [code, messages] of catalogs) {
    for (const [key, text] of messages) {
      const needs = [...argumentsOf(parse(text))].sort();
      const inEnglish = [...argumentsOf(parse(english.get(key)!))].sort();
      assert.deepEqual(needs, inEnglish, `${code}: ${key}`);
    }
  }
});

/* ------------------------------------------------------- used by the code */

function sourceFiles(dir: string): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) return sourceFiles(path);
    return /\.tsx?$/.test(entry.name) ? [path] : [];
  });
}

/** Split "a(1, 2), b, c([3])" at its outer commas only. */
function outerItems(text: string): string[] {
  const items: string[] = [];
  let depth = 0;
  let item = '';
  for (const c of text) {
    if ('([{'.includes(c)) depth += 1;
    if (')]}'.includes(c)) depth -= 1;
    if (c === ',' && depth === 0) {
      items.push(item.trim());
      item = '';
    } else item += c;
  }
  if (item.trim()) items.push(item.trim());
  return items;
}

const NAMESPACE = /^(?:await )?(?:use|get)Translations\((?:'(\w+)'|\{[^}]*namespace: '(\w+)'[^}]*\})?\)/;

/** Which name stands for which part of the catalog: `t` → "wizard", `tcom` → "common". */
function translators(source: string): Map<string, string> {
  const found = new Map<string, string>();
  const add = (name: string, call: string) => {
    const m = NAMESPACE.exec(call);
    if (m) found.set(name, m[1] ?? m[2] ?? '');
  };
  for (const m of source.matchAll(/const (\w+) = ((?:await )?(?:use|get)Translations\([^;]*\));/g)) {
    add(m[1]!, m[2]!);
  }
  for (const m of source.matchAll(/const \[([^\]]+)\] = await Promise\.all\(\[([\s\S]*?)\n {2}\]\);/g)) {
    const calls = outerItems(m[2]!);
    outerItems(m[1]!).forEach((name, i) => add(name, calls[i] ?? ''));
  }
  return found;
}

test('every message the code asks for exists', () => {
  const namespaces = new Set([...english.keys()].map((key) => key.split('.')[0]!));
  const missing: string[] = [];
  let checked = 0;
  for (const file of ['app', 'components', 'lib'].flatMap(sourceFiles)) {
    const source = readFileSync(file, 'utf8');
    const wanted = new Set<string>();
    for (const [name, namespace] of translators(source)) {
      for (const m of source.matchAll(new RegExp(`\\b${name}\\('([\\w.]+)'`, 'g'))) {
        wanted.add(namespace ? `${namespace}.${m[1]}` : m[1]!);
      }
    }
    // Keys handed around as text: 'errors.noSignal', or the start of a family
    // that a stored code completes: 'job.method_' and "CASH".
    for (const m of source.matchAll(/'(\w+)\.(\w+)'/g)) {
      if (namespaces.has(m[1]!)) wanted.add(`${m[1]}.${m[2]}`);
    }
    checked += wanted.size;
    for (const key of wanted) {
      const found = key.endsWith('_')
        ? [...english.keys()].some((known) => known.startsWith(key))
        : english.has(key);
      if (!found) missing.push(`${file}: ${key}`);
    }
  }
  assert.deepEqual(missing, []);
  assert.ok(checked > 500, `only ${checked} uses found — has the way messages are read changed?`);
});
