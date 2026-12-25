'use client';

import * as React from 'react';
import { useRouter, useSearchParams } from 'next/navigation';
import Link from 'next/link';
import { useTranslations } from 'next-intl';
import { toast } from 'sonner';
import {
  ArrowLeft,
  ArrowRight,
  Save,
  CheckCircle2,
  FileText,
  History,
  Plus,
  RotateCcw,
} from 'lucide-react';
import { Button } from '@/components/ui/button';
import { ConfirmDialog } from '@/components/ui/confirm-dialog';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription } from '@/components/ui/dialog';
import { describeVehicle } from '@/lib/jobs';
import { callAction } from '@/lib/call-action';
import { newRequestId } from '@/lib/request-id';
import { useFailure } from '@/lib/use-failure';
import { Stepper } from './stepper';
import { TotalBar } from './total-bar';
import { CustomerStep, VehicleStep } from './steps-who';
import { ServicesStep, PartsStep } from './steps-what';
import { ChargesStep, PaymentStep, ReviewStep } from './steps-money';
import { NextVisitCard } from './next-visit';
import { planNextVisit } from '@/lib/reminders';
import { draftTotals, findProblems, reachableStep, toSaveInput, type DraftProblem } from './draft';
import {
  clearDraft,
  draftKey,
  latestDraft,
  readDraft,
  resumeOn,
  writeDraft,
} from './saved-draft';
import {
  WIZARD_STEPS,
  emptyDraft,
  parseKm,
  withIntervals,
  type CustomerOption,
  type JobDraft,
  type MechanicOption,
  type ServiceOption,
  type VehicleOption,
  type WizardStep,
} from './wizard-types';
import { createCustomerInline, createVehicleInline, saveJobAction } from '@/app/(app)/jobs/actions';

/** The step named in the address (`?step=parts`), if it is one. */
function stepIn(search: string): WizardStep | null {
  const asked = new URLSearchParams(search).get('step');
  return WIZARD_STEPS.find((step) => step === asked) ?? null;
}

/** This page's address with another step in it. */
function addressOf(step: WizardStep): string {
  const params = new URLSearchParams(window.location.search);
  params.set('step', step);
  return `${window.location.pathname}?${params}`;
}

/**
 * The New Job wizard — the screen this whole application exists for.
 *
 * Design rules it enforces:
 *   * One decision per screen, with 80px Back / Next buttons.
 *   * The grand total is recomputed from `computeJobTotals` on every keystroke
 *     and displayed in a bar that is always on screen. It is never an input.
 *   * A returning customer's name and plate are chosen from lists, never typed.
 *   * Something wrong on a step is said on that step, next to the field, when
 *     Next is pressed — not at the end, when it can no longer be seen.
 *   * What was typed is never lost. Each step is an entry in the browser's
 *     history, so the phone's own Back button goes to the previous step; and
 *     the unfinished job is kept on the phone (saved-draft.ts) through a
 *     refresh, a dropped signal, or a login that timed out.
 */
export function JobWizard({
  customers: initialCustomers,
  catalog,
  mechanics,
  initialDraft,
  today,
  userId,
  slot,
}: {
  /** The shop's calendar day, "YYYY-MM-DD": the date a new job is given. */
  today: string;
  customers: CustomerOption[];
  catalog: ServiceOption[];
  mechanics: MechanicOption[];
  initialDraft?: Partial<JobDraft>;
  /** Whose unfinished jobs these are. */
  userId: string;
  /** Which way this job was started: "new", "customer=…" or "from=…". */
  slot: string;
}) {
  const t = useTranslations('wizard');
  const tcom = useTranslations('common');
  const troot = useTranslations();
  const failure = useFailure();
  const router = useRouter();
  const searchParams = useSearchParams();

  const [customers, setCustomers] = React.useState(initialCustomers);

  // Where to begin. "Copy to a new job" knows the customer AND the vehicle, so
  // it starts at the services. "Record a job" from a customer's page knows only
  // the customer: it starts at the vehicle — with it already chosen if they
  // have just one — because a job cannot be saved without one.
  const [start, setStart] = React.useState<JobDraft>(() => {
    const draft = { ...emptyDraft(today), ...initialDraft };
    if (draft.customerId && !draft.vehicleId) {
      const owner = initialCustomers.find((c) => c.id === draft.customerId);
      if (owner?.vehicles.length === 1) draft.vehicleId = owner.vehicles[0]!.id;
    }
    return draft;
  });
  const firstStep: WizardStep =
    initialDraft?.customerId && initialDraft?.vehicleId
      ? 'services'
      : initialDraft?.customerId
        ? 'vehicle'
        : 'customer';

  const [draft, setDraft] = React.useState<JobDraft>(start);
  const [asked, setAsked] = React.useState<WizardStep>(
    () => stepIn(searchParams.toString()) ?? firstStep,
  );
  const step = reachableStep(asked, draft);
  const stepIndex = WIZARD_STEPS.indexOf(step);

  const [busy, setBusy] = React.useState(false);
  const [saving, startSaving] = React.useTransition();
  const [saved, setSaved] = React.useState<{ id: string; jobNumber: string } | null>(null);

  /* ------------------------------------------------ the unfinished job, kept */

  const [key, setKey] = React.useState(() => draftKey(userId, slot));
  const [requestId, setRequestId] = React.useState(newRequestId);
  const [startedOn, setStartedOn] = React.useState(today);
  /** False until this browser has been asked for an unfinished job. */
  const [ready, setReady] = React.useState(false);
  const [resumed, setResumed] = React.useState(false);
  const [confirmRestart, setConfirmRestart] = React.useState(false);

  React.useEffect(() => {
    // Opened plainly, carry on with whichever job was left unfinished. Opened
    // for one customer, or as a copy, only that same one.
    const own = draftKey(userId, slot);
    const only = slot === 'new' ? null : readDraft(own);
    const found = slot === 'new' ? latestDraft(userId) : only && { key: own, saved: only };
    if (found) {
      const kept = resumeOn(found.saved, today);
      // The customer or the car may have been removed since.
      const customer = initialCustomers.find((c) => c.id === kept.customerId);
      const vehicle = customer?.vehicles.find((v) => v.id === kept.vehicleId);
      setKey(found.key);
      setRequestId(found.saved.requestId);
      setStartedOn(found.saved.startedOn);
      setDraft({ ...kept, customerId: customer?.id ?? null, vehicleId: vehicle?.id ?? null });
      setResumed(true);
      if (!stepIn(window.location.search)) {
        window.history.replaceState(null, '', addressOf(found.saved.step));
        setAsked(found.saved.step);
      }
    }
    setReady(true);
    // Once, when the page opens: from then on this page holds the job.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  React.useEffect(() => {
    if (!ready || saved) return;
    // Nothing worth keeping until something differs from how it was opened.
    if (JSON.stringify(draft) === JSON.stringify(start)) clearDraft(key);
    else writeDraft(key, { startedOn, requestId, step, draft });
  }, [ready, saved, draft, start, step, key, startedOn, requestId]);

  /** Put everything back to an empty job, as if the page had just been opened. */
  function startOver() {
    const blank = emptyDraft(today);
    clearDraft(key);
    setKey(draftKey(userId, 'new'));
    setStart(blank);
    setDraft(blank);
    setRequestId(newRequestId());
    setStartedOn(today);
    setChecked(new Set());
    setResumed(false);
    setConfirmRestart(false);
    trail.current = { at: 0, steps: ['customer'] };
    window.history.replaceState(null, '', window.location.pathname);
    setAsked('customer');
    window.scrollTo({ top: 0 });
  }

  /* ---------------------------------------------------- moving between steps */

  /**
   * The steps this page has put in the browser's history, and which of them is
   * showing. In memory only: after a refresh it starts again from here, and
   * Back then changes the step in place rather than risk leaving the page.
   */
  const trail = React.useRef<{ at: number; steps: WizardStep[] }>({ at: 0, steps: [step] });

  function goTo(next: WizardStep) {
    const { at, steps } = trail.current;
    trail.current = { at: at + 1, steps: [...steps.slice(0, at + 1), next] };
    window.history.pushState({ wizardAt: at + 1 }, '', addressOf(next));
    setAsked(next);
    setResumed(false);
    window.scrollTo({ top: 0 });
  }

  function goBack() {
    const previous = WIZARD_STEPS[Math.max(0, stepIndex - 1)]!;
    const { at, steps } = trail.current;
    if (at > 0 && steps[at - 1] === previous) {
      // The same as the phone's Back button; `popstate` below does the rest.
      window.history.back();
      return;
    }
    trail.current.steps[at] = previous;
    window.history.replaceState({ wizardAt: at }, '', addressOf(previous));
    setAsked(previous);
    window.scrollTo({ top: 0 });
  }

  React.useEffect(() => {
    const page = window.location.pathname;
    const onPopState = (event: PopStateEvent) => {
      if (window.location.pathname !== page) return; // Leaving the wizard.
      const at: unknown = event.state?.wizardAt;
      const known = typeof at === 'number' && at < trail.current.steps.length;
      trail.current = known
        ? { ...trail.current, at }
        : { at: 0, steps: [stepIn(window.location.search) ?? firstStep] };
      setAsked(stepIn(window.location.search) ?? firstStep);
      window.scrollTo({ top: 0 });
    };
    window.addEventListener('popstate', onPopState);
    return () => window.removeEventListener('popstate', onPopState);
  }, [firstStep]);

  /* ------------------------------------------------------- totals and checks */

  // THE live total. Recomputed on every change from the same pure function the
  // server uses, so what the owner reads is exactly what gets stored.
  const totals = React.useMemo(() => draftTotals(draft), [draft]);
  const problems = React.useMemo(() => findProblems(draft, today), [draft, today]);

  /** The steps whose problems are shown: those where Next was pressed. */
  const [checked, setChecked] = React.useState<ReadonlySet<WizardStep>>(new Set());
  const [focusOn, setFocusOn] = React.useState<string | null>(null);

  const errorFor = (field: string): string | undefined => {
    const problem = problems.find((p) => p.field === field && checked.has(p.step));
    return problem && troot(problem.messageKey as never);
  };

  /** Say what is wrong, show it on its field, and put the cursor there. */
  function pointOut(problem: DraftProblem) {
    setChecked((before) => new Set(before).add(problem.step));
    failure.show({ messageKey: problem.messageKey });
    if (problem.step !== step) goTo(problem.step);
    setFocusOn(problem.field);
  }

  React.useEffect(() => {
    if (!focusOn) return;
    // The field exists once its step has been drawn.
    document.getElementById(focusOn)?.focus();
    setFocusOn(null);
  }, [focusOn, step]);

  /* ------------------------------------------------------- who, and what next */

  const selectedCustomer = customers.find((c) => c.id === draft.customerId) ?? null;
  const vehicles: VehicleOption[] = selectedCustomer?.vehicles ?? [];
  const selectedVehicle = vehicles.find((v) => v.id === draft.vehicleId) ?? null;

  // When the car should come back, worked out from the services chosen (the
  // catalog knows how often each repeats) unless the owner picked otherwise.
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

  function patch(changes: Partial<JobDraft>) {
    setDraft((prev) => ({ ...prev, ...changes }));
  }

  /** Next never leads away from a step with something wrong on it. */
  function handleNext() {
    const problem = problems.find((p) => p.step === step);
    if (problem) pointOut(problem);
    else goTo(WIZARD_STEPS[Math.min(WIZARD_STEPS.length - 1, stepIndex + 1)]!);
  }

  async function handleCreateCustomer(input: {
    fullName: string;
    phone: string;
    address: string;
  }): Promise<boolean> {
    setBusy(true);
    try {
      const result = await callAction(() => createCustomerInline(input));
      if (!result.ok) {
        failure.show(result);
        return false;
      }
      const created: CustomerOption = { ...result.data!, vehicles: [] };
      setCustomers((prev) => [created, ...prev]);
      patch({ customerId: created.id, vehicleId: null });
      toast.success(troot('customers.created'));
      return true;
    } finally {
      setBusy(false);
    }
  }

  async function handleCreateVehicle(input: {
    plateNumber: string;
    make: string;
    model: string;
    color: string;
  }): Promise<boolean> {
    const customerId = draft.customerId;
    if (!customerId) return false;
    setBusy(true);
    try {
      const result = await callAction(() => createVehicleInline({ ...input, customerId }));
      if (!result.ok) {
        failure.show(result);
        return false;
      }
      const vehicle = result.data!;
      setCustomers((prev) =>
        prev.map((c) => (c.id === customerId ? { ...c, vehicles: [...c.vehicles, vehicle] } : c)),
      );
      patch({ vehicleId: vehicle.id });
      return true;
    } finally {
      setBusy(false);
    }
  }

  function handleSave() {
    if (problems[0]) {
      pointOut(problems[0]);
      return;
    }
    startSaving(async () => {
      const result = await callAction(() =>
        saveJobAction({ ...toSaveInput(draft, nextVisit), requestId }),
      );
      if (!result.ok) {
        // Everything stays as it is, here and on the phone, to be tried again.
        failure.show(result);
        return;
      }
      toast.dismiss('failure');
      clearDraft(key);
      setSaved(result.data!);
      // Take the seven steps out of the way: from the finished job, the phone's
      // Back button should go to where they came from, not through the wizard.
      if (trail.current.at > 0) window.history.go(-trail.current.at);
    });
  }

  return (
    <div className="space-y-8">
      {resumed ? (
        <div
          role="status"
          className="flex flex-col gap-4 rounded-2xl border-2 border-primary bg-primary-tint p-5 sm:flex-row sm:items-center"
        >
          <div className="flex min-w-0 flex-1 items-start gap-4">
            <History aria-hidden className="mt-0.5 size-7 shrink-0 text-primary-strong" />
            <div>
              <p className="text-lg font-bold">{t('resumedTitle')}</p>
              <p className="text-lg">{t('resumedBody')}</p>
            </div>
          </div>
          <Button variant="outline" onClick={() => setConfirmRestart(true)}>
            <RotateCcw aria-hidden />
            <span>{t('startOver')}</span>
          </Button>
        </div>
      ) : null}

      <ConfirmDialog
        open={confirmRestart}
        onOpenChange={setConfirmRestart}
        title={t('startOverTitle')}
        description={t('startOverBody')}
        confirmLabel={t('startOverConfirm')}
        cancelLabel={t('startOverCancel')}
        onConfirm={startOver}
      />

      <Stepper current={step} />

      <div className="min-h-[24rem]">
        {step === 'customer' ? (
          <CustomerStep
            customers={customers}
            selectedId={draft.customerId}
            creating={busy}
            onSelect={(customer) => {
              // Picking someone moves straight on — one tap, one step. Most
              // customers have one car, so it is already chosen for them; the
              // owner only has to look and press Next.
              const only = customer.vehicles.length === 1 ? customer.vehicles[0]!.id : null;
              patch({ customerId: customer.id, vehicleId: only });
              goTo('vehicle');
            }}
            onClear={() => patch({ customerId: null, vehicleId: null })}
            onCreate={handleCreateCustomer}
          />
        ) : null}

        {step === 'vehicle' ? (
          <VehicleStep
            // Another customer is another list of cars: start the step afresh.
            key={draft.customerId}
            customerId={draft.customerId}
            customers={customers}
            vehicles={vehicles}
            selectedId={draft.vehicleId}
            creating={busy}
            onSelect={(vehicleId) => patch({ vehicleId })}
            onUseKnown={(customer, vehicle) =>
              patch({ customerId: customer.id, vehicleId: vehicle.id })
            }
            onCreate={handleCreateVehicle}
            odometer={draft.odometer}
            onOdometer={(odometer) => patch({ odometer })}
            odometerError={errorFor('odometer')}
          />
        ) : null}

        {step === 'services' ? (
          <ServicesStep
            catalog={catalog}
            services={draft.services}
            onChange={(services) => patch({ services })}
            errorFor={errorFor}
          />
        ) : null}

        {step === 'parts' ? (
          <PartsStep
            parts={draft.parts}
            onChange={(parts) => patch({ parts })}
            errorFor={errorFor}
          />
        ) : null}

        {step === 'charges' ? (
          <ChargesStep draft={draft} onChange={patch} mechanics={mechanics} errorFor={errorFor} />
        ) : null}

        {step === 'payment' ? (
          <PaymentStep draft={draft} totals={totals} onChange={patch} errorFor={errorFor} />
        ) : null}

        {step === 'review' ? (
          <div className="space-y-8">
            <ReviewStep
              draft={draft}
              totals={totals}
              customerName={selectedCustomer?.fullName ?? ''}
              vehicleLabel={selectedVehicle ? describeVehicle(selectedVehicle) : ''}
              mechanicName={mechanics.find((m) => m.id === draft.mechanicId)?.name ?? null}
              today={today}
              onDate={(date) => patch({ date })}
              errorFor={errorFor}
            />
            <NextVisitCard
              plan={nextVisit}
              choice={draft.reminder}
              onChoice={(reminder) => patch({ reminder })}
              services={intervalServices}
            />
          </div>
        ) : null}
      </div>

      {/* Always visible, always current. */}
      <TotalBar totals={totals} />

      <div className="flex flex-col gap-3 sm:flex-row">
        <Button
          variant="outline"
          size="lg"
          className="sm:flex-1"
          onClick={goBack}
          disabled={stepIndex === 0 || saving}
        >
          <ArrowLeft aria-hidden />
          <span>{tcom('back')}</span>
        </Button>

        {step === 'review' ? (
          <Button size="lg" className="sm:flex-[2]" onClick={handleSave} disabled={saving}>
            <Save aria-hidden />
            <span>{saving ? tcom('saving') : t('saveJob')}</span>
          </Button>
        ) : (
          <Button size="lg" className="sm:flex-[2]" onClick={handleNext} disabled={saving}>
            <span>{tcom('next')}</span>
            <ArrowRight aria-hidden />
          </Button>
        )}
      </div>

      {/* Success confirmation — a clear "it worked", not a fleeting toast. */}
      <Dialog open={Boolean(saved)} onOpenChange={() => {}}>
        <DialogContent closeLabel={tcom('close')} onEscapeKeyDown={(e) => e.preventDefault()}>
          <DialogHeader>
            <span className="flex size-16 items-center justify-center rounded-full bg-primary-tint text-primary-strong">
              <CheckCircle2 className="size-10" aria-hidden />
            </span>
            <DialogTitle>{t('savedTitle')}</DialogTitle>
            <DialogDescription>
              {t('savedBody', { number: saved?.jobNumber ?? '' })}
            </DialogDescription>
          </DialogHeader>

          <div className="flex flex-col gap-3">
            <Button asChild size="lg">
              <Link href={saved ? `/jobs/${saved.id}` : '/jobs'} replace>
                <FileText aria-hidden />
                <span>{t('viewJob')}</span>
              </Link>
            </Button>
            <Button
              variant="outline"
              size="lg"
              onClick={() => {
                setSaved(null);
                startOver();
                router.refresh();
              }}
            >
              <Plus aria-hidden />
              <span>{t('recordAnother')}</span>
            </Button>
          </div>
        </DialogContent>
      </Dialog>
    </div>
  );
}
