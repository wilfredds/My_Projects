/**
 * What Vercel runs to build a shop's site: `npm run build:vercel`, set in
 * vercel.json.
 *
 * For the live site it checks the settings and brings the shop's tables up to
 * date, then builds. In that order on purpose: if either fails, so does the
 * build, and the version that is already online keeps running.
 *
 * A preview only builds. Previews use the live database, and a branch that
 * nobody has merged must not change it.
 */
import { spawnSync } from 'node:child_process';
import { checkSettings, directAddress } from './install-settings';

function run(command: string, args: string[], settings: Record<string, string> = {}) {
  const { status, error } = spawnSync(command, args, {
    stdio: 'inherit',
    env: { ...process.env, ...settings },
  });
  if (error) console.error(error.message);
  if (status !== 0) process.exit(status ?? 1);
}

if (process.env.VERCEL_ENV === 'production') {
  const { missing, warnings } = checkSettings(process.env);

  for (const warning of warnings) console.warn(`\nWARNING: ${warning}`);

  if (missing.length > 0) {
    console.error('\nThis shop cannot go live yet:\n');
    for (const problem of missing) console.error(`  • ${problem}\n`);
    console.error(
      'Settings are in Vercel → this project → Settings → Environment Variables (Production).\n' +
        'When they are in, go to Deployments, open the menu (⋯) of the latest one and choose Redeploy.\n',
    );
    process.exit(1);
  }

  run('prisma', ['migrate', 'deploy'], { DATABASE_URL: directAddress(process.env.DATABASE_URL!) });
}

run('prisma', ['generate']);
run('next', ['build']);
