import type { ActionResult } from './session';

/**
 * Call a server action from the browser, and always get an answer back.
 *
 * A server action is a request over the network, and it fails like one: no
 * signal, or a page left open since before the app was updated. Uncaught, that
 * failure replaced the whole page with the error screen, along with everything
 * typed on it. Every form calls its action through here instead, and shows the
 * reason (`useFailure`) with its fields still filled in.
 */
export async function callAction<T = undefined>(
  call: () => Promise<ActionResult<T>>,
): Promise<ActionResult<T>> {
  try {
    return await call();
  } catch (error) {
    // Next.js moves between pages by throwing; that is not a failure.
    const digest = (error as { digest?: unknown } | null)?.digest;
    if (typeof digest === 'string' && digest.startsWith('NEXT_')) throw error;

    console.error('[ui] action failed', error);
    return { ok: false, messageKey: failureKey(error) };
  }
}

/** Which of the few things that can go wrong on the way this was. */
export function failureKey(error: unknown): string {
  // The server no longer knows this action: the app was updated while the page
  // was open.
  if (error instanceof Error && error.name === 'UnrecognizedActionError') return 'errors.newVersion';
  // How browsers say "the request never got through" (Chrome and Firefox, then
  // Safari). It is always a TypeError.
  if (error instanceof TypeError && /fetch|network|load failed/i.test(error.message)) {
    return 'errors.noSignal';
  }
  if (typeof navigator !== 'undefined' && navigator.onLine === false) return 'errors.noSignal';
  return 'common.unknownError';
}
