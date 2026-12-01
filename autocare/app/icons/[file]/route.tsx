import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { ImageResponse } from 'next/og';
import { getShopInfo } from '@/lib/settings';
import { ACCENT_SWATCH, monogram } from '@/lib/branding';
import { APP_ICONS, isAppIconFile } from '@/lib/app-install';

export const runtime = 'nodejs';
export const dynamic = 'force-dynamic';

/**
 * The app's home-screen icons, drawn for this shop: its logo on white, or —
 * until one is uploaded — its initials on the shop's colour, the same
 * monogram shown in the app's header.
 *
 * Public on purpose (the paths end in .png, which the middleware leaves
 * alone): a phone fetches icons without the user's session. They show only
 * what the login page already shows — the shop's name and logo.
 *
 * The address carries `?v=<brand version>` (lib/app-install.ts), so a
 * response can be cached for a long time and a new logo still gets through.
 */

/** The heading font, so the monogram matches the app. Falls back if unreadable. */
let fontPromise: Promise<Buffer | null> | undefined;
function displayFont(): Promise<Buffer | null> {
  fontPromise ??= readFile(
    join(
      process.cwd(),
      'node_modules/@fontsource/ibm-plex-sans-condensed/files/ibm-plex-sans-condensed-latin-700-normal.woff',
    ),
  ).catch(() => null);
  return fontPromise;
}

export async function GET(_request: Request, { params }: { params: Promise<{ file: string }> }) {
  const { file } = await params;
  if (!isAppIconFile(file)) return new Response('Not found', { status: 404 });

  const { size, maskable } = APP_ICONS[file];
  const [shop, font] = await Promise.all([getShopInfo(), displayFont()]);
  const fill = ACCENT_SWATCH[shop.accent].fill;

  // A maskable icon is cropped to a circle or squircle by the phone; only the
  // middle 80% is safe. Everything else gets a little breathing room.
  const inset = Math.round(size * (maskable ? 0.2 : shop.logo ? 0.08 : 0));
  const inner = size - inset * 2;

  const image = shop.logo ? (
    <div
      style={{
        width: size,
        height: size,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        background: '#ffffff',
      }}
    >
      {/* eslint-disable-next-line @next/next/no-img-element, jsx-a11y/alt-text */}
      <img src={shop.logo} width={inner} height={inner} style={{ objectFit: 'contain' }} />
    </div>
  ) : (
    <div
      style={{
        width: size,
        height: size,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        background: fill,
        color: '#ffffff',
        fontFamily: font ? 'Plex' : undefined,
        fontWeight: 700,
        fontSize: Math.round(inner * 0.5),
        letterSpacing: Math.round(inner * 0.02),
      }}
    >
      {monogram(shop.name)}
    </div>
  );

  return new ImageResponse(image, {
    width: size,
    height: size,
    fonts: font ? [{ name: 'Plex', data: font, weight: 700, style: 'normal' }] : undefined,
    headers: {
      // Versioned by ?v=, so it is safe to keep.
      'Cache-Control': 'public, max-age=604800, immutable',
    },
  });
}
