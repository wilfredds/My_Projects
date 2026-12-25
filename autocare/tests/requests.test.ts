/**
 * What passes between the browser and the server, and what happens when it does
 * not get through.
 *
 * Run with:  npm test
 */

import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { callAction, failureKey } from '../lib/call-action.ts';
import { cleanRequestId, isDuplicateRequest, newRequestId } from '../lib/request-id.ts';
import { safeNextPath } from '../lib/safe-path.ts';

/* ---------------------------------------------------- every action is guarded */

/**
 * Actions that answer someone who is not signed in, and why. Everything else
 * has to check for itself: middleware lets action requests through, so that an
 * expired login is answered with "log in again" and not with a login page the
 * form cannot read.
 */
const OPEN_TO_ALL: Record<string, string> = {
  loginAction: 'signing in',
  completeSetupAction: 'the first owner; guarded by the setup code and an empty user table',
  setLocaleAction: 'the language on the login page; checks the session before saving to an account',
  signOutAction: 'signing out',
};

function actionFiles(dir: string): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) return actionFiles(path);
    return /\.tsx?$/.test(entry.name) && /^\s*'use server';/.test(readFileSync(path, 'utf8'))
      ? [path]
      : [];
  });
}

test('every server action checks who is asking', () => {
  const open: string[] = [];
  let guarded = 0;
  for (const file of [...actionFiles('app'), ...actionFiles('lib')]) {
    const source = readFileSync(file, 'utf8');
    const functions = new Map(
      source
        .split(/^(?=(?:export )?(?:async )?function )/m)
        .slice(1)
        .map((body) => [/function (\w+)/.exec(body)![1]!, body]),
    );
    // In the action itself, or in the function of the same file it hands over to.
    const checks = (body: string, further = true): boolean =>
      /\bawait (requireUser|requireAdmin|requireCapability)\(/.test(body) ||
      (further &&
        [...functions].some(
          ([name, other]) =>
            !other.startsWith('export') &&
            new RegExp(`return ${name}\\(`).test(body) &&
            checks(other, false),
        ));
    for (const [name, body] of functions) {
      if (!body.startsWith('export')) continue;
      if (checks(body)) guarded += 1;
      else open.push(name);
    }
    // Nothing is exported in a way this test would not see.
    assert.equal(
      (source.match(/^export (?!type|interface|async function)/gm) ?? []).length,
      0,
      `${file} exports something other than an async function`,
    );
  }
  assert.deepEqual(open.sort(), Object.keys(OPEN_TO_ALL).sort());
  assert.ok(guarded >= 25, `only ${guarded} guarded actions found`);
});

/* ------------------------------------------------------- when it fails */

test('a request that never got through says so, and never throws', async () => {
  const quiet = console.error;
  console.error = () => {};
  try {
    const answer = (error: unknown) => callAction(() => Promise.reject(error));
    // Chrome, Firefox, Safari.
    for (const message of [
      'Failed to fetch',
      'NetworkError when attempting to fetch resource.',
      'Load failed',
    ]) {
      assert.deepEqual(await answer(new TypeError(message)), { ok: false, messageKey: 'errors.noSignal' });
    }

    const outdated = Object.assign(new Error('Server Action "x" was not found'), {
      name: 'UnrecognizedActionError',
    });
    assert.deepEqual(await answer(outdated), { ok: false, messageKey: 'errors.newVersion' });
    assert.deepEqual(await answer(new Error('boom')), { ok: false, messageKey: 'common.unknownError' });
    assert.equal(failureKey('not even an error'), 'common.unknownError');

    // An answer is passed on as it is.
    assert.deepEqual(await callAction(async () => ({ ok: true as const, data: undefined })), {
      ok: true,
      data: undefined,
    });

    // Next.js moves to another page by throwing. That has to go through.
    const redirect = Object.assign(new Error('NEXT_REDIRECT'), { digest: 'NEXT_REDIRECT;push;/login' });
    await assert.rejects(answer(redirect), /NEXT_REDIRECT/);
  } finally {
    console.error = quiet;
  }
});

test('request ids: one per save, and only our own shape is accepted', () => {
  const ids = new Set(Array.from({ length: 500 }, () => newRequestId()));
  assert.equal(ids.size, 500);
  for (const id of ids) assert.equal(cleanRequestId(id), id);
  for (const bad of [undefined, null, 42, '', 'short', 'x'.repeat(65), "a'; DROP TABLE--------", {}]) {
    assert.equal(cleanRequestId(bad), null);
  }
  assert.ok(isDuplicateRequest({ code: 'P2002' }));
  assert.ok(!isDuplicateRequest({ code: 'P2025' }));
  assert.ok(!isDuplicateRequest(null));
});

test('after logging in, only a page of this app is opened', () => {
  assert.equal(safeNextPath('/jobs/new?step=review'), '/jobs/new?step=review');
  assert.equal(safeNextPath('/jobs?q=a%20b'), '/jobs?q=a%20b');
  for (const elsewhere of [
    '//evil.example',
    '/\\evil.example',
    '/\\/evil.example',
    '/\t/evil.example',
    'https://evil.example',
    'javascript:alert(1)',
    'evil',
    '',
    undefined,
  ]) {
    assert.equal(safeNextPath(elsewhere), '/dashboard', String(elsewhere));
  }
});
