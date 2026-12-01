import { createHash } from 'node:crypto';
import type { MetadataRoute } from 'next';
import type { ShopInfo } from './settings';

/**
 * Installing AutoCare on a phone ("Add to Home screen").
 *
 * The web app manifest and its icons are built from the shop's own name, logo
 * and colour, so the icon on the owner's phone is their shop — not a generic
 * "AutoCare" tile. Everything here is pure; app/manifest.ts and
 * app/icons/[file]/route.tsx only fetch the shop and call in.
 *
 * There is deliberately no service worker and no offline mode: this app shows
 * money, and a cached page showing yesterday's balance would be worse than a
 * page that says it cannot connect.
 */

/** The icon files the manifest and the page link to. */
export const APP_ICONS = {
  '192.png': { size: 192, maskable: false },
  '512.png': { size: 512, maskable: false },
  'maskable.png': { size: 512, maskable: true },
  'apple.png': { size: 180, maskable: false },
} as const;
export type AppIconFile = keyof typeof APP_ICONS;

export function isAppIconFile(value: string): value is AppIconFile {
  return Object.prototype.hasOwnProperty.call(APP_ICONS, value);
}

/** Phones cut the label under an icon at about this many characters. */
const SHORT_NAME_MAX = 12;

/**
 * The label under the icon: whole words from the start of the shop's name
 * while they fit — "HI-OCTEN CAR CARE SERVICES" → "HI-OCTEN CAR",
 * "Talyer ni Mang Ben" → "Talyer ni". A single long first word is cut.
 */
export function shortName(name: string): string {
  const words = name.trim().split(/\s+/).filter(Boolean);
  if (words.length === 0) return 'AutoCare';
  let label = '';
  for (const word of words) {
    const next = label ? `${label} ${word}` : word;
    if (next.length > SHORT_NAME_MAX) break;
    label = next;
  }
  return label || words[0]!.slice(0, SHORT_NAME_MAX);
}

/**
 * Changes whenever the shop's name, colour or logo does. It goes on the icon
 * URLs (`?v=`), so icons can be cached for a long time and a new logo still
 * reaches an installed app: the manifest then points at a new address.
 */
export function brandVersion(shop: Pick<ShopInfo, 'name' | 'accent' | 'logo'>): string {
  return createHash('sha256')
    .update(`${shop.name}\n${shop.accent}\n${shop.logo ?? ''}`)
    .digest('hex')
    .slice(0, 10);
}

export function iconUrl(file: AppIconFile, version: string): string {
  return `/icons/${file}?v=${version}`;
}

export interface ManifestLabels {
  /** What the app is, for the install sheet. */
  description: string;
  newJob: string;
  collect: string;
  reminders: string;
}

/** The web app manifest for this shop. */
export function buildManifest(
  shop: Pick<ShopInfo, 'name' | 'accent' | 'logo'>,
  labels: ManifestLabels,
  lang: string,
): MetadataRoute.Manifest {
  const v = brandVersion(shop);
  return {
    id: '/',
    name: shop.name,
    short_name: shortName(shop.name),
    description: labels.description,
    lang,
    dir: 'ltr',
    start_url: '/dashboard',
    scope: '/',
    display: 'standalone',
    orientation: 'any',
    // The top of every page is white, and the splash screen matches it.
    theme_color: '#ffffff',
    background_color: '#ffffff',
    icons: [
      { src: iconUrl('192.png', v), sizes: '192x192', type: 'image/png', purpose: 'any' },
      { src: iconUrl('512.png', v), sizes: '512x512', type: 'image/png', purpose: 'any' },
      { src: iconUrl('maskable.png', v), sizes: '512x512', type: 'image/png', purpose: 'maskable' },
    ],
    // Long-press on the icon: straight to the three things done most.
    shortcuts: [
      { name: labels.newJob, url: '/jobs/new' },
      { name: labels.collect, url: '/collect' },
      { name: labels.reminders, url: '/reminders' },
    ],
  };
}
