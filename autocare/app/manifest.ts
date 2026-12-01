import type { MetadataRoute } from 'next';
import { getTranslations } from 'next-intl/server';
import { getShopInfo } from '@/lib/settings';
import { buildManifest } from '@/lib/app-install';
import { defaultLocale } from '@/i18n/locales';

// Built from the shop's settings on each request, not once at build time.
export const dynamic = 'force-dynamic';

/**
 * /manifest.webmanifest — what lets a phone install AutoCare to its home
 * screen under the shop's own name and icon.
 *
 * A browser fetches the manifest without the user's cookies, so the shortcut
 * names cannot follow each person's language; they use the app's default
 * (Filipino). Everything inside the app still follows the user's own choice.
 */
export default async function manifest(): Promise<MetadataRoute.Manifest> {
  const [shop, t, tNav] = await Promise.all([
    getShopInfo(),
    getTranslations({ locale: defaultLocale, namespace: 'install' }),
    getTranslations({ locale: defaultLocale, namespace: 'nav' }),
  ]);
  return buildManifest(
    shop,
    {
      description: t('manifestDescription', { shop: shop.name }),
      newJob: tNav('newJob'),
      collect: tNav('collect'),
      reminders: tNav('reminders'),
    },
    defaultLocale,
  );
}
