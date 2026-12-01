'use client';

import * as React from 'react';
import { useTranslations } from 'next-intl';
import { toast } from 'sonner';
import { CircleCheckBig, Smartphone } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';

/** Chrome's install prompt event; not in the DOM typings. */
interface InstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>;
}

/**
 * "Ilagay sa Home screen" — install the app on this phone.
 *
 * Where the browser offers its own install prompt (Chrome on Android, and
 * desktop Chrome and Edge), one button opens it. Elsewhere — Safari on an
 * iPhone has no such prompt — the card says which two taps do it. Once the
 * app is running from its own icon, the card only says so.
 */
export function InstallAppCard({ shopName }: { shopName: string }) {
  const t = useTranslations('install');
  const [prompt, setPrompt] = React.useState<InstallPromptEvent | null>(null);
  const [installed, setInstalled] = React.useState(false);
  const [ios, setIos] = React.useState(false);

  React.useEffect(() => {
    const standalone =
      window.matchMedia('(display-mode: standalone)').matches ||
      // Safari's own flag for a page opened from the home screen.
      (navigator as Navigator & { standalone?: boolean }).standalone === true;
    setInstalled(standalone);
    setIos(/iPad|iPhone|iPod/.test(navigator.userAgent));

    const onPrompt = (event: Event) => {
      // Keep the browser's small banner back; our button opens the prompt.
      event.preventDefault();
      setPrompt(event as InstallPromptEvent);
    };
    const onInstalled = () => {
      setInstalled(true);
      setPrompt(null);
    };
    window.addEventListener('beforeinstallprompt', onPrompt);
    window.addEventListener('appinstalled', onInstalled);
    return () => {
      window.removeEventListener('beforeinstallprompt', onPrompt);
      window.removeEventListener('appinstalled', onInstalled);
    };
  }, []);

  async function install() {
    if (!prompt) return;
    await prompt.prompt();
    const choice = await prompt.userChoice;
    setPrompt(null);
    if (choice.outcome === 'accepted') toast.success(t('done'));
  }

  return (
    <Card className="space-y-4 p-6" data-testid="install-card">
      <div className="flex items-start gap-3">
        <span className="flex size-11 shrink-0 items-center justify-center rounded-full bg-primary-tint text-primary-strong">
          <Smartphone className="size-6" aria-hidden />
        </span>
        <div className="min-w-0 space-y-1">
          <h2 className="text-xl">{t('title')}</h2>
          <p className="text-base text-muted-foreground">{t('body', { shop: shopName })}</p>
        </div>
      </div>

      {installed ? (
        <p className="flex items-center gap-2 text-lg font-semibold">
          <CircleCheckBig className="size-6 shrink-0 text-success" aria-hidden />
          {t('installed')}
        </p>
      ) : prompt ? (
        <Button size="lg" className="w-full" onClick={install}>
          <Smartphone aria-hidden />
          <span>{t('button')}</span>
        </Button>
      ) : (
        <p className="rounded-xl bg-muted px-4 py-3 text-lg">{ios ? t('stepsIos') : t('stepsOther')}</p>
      )}
    </Card>
  );
}
