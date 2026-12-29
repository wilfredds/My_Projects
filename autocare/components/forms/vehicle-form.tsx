'use client';

import * as React from 'react';
import { useRouter } from 'next/navigation';
import { useTranslations } from 'next-intl';
import { toast } from 'sonner';
import { Car, Save, Pencil, Trash2 } from 'lucide-react';
import { ConfirmDialog } from '@/components/ui/confirm-dialog';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogFooter,
} from '@/components/ui/dialog';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import { callAction } from '@/lib/call-action';
import { useFailure } from '@/lib/use-failure';
import { saveVehicleAction, deleteVehicleAction } from '@/app/(app)/vehicles/actions';

export interface VehicleFormValues {
  id?: string;
  customerId: string;
  plateNumber: string;
  make: string;
  model: string;
  year: string;
  color: string;
}

export function VehicleFormDialog({
  initial,
  customers,
  lockedCustomerId,
  canDelete = false,
}: {
  initial?: VehicleFormValues;
  /** Omitted when the owner is already fixed (e.g. on a customer's page). */
  customers?: { id: string; fullName: string }[];
  lockedCustomerId?: string;
  /**
   * Show "Delete this vehicle" in the edit dialog. Pass true only for an ADMIN
   * and a vehicle with no jobs — the server refuses anything else anyway.
   */
  canDelete?: boolean;
}) {
  const t = useTranslations('vehicles');
  const tj = useTranslations('jobs');
  const tcom = useTranslations('common');
  const terr = useTranslations('errors');
  const router = useRouter();
  const failure = useFailure();

  const empty: VehicleFormValues = React.useMemo(
    () => ({
      customerId: lockedCustomerId ?? '',
      plateNumber: '',
      make: '',
      model: '',
      year: '',
      color: '',
    }),
    [lockedCustomerId],
  );

  const [open, setOpen] = React.useState(false);
  const [values, setValues] = React.useState<VehicleFormValues>(initial ?? empty);
  const [error, setError] = React.useState<string | null>(null);
  const [ownerError, setOwnerError] = React.useState<string | null>(null);
  /** The question to ask when the plate is already another customer's. */
  const [samePlate, setSamePlate] = React.useState<string | null>(null);
  const [pending, startTransition] = React.useTransition();

  const isEdit = Boolean(initial?.id);

  const [confirmOpen, setConfirmOpen] = React.useState(false);

  function remove() {
    if (!initial?.id) return;
    const id = initial.id;
    startTransition(async () => {
      const result = await callAction(() => deleteVehicleAction(id));
      setConfirmOpen(false);
      if (!result.ok) {
        failure.show(result);
        return;
      }
      toast.success(t('deleted'));
      setOpen(false);
      router.refresh();
    });
  }

  function submit(event: React.FormEvent) {
    event.preventDefault();
    const noOwner = !values.customerId;
    const noPlate = !values.plateNumber.trim();
    setOwnerError(noOwner ? terr('requiredField') : null);
    setError(noPlate ? terr('plateRequired') : null);
    if (!noOwner && !noPlate) save(false);
  }

  function save(samePlateIsFine: boolean) {
    startTransition(async () => {
      const result = await callAction(() =>
        saveVehicleAction({ ...values, id: initial?.id, samePlateIsFine }),
      );
      setSamePlate(null);
      if (!result.ok) {
        if (result.messageKey === 'vehicles.plateExists') setSamePlate(failure.text(result));
        else if (result.messageKey === 'vehicles.plateExistsSame') setError(failure.text(result));
        else failure.show(result);
        return;
      }
      toast.dismiss('failure');
      toast.success(isEdit ? t('updated') : t('created'));
      setOpen(false);
      if (!isEdit) setValues(empty);
      router.refresh();
    });
  }

  return (
    <>
      {/* On a customer's page "Record a job" is the orange button, so adding a
          vehicle there is outlined rather than competing with it. */}
      <Button
        variant={isEdit || lockedCustomerId ? 'outline' : 'default'}
        size={isEdit ? 'compact' : 'lg'}
        onClick={() => {
          setValues(initial ?? empty);
          setError(null);
          setOwnerError(null);
          setOpen(true);
        }}
      >
        {isEdit ? <Pencil aria-hidden /> : <Car aria-hidden />}
        <span>{isEdit ? tcom('edit') : t('add')}</span>
      </Button>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent closeLabel={tcom('close')}>
          <DialogHeader>
            <DialogTitle>{isEdit ? t('editTitle') : t('addTitle')}</DialogTitle>
          </DialogHeader>

          <form onSubmit={submit} className="space-y-5">
            {customers && !lockedCustomerId ? (
              <Field label={t('owner')} htmlFor="vf-owner" error={ownerError}>
                <Select
                  value={values.customerId}
                  onValueChange={(customerId) => {
                    setValues((v) => ({ ...v, customerId }));
                    setOwnerError(null);
                  }}
                >
                  <SelectTrigger id="vf-owner">
                    <SelectValue placeholder={tcom('search')} />
                  </SelectTrigger>
                  <SelectContent>
                    {customers.map((c) => (
                      <SelectItem key={c.id} value={c.id}>
                        {c.fullName}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </Field>
            ) : null}

            <Field label={t('plateNumber')} htmlFor="vf-plate" error={error}>
              <Input
                id="vf-plate"
                maxLength={24}
                autoComplete="off"
                value={values.plateNumber}
                onChange={(e) => {
                  setValues((v) => ({ ...v, plateNumber: e.target.value.toUpperCase() }));
                  setError(null);
                }}
                autoCapitalize="characters"
                autoFocus
              />
            </Field>

            <div className="grid gap-5 sm:grid-cols-2">
              <Field label={t('make')} hint={tcom('optional')} htmlFor="vf-make">
                <Input
                  id="vf-make"
                  maxLength={60}
                  value={values.make}
                  onChange={(e) => setValues((v) => ({ ...v, make: e.target.value }))}
                />
              </Field>
              <Field label={t('model')} hint={tcom('optional')} htmlFor="vf-model">
                <Input
                  id="vf-model"
                  maxLength={60}
                  value={values.model}
                  onChange={(e) => setValues((v) => ({ ...v, model: e.target.value }))}
                />
              </Field>
              <Field label={t('year')} hint={tcom('optional')} htmlFor="vf-year">
                <Input
                  id="vf-year"
                  maxLength={4}
                  inputMode="numeric"
                  value={values.year}
                  onChange={(e) =>
                    setValues((v) => ({ ...v, year: e.target.value.replace(/[^0-9]/g, '') }))
                  }
                />
              </Field>
              <Field label={t('color')} hint={tcom('optional')} htmlFor="vf-color">
                <Input
                  id="vf-color"
                  maxLength={40}
                  value={values.color}
                  onChange={(e) => setValues((v) => ({ ...v, color: e.target.value }))}
                />
              </Field>
            </div>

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

            {isEdit && canDelete ? (
              // For a vehicle added by mistake. Kept apart from Save, and it
              // asks first.
              <div className="border-t border-border pt-5">
                <Button
                  type="button"
                  variant="destructive"
                  className="w-full sm:w-auto"
                  onClick={() => setConfirmOpen(true)}
                  disabled={pending}
                >
                  <Trash2 aria-hidden />
                  <span>{t('deleteButton')}</span>
                </Button>
              </div>
            ) : null}
          </form>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={samePlate !== null}
        onOpenChange={(next) => !next && setSamePlate(null)}
        title={t('plateExistsTitle')}
        description={samePlate ?? ''}
        confirmLabel={t('plateExistsConfirm')}
        cancelLabel={t('plateExistsCancel')}
        onConfirm={() => save(true)}
        pending={pending}
        tone="default"
      />

      {isEdit && canDelete ? (
        <ConfirmDialog
          open={confirmOpen}
          onOpenChange={setConfirmOpen}
          title={t('deleteTitle')}
          description={t('deleteBody', { plate: initial?.plateNumber ?? '' })}
          confirmLabel={tj('deleteConfirm')}
          cancelLabel={tj('deleteCancel')}
          onConfirm={remove}
          pending={pending}
        />
      ) : null}
    </>
  );
}
