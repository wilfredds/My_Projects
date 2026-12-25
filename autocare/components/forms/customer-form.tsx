'use client';

import * as React from 'react';
import { useRouter } from 'next/navigation';
import { useTranslations } from 'next-intl';
import { toast } from 'sonner';
import { UserPlus, Save, Pencil } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input, Textarea } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogFooter,
} from '@/components/ui/dialog';
import { ConfirmDialog } from '@/components/ui/confirm-dialog';
import { callAction } from '@/lib/call-action';
import { useFailure } from '@/lib/use-failure';
import { saveCustomerAction } from '@/app/(app)/customers/actions';

export interface CustomerFormValues {
  id?: string;
  fullName: string;
  phone: string;
  address: string;
  notes: string;
}

const EMPTY: CustomerFormValues = { fullName: '', phone: '', address: '', notes: '' };

/** Add or edit a customer, in a dialog so the list stays in view behind it. */
export function CustomerFormDialog({
  initial,
  triggerVariant = 'default',
}: {
  initial?: CustomerFormValues;
  triggerVariant?: 'default' | 'outline';
}) {
  const t = useTranslations('customers');
  const tcom = useTranslations('common');
  const terr = useTranslations('errors');
  const router = useRouter();
  const failure = useFailure();

  const [open, setOpen] = React.useState(false);
  const [values, setValues] = React.useState<CustomerFormValues>(initial ?? EMPTY);
  const [error, setError] = React.useState<string | null>(null);
  /** The question to ask when someone of this name is already there. */
  const [sameName, setSameName] = React.useState<string | null>(null);
  const [pending, startTransition] = React.useTransition();

  const isEdit = Boolean(initial?.id);

  function submit(event: React.FormEvent) {
    event.preventDefault();
    if (!values.fullName.trim()) {
      setError(terr('nameRequired'));
      return;
    }
    save(false);
  }

  function save(sameNameIsFine: boolean) {
    startTransition(async () => {
      const result = await callAction(() =>
        saveCustomerAction({
          id: initial?.id,
          fullName: values.fullName,
          phone: values.phone,
          address: values.address,
          notes: values.notes,
          sameNameIsFine,
        }),
      );
      setSameName(null);
      if (!result.ok) {
        if (result.messageKey === 'customers.nameExists') setSameName(failure.text(result));
        else failure.show(result);
        return;
      }
      toast.dismiss('failure');
      toast.success(isEdit ? t('updated') : t('created'));
      setOpen(false);
      if (!isEdit) setValues(EMPTY);
      router.refresh();
    });
  }

  return (
    <>
      <Button
        variant={triggerVariant}
        size={isEdit ? 'compact' : 'lg'}
        onClick={() => {
          setValues(initial ?? EMPTY);
          setError(null);
          setOpen(true);
        }}
      >
        {isEdit ? <Pencil aria-hidden /> : <UserPlus aria-hidden />}
        <span>{isEdit ? tcom('edit') : t('add')}</span>
      </Button>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent closeLabel={tcom('close')}>
          <DialogHeader>
            <DialogTitle>{isEdit ? t('editTitle') : t('addTitle')}</DialogTitle>
          </DialogHeader>

          <form onSubmit={submit} className="space-y-5">
            <Field label={t('fullName')} htmlFor="cf-name" error={error}>
              <Input
                id="cf-name"
                maxLength={120}
                value={values.fullName}
                onChange={(e) => {
                  setValues((v) => ({ ...v, fullName: e.target.value }));
                  setError(null);
                }}
                autoFocus
              />
            </Field>

            <Field label={t('phone')} hint={tcom('optional')} htmlFor="cf-phone">
              <Input
                id="cf-phone"
                maxLength={40}
                inputMode="tel"
                value={values.phone}
                onChange={(e) => setValues((v) => ({ ...v, phone: e.target.value }))}
              />
            </Field>

            <Field label={t('address')} hint={tcom('optional')} htmlFor="cf-address">
              <Input
                id="cf-address"
                maxLength={300}
                value={values.address}
                onChange={(e) => setValues((v) => ({ ...v, address: e.target.value }))}
              />
            </Field>

            <Field label={t('notes')} hint={tcom('optional')} htmlFor="cf-notes">
              <Textarea
                id="cf-notes"
                maxLength={1000}
                value={values.notes}
                onChange={(e) => setValues((v) => ({ ...v, notes: e.target.value }))}
              />
            </Field>

            <DialogFooter>
              <Button type="submit" size="lg" disabled={pending} className="sm:flex-1">
                <Save aria-hidden />
                <span>{pending ? tcom('saving') : tcom('save')}</span>
              </Button>
              <Button
                type="button"
                variant="outline"
                size="lg"
                onClick={() => setOpen(false)}
                disabled={pending}
              >
                <span>{tcom('cancel')}</span>
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={sameName !== null}
        onOpenChange={(next) => !next && setSameName(null)}
        title={t('nameExistsTitle')}
        description={sameName ?? ''}
        confirmLabel={t('nameExistsConfirm')}
        cancelLabel={t('nameExistsCancel')}
        onConfirm={() => save(true)}
        pending={pending}
        tone="default"
      />
    </>
  );
}
