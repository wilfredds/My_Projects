/**
 * The settings a shop's install needs, checked while it is being built
 * (scripts/vercel-build.ts), so that a mistake stops the build and says what
 * to do. Found later, each of these looks like something else: without
 * AUTH_SECRET the login page opens as usual and then nobody can log in.
 *
 * The messages go to a build log. They name settings, never their values.
 */

type Settings = Record<string, string | undefined>;

export interface SettingsCheck {
  /** What has to be put right before this shop can go live. */
  missing: string[];
  /** Worth fixing, but the shop works. */
  warnings: string[];
}

const SECRET_LENGTH = 32;
const SETUP_CODE_LENGTH = 8;

function isDatabaseAddress(address: string): boolean {
  return /^postgres(ql)?:\/\/\S+$/.test(address) && URL.canParse(address) && new URL(address).hostname !== '';
}

export function checkSettings(settings: Settings): SettingsCheck {
  const missing: string[] = [];
  const warnings: string[] = [];

  const address = settings.DATABASE_URL ?? '';
  if (!address.trim()) {
    missing.push(
      'DATABASE_URL is missing, so this shop has no database. In this Vercel project, open Storage and create a Neon database, or paste the connection string of one you already made.',
    );
  } else if (!isDatabaseAddress(address)) {
    missing.push(
      'DATABASE_URL is not a database address. It has to start with postgresql:// — paste the connection string alone: no "psql" before it, no quotes around it, no spaces.',
    );
  }

  // Auth.js reads either name.
  const secret = (settings.AUTH_SECRET ?? settings.NEXTAUTH_SECRET ?? '').trim();
  if (!secret) {
    missing.push(
      `AUTH_SECRET is missing, so nobody could log in. Make one up: at least ${SECRET_LENGTH} random letters and numbers, different for every shop. Nobody has to remember it.`,
    );
  } else if (secret.length < SECRET_LENGTH) {
    warnings.push(
      `AUTH_SECRET is shorter than ${SECRET_LENGTH} characters. Logins are only as safe as this is hard to guess: make it longer. Everyone will have to log in again.`,
    );
  }

  const code = settings.SETUP_CODE?.trim();
  if (code && code.length < SETUP_CODE_LENGTH) {
    warnings.push(
      `SETUP_CODE is shorter than ${SETUP_CODE_LENGTH} characters, so the setup page of a new shop stays locked.`,
    );
  }

  return { missing, warnings };
}

/**
 * The address to run migrations over, whichever one the shop was given.
 *
 * Neon has two for the same database: a direct one, and a pooled one with
 * "-pooler" at the end of the host's first part. Its own setup in Vercel fills
 * in the pooled one. The app is fine on either, but Prisma holds a lock on one
 * connection while it migrates, and a pooler keeps that connection, lock and
 * all, after Prisma has gone. So the first deploy works, and a later one, when
 * the pooler hands out another connection, waits for the lock until it gives up.
 */
export function directAddress(address: string): string {
  const { hostname } = new URL(address);
  return address.replace(`@${hostname}`, `@${hostname.replace(/^([^.]+)-pooler\./, '$1.')}`);
}
