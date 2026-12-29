import { prisma } from './prisma';
import type { AppRole } from './rbac';

/**
 * Whether a sign-in is still good, and whose it is.
 *
 * On its own, without the Auth.js instance, because both sides need it: the
 * guards in lib/session.ts on every request, and auth.ts itself when a browser
 * asks for its session to be refreshed.
 */

export interface SessionUser {
  id: string;
  name: string;
  username: string;
  role: AppRole;
  locale: string;
  policyAccepted: boolean;
  mustChangePassword: boolean;
}

/**
 * Decide whether a set of token claims still corresponds to a usable account.
 *
 * Split out from `getSessionUser` so the revocation rules can be exercised
 * directly against a database in tests/access-control.test.ts, with no
 * Next.js request context in play. This is the part that matters, so it is the
 * part that is tested.
 */
export async function resolveSessionUser(
  id: string | undefined,
  tokenVersion: number | undefined,
  sid?: string,
): Promise<SessionUser | null> {
  if (!id) return null;

  // This sign-in was logged out. Checked alongside the account itself.
  const [revoked, user] = await Promise.all([
    sid ? prisma.revokedSession.findUnique({ where: { sid }, select: { sid: true } }) : null,
    prisma.user.findUnique({
      where: { id },
      select: {
        id: true,
        name: true,
        username: true,
        role: true,
        locale: true,
        isActive: true,
        tokenVersion: true,
        policyAcceptedAt: true,
        mustChangePassword: true,
        lockedUntil: true,
      },
    }),
  ]);
  if (revoked) return null;

  // Deleted, disabled, or locked out since the token was minted.
  if (!user || !user.isActive) return null;
  if (user.lockedUntil && user.lockedUntil > new Date()) return null;

  // Password reset or forced sign-out since the token was minted.
  if ((tokenVersion ?? 0) !== user.tokenVersion) return null;

  return {
    id: user.id,
    name: user.name,
    username: user.username,
    role: user.role,
    locale: user.locale,
    policyAccepted: Boolean(user.policyAcceptedAt),
    mustChangePassword: user.mustChangePassword,
  };
}

/**
 * A browser asked for its session to be refreshed (`update()` from
 * next-auth/react, or anyone posting to /api/auth/session by hand).
 *
 * What it sent along is ignored. The claims are read again from the account,
 * and only for a sign-in that is still good. The token used to take whatever
 * values the browser supplied, `tokenVersion` included — so a session cut off
 * by a password reset could give itself the new version and carry on.
 */
export async function refreshedClaims<T extends Record<string, unknown>>(token: T): Promise<T> {
  const user = await resolveSessionUser(
    token.id as string | undefined,
    token.tokenVersion as number | undefined,
    token.sid as string | undefined,
  );
  if (!user) return token;
  return {
    ...token,
    role: user.role,
    locale: user.locale,
    policyAccepted: user.policyAccepted,
    mustChangePassword: user.mustChangePassword,
  };
}
