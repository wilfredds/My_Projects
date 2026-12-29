/**
 * Where to go after logging in, taken from `/login?next=…`.
 *
 * Anyone can write that link, so only a page of this app is accepted. It is
 * resolved the way a browser will resolve it, because the obvious check
 * ("starts with / but not //") let `/\evil.example` through, and browsers read
 * that as another website.
 */
export function safeNextPath(next: string | undefined, fallback = '/dashboard'): string {
  if (!next || !next.startsWith('/')) return fallback;
  const here = 'http://autocare.invalid';
  try {
    const url = new URL(next, here);
    return url.origin === here ? `${url.pathname}${url.search}` : fallback;
  } catch {
    return fallback;
  }
}
