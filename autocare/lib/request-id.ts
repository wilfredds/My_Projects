/**
 * An id the phone makes up for one save — a job, a payment, an expense.
 *
 * On a weak signal the answer to a save can be lost after the server has
 * already done the work. The person sees "walang signal" and presses Save
 * again, which used to be the only way to end up with the same job twice (and
 * its payment counted twice). The second press now carries the same id, and
 * the server finds what it already saved instead of saving it again.
 *
 * A new id is made only when something new is started, never per press.
 */
export function newRequestId(): string {
  // `randomUUID` exists only on https and localhost. A shop trying the app over
  // plain http on its own network still gets a proper random id.
  if (typeof crypto.randomUUID === 'function') return crypto.randomUUID();
  return Array.from(crypto.getRandomValues(new Uint8Array(16)), (b) =>
    b.toString(16).padStart(2, '0'),
  ).join('');
}

/** What arrived from the browser, if it looks like one of ours; otherwise null. */
export function cleanRequestId(value: unknown): string | null {
  return typeof value === 'string' && /^[A-Za-z0-9-]{16,64}$/.test(value) ? value : null;
}

/** Did the database refuse a row because its request id is already there? */
export function isDuplicateRequest(error: unknown): boolean {
  return (
    typeof error === 'object' &&
    error !== null &&
    (error as { code?: unknown }).code === 'P2002'
  );
}
