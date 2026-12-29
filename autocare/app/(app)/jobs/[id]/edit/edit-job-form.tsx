'use client';

import * as React from 'react';
import { useRouter } from 'next/navigation';
import Link from 'next/link';
import { useLocale, useTranslations } from 'next-intl';
import { toast } from 'sonner';
import { Save, ArrowLeft, History, RotateCcw } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import { callAction } from '@/lib/call-action';
import { describeVehicle } from '@/lib/jobs';
import { useFailure } from '@/lib/use-failure';
import { TotalBar } from '@/components/wizard/total-bar';
import { ServicesStep, PartsStep } from '@/components/wizard/steps-what';
import { ChargesStep, PaymentStep } from '@/components/wizard/steps-money';
import { OdometerField } from '@/components/wizard/steps-who';
import { NextVisitCard } from '@/components/wizard/next-visit';
import { draftTotals, findProblems, toSaveInput } from '@/components/wizard/draft';
import { clearDraft, draftKey, readDraft, writeDraft } from '@/components/wizard/saved-draft';
import { planNextVisit, type NextVisit, type ReminderChoice } from '@/lib/reminders';
import { intlTagFor } from '@/i18n/locales';
import {
  parseKm,
  withIntervals,
  type DraftPart,
  type DraftService,
  type JobDraft,
  type MechanicOption,
  type ServiceOption,
  type VehicleOption,
} from '@/components/wizard/wizard-types';
import { saveJobAction } from '../../actions';

/**
 * Editing an existing job.
 *
 * Not a wizard — the owner already knows what they are changing, so everything
 * is on one scrolling page. It reuses the wizard's step components, its checks
 * and the same live total bar, so the arithmetic behaves identically to
 * recording. Unsaved changes are kept on the phone the same way too.
 *
 * `version` is the job's `updatedAt` as this page was drawn. It goes back with
 * the changes, and the server refuses them if the job has moved on since: an
 * old screen used to put the old amount paid back over a payment just taken on
 * another phone.
 */
export function EditJobForm({
  jobId,
  version,
  customerId,
  customerName,
  vehicles,
  catalog,
  mechanics,
  initial,
  today,
  userId,
}: {
  jobId: string;
  version: string;
  customerId: string;
  customerName: string;
  vehicles: VehicleOption[];
  catalog: ServiceOption[];
  mechanics: MechanicOption[];
  today: string;
  userId: string;
  initial: {
    vehicleId: string;
    mechanicId: string | null;
    date: string;
    laborCharge: string;
    expenses: string;
    discount: string;
    amountPaid: string;
    paymentMethod: 'CASH' | 'GCASH' | 'OTHER' | '';
    notes: string;
    services: DraftService[];
    parts: DraftPart[];
    odometer: string;
    reminder: ReminderChoice;
    keptVisit?: NextVisit;
  };
}) {
  const t = useTranslations('jobs');
  const tj = useTranslations('job');
  const tcom = useTranslations('common');
  const troot = useTranslations();
  const failure = useFailure();
  const tag = intlTagFor(useLocale());
  const router = useRouter();

  const [start] = React.useState<JobDraft>(() => ({ customerId, paidInFull: false, ...initial }));
  const [draft, setDraft] = React.useState<JobDraft>(start);
  const [saving, startSaving] = React.useTransition();

  /* ------------------------------------------------- unsaved changes, kept */

  const key = draftKey(userId, `edit=${jobId}`);
  const [ready, setReady] = React.useState(false);
  const [resumed, setResumed] = React.useState(false);

  React.useEffect(() => {
    const kept = readDraft(key);
    // Changes made to an older version of the job no longer fit it.
    if (kept && kept.basedOn === version && kept.draft.customerId === customerId) {
      setDraft(kept.draft);
      setResumed(true);
    } else if (kept) {
      clearDraft(key);
    }
    setReady(true);
    // Once, when the page opens: from then on this page holds the changes.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  React.useEffect(() => {
    if (!ready) return;
    if (JSON.stringify(draft) === JSON.stringify(start)) clearDraft(key);
    else {
      writeDraft(key, { startedOn: today, requestId: '', step: 'review', draft, basedOn: version });
    }
  }, [ready, draft, start, key, today, version]);

  function discard() {
    clearDraft(key);
    setDraft(start);
    setChecked(false);
    setResumed(false);
  }

  /* ------------------------------------------------------ totals and checks */

  const totals = React.useMemo(() => draftTotals(draft), [draft]);
  const problems = React.useMemo(() => findProblems(draft, today), [draft, today]);
  const [checked, setChecked] = React.useState(false);

  const errorFor = (field: string): string | undefined => {
    const problem = checked ? problems.find((p) => p.field === field) : undefined;
    return problem && troot(problem.messageKey as never);
  };

  const intervalServices = React.useMemo(
    () => withIntervals(draft.services, catalog),
    [draft.services, catalog],
  );
  const nextVisit = React.useMemo(
    () =>
      planNextVisit({
        jobDate: draft.date,
        odometerKm: parseKm(draft.odometer),
        services: intervalServices,
        choice: draft.reminder,
        kept: draft.keptVisit,
      }),
    [draft.date, draft.odometer, draft.reminder, draft.keptVisit, intervalServices],
  );
  const vehicle = vehicles.find((v) => v.id === draft.vehicleId) ?? null;

  function patch(changes: Partial<JobDraft>) {
    setDraft((prev) => ({ ...prev, ...changes }));
  }

  function save() {
    const problem = problems[0];
    if (problem) {
      setChecked(true);
      failure.show({ messageKey: problem.messageKey });
      document.getElementById(problem.field)?.focus();
      return;
    }
    startSaving(async () => {
      const result = await callAction(() =>
        saveJobAction({ ...toSaveInput(draft, nextVisit), id: jobId, expectedUpdatedAt: version }),
      );
      if (!result.ok) {
        failure.show(result);
        return;
      }
      toast.dismiss('failure');
      clearDraft(key);
      toast.success(t('updated'));
      // In place of this screen, so that Back does not reopen the old values.
      router.replace(`/jobs/${jobId}`);
      router.refresh();
    });
  }

  return (
    <div className="space-y-10">
      {resumed ? (
        <div
          role="status"
          className="flex flex-col gap-4 rounded-2xl border-2 border-primary bg-primary-tint p-5 sm:flex-row sm:items-center"
        >
          <div className="flex min-w-0 flex-1 items-start gap-4">
            <History aria-hidden className="mt-0.5 size-7 shrink-0 text-primary-strong" />
            <p className="text-lg font-bold">{t('editsResumed')}</p>
          </div>
          <Button variant="outline" onClick={discard}>
            <RotateCcw aria-hidden />
            <span>{t('editsDiscard')}</span>
          </Button>
        </div>
      ) : null}

      <section className="space-y-5 rounded-2xl border border-border bg-card shadow-surface p-5">
        <div>
          <p className="text-base font-semibold text-muted-foreground">{tj('customer')}</p>
          <p className="text-xl font-bold">{customerName}</p>
        </div>

        <Field label={tj('vehicle')} htmlFor="edit-vehicle">
          <div className="flex flex-wrap gap-3">
            {vehicles.map((vehicle) => (
              <Button
                key={vehicle.id}
                variant={draft.vehicleId === vehicle.id ? 'default' : 'outline'}
                size="default"
                onClick={() => patch({ vehicleId: vehicle.id })}
                aria-pressed={draft.vehicleId === vehicle.id}
              >
                <span>{describeVehicle(vehicle)}</span>
              </Button>
            ))}
          </div>
        </Field>

        <Field label={tj('date')} htmlFor="job-date" error={errorFor('job-date')}>
          <Input
            id="job-date"
            type="date"
            value={draft.date}
            max={today}
            onChange={(e) => patch({ date: e.target.value })}
            aria-invalid={errorFor('job-date') ? true : undefined}
          />
        </Field>

        <OdometerField
          value={draft.odometer}
          onChange={(odometer) => patch({ odometer })}
          lastKm={vehicle?.lastOdometerKm ?? null}
          tag={tag}
          error={errorFor('odometer')}
        />
      </section>

      <ServicesStep
        catalog={catalog}
        services={draft.services}
        onChange={(services) => patch({ services })}
        errorFor={errorFor}
      />

      <PartsStep
        parts={draft.parts}
        onChange={(parts) => patch({ parts })}
        errorFor={errorFor}
      />

      <ChargesStep draft={draft} onChange={patch} mechanics={mechanics} errorFor={errorFor} />

      <PaymentStep draft={draft} totals={totals} onChange={patch} errorFor={errorFor} />

      <NextVisitCard
        plan={nextVisit}
        choice={draft.reminder}
        onChoice={(reminder) => patch({ reminder })}
        services={intervalServices}
        canKeep={Boolean(initial.keptVisit?.on || initial.keptVisit?.km)}
      />

      <TotalBar totals={totals} />

      <div className="flex flex-col gap-3 sm:flex-row">
        <Button asChild variant="outline" size="lg" className="sm:flex-1">
          <Link href={`/jobs/${jobId}`} replace onClick={() => clearDraft(key)}>
            <ArrowLeft aria-hidden />
            <span>{tcom('cancel')}</span>
          </Link>
        </Button>
        <Button size="lg" className="sm:flex-[2]" onClick={save} disabled={saving}>
          <Save aria-hidden />
          <span>{saving ? tcom('saving') : tcom('save')}</span>
        </Button>
      </div>
    </div>
  );
}
