'use client';

import * as React from 'react';
import { useRouter } from 'next/navigation';
import { useTranslations } from 'next-intl';
import { toast } from 'sonner';
import { Trash2 } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { ConfirmDialog } from '@/components/ui/confirm-dialog';
import { callAction } from '@/lib/call-action';
import { useFailure } from '@/lib/use-failure';
import { removeExpenseAction, restoreExpenseAction } from './actions';

/**
 * "Burahin" on one expense: asked first, and undoable afterwards — the toast
 * that confirms it carries "Ibalik", so a wrong tap costs nothing.
 */
export function RemoveExpenseButton({
  id,
  amount,
  what,
}: {
  id: string;
  /** Already formatted, e.g. "₱350.00". */
  amount: string;
  /** What the expense was: its category, and the note if there is one. */
  what: string;
}) {
  const t = useTranslations('expenses');
  const tcom = useTranslations('common');
  const router = useRouter();
  const failure = useFailure();
  const [open, setOpen] = React.useState(false);
  const [pending, start] = React.useTransition();

  function confirm() {
    start(async () => {
      const result = await callAction(() => removeExpenseAction(id));
      setOpen(false);
      if (!result.ok) {
        failure.show(result);
        return;
      }
      router.refresh();
      toast.success(t('removed'), {
        duration: 10_000,
        action: {
          label: t('undo'),
          onClick: async () => {
            const undone = await callAction(() => restoreExpenseAction(id));
            if (undone.ok) {
              toast.success(t('restored'));
              router.refresh();
            } else {
              failure.show(undone);
            }
          },
        },
      });
    });
  }

  return (
    <>
      <Button
        variant="outline"
        size="compact"
        onClick={() => setOpen(true)}
        aria-label={t('removeFor', { amount, what })}
      >
        <Trash2 aria-hidden />
        <span>{tcom('delete')}</span>
      </Button>

      <ConfirmDialog
        open={open}
        onOpenChange={setOpen}
        title={t('removeTitle')}
        description={t('removeBody', { amount, what })}
        confirmLabel={t('removeConfirm')}
        cancelLabel={t('removeCancel')}
        onConfirm={confirm}
        pending={pending}
      />
    </>
  );
}
