'use client';

import * as React from 'react';
import { useRouter } from 'next/navigation';
import { useTranslations } from 'next-intl';
import { toast } from 'sonner';
import { Save } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import { PasswordFields, passwordReady } from '@/components/forms/password-fields';
import { callAction } from '@/lib/call-action';
import { leaveFor } from '@/lib/leave-page';
import { useFailure } from '@/lib/use-failure';
import { changeOwnPasswordAction } from './actions';

/**
 * Change your own password.
 *
 * On success the server has signed out every device and given this browser a
 * new session, so the person carries on here and nowhere else. Someone who had
 * to change it (their first day) is taken to Home.
 */
export function ChangePasswordForm({ forced }: { forced: boolean }) {
  const t = useTranslations('account');
  const tcom = useTranslations('common');
  const router = useRouter();
  const failure = useFailure();

  const [current, setCurrent] = React.useState('');
  const [next, setNext] = React.useState('');
  const [confirm, setConfirm] = React.useState('');
  const [error, setError] = React.useState<string | null>(null);
  const [pending, startTransition] = React.useTransition();

  const ready = current.length > 0 && passwordReady(next, confirm);

  function submit(event: React.FormEvent) {
    event.preventDefault();
    if (!ready) return;
    setError(null);

    startTransition(async () => {
      const result = await callAction(() =>
        changeOwnPasswordAction({ currentPassword: current, newPassword: next }),
      );

      if (!result.ok) {
        // These two are about the field right here; anything else is a toast.
        if (result.messageKey.startsWith('account.')) setError(failure.text(result));
        else failure.show(result);
        return;
      }

      // Home says that it worked: a message here would vanish with the page.
      if (forced) return leaveFor('/dashboard?notice=password-changed');

      toast.success(t('passwordChanged'));
      setCurrent('');
      setNext('');
      setConfirm('');
      router.refresh();
    });
  }

  return (
    <form onSubmit={submit} className="space-y-6">
      <Field label={t('currentPassword')} htmlFor="current-password" error={error}>
        <Input
          id="current-password"
          type="password"
          autoComplete="current-password"
          value={current}
          onChange={(e) => {
            setCurrent(e.target.value);
            setError(null);
          }}
          aria-invalid={Boolean(error)}
        />
      </Field>

      <PasswordFields
        idPrefix="own"
        label={t('newPassword')}
        password={next}
        confirm={confirm}
        onPasswordChange={setNext}
        onConfirmChange={setConfirm}
      />

      <Button type="submit" size="lg" className="w-full" disabled={pending || !ready}>
        <Save aria-hidden />
        <span>{pending ? tcom('saving') : t('changePassword')}</span>
      </Button>

      <p className="text-base text-muted-foreground">{t('otherDevicesNote')}</p>
    </form>
  );
}
