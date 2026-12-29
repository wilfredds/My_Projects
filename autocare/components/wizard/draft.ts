/**
 * What a job being typed adds up to, what is still wrong with it, and what is
 * sent to be saved.
 *
 * Pure functions, shared by the wizard and the edit screen, so both follow the
 * same rules and tests/wizard-draft.test.ts can hold them to one promise: the
 * total on the screen is the total that gets saved.
 */
import { MAX_AMOUNT, computeJobTotals, parseAmount, type JobTotals } from '@/lib/calc';
import { MAX_ODOMETER_KM, isYmd, type NextVisit } from '@/lib/reminders';
import {
  WIZARD_STEPS,
  parseKm,
  type DraftPart,
  type DraftService,
  type JobDraft,
  type WizardStep,
} from './wizard-types';

/**
 * The lines that count. A row that was added and left completely blank is not a
 * mistake to complain about — it is just not there. A quantity left blank is
 * one, on the screen as well as in what is saved.
 */
export function filledLines(draft: JobDraft): { services: DraftService[]; parts: DraftPart[] } {
  return {
    services: draft.services.filter((s) => s.serviceName.trim() || s.price.trim()),
    parts: draft.parts
      .filter((p) => p.partName.trim() || p.unitPrice.trim())
      .map((p) => ({ ...p, quantity: p.quantity.trim() || '1' })),
  };
}

/** The live totals. "Paid in full" follows the total if a line is changed later. */
export function draftTotals(draft: JobDraft): JobTotals {
  const charges = {
    laborCharge: draft.laborCharge,
    expenses: draft.expenses,
    discount: draft.discount,
    ...filledLines(draft),
  };
  const totals = computeJobTotals({ ...charges, amountPaid: draft.amountPaid });
  if (!draft.paidInFull) return totals;
  return computeJobTotals({ ...charges, amountPaid: Math.max(0, totals.total) });
}

/** The amount paid as shown in its field, and as saved. */
export function amountPaidText(draft: JobDraft): string {
  return draft.paidInFull ? draftTotals(draft).amountPaid.toFixed(2) : draft.amountPaid;
}

/** What is wrong with one typed amount, as a message key; null when it is fine. */
export function amountProblem(text: string): string | null {
  const value = parseAmount(text);
  if (Number.isNaN(value) || value > MAX_AMOUNT) return 'errors.invalidNumber';
  if (value < 0) return 'errors.negativeNumber';
  return null;
}

export interface DraftProblem {
  /** The step where it can be put right. */
  step: WizardStep;
  /** The id of the field on that step, so it can be shown and focused there. */
  field: string;
  messageKey: string;
}

/**
 * Everything that would stop this job from being saved, in the order of the
 * steps. The server checks the same things again (`jobSchema`); this is so the
 * person is told next to the field, on the step they are on, and not at the end
 * with "May mali".
 */
export function findProblems(draft: JobDraft, today: string): DraftProblem[] {
  const found: DraftProblem[] = [];
  const add = (step: WizardStep, field: string, messageKey: string) =>
    found.push({ step, field, messageKey });
  const checkAmount = (step: WizardStep, field: string, text: string): boolean => {
    const messageKey = amountProblem(text);
    if (messageKey) add(step, field, messageKey);
    return !messageKey;
  };

  if (!draft.customerId) add('customer', 'customer', 'wizard.missingCustomer');

  if (!draft.vehicleId) add('vehicle', 'vehicle', 'wizard.missingVehicle');
  if (draft.odometer.trim()) {
    const km = parseKm(draft.odometer);
    if (km === null || km > MAX_ODOMETER_KM) add('vehicle', 'odometer', 'errors.invalidNumber');
  }

  const { services, parts } = filledLines(draft);
  for (const s of services) {
    if (!s.serviceName.trim()) add('services', `${s.key}-name`, 'errors.serviceNameRequired');
    checkAmount('services', `${s.key}-price`, s.price);
  }
  for (const p of parts) {
    if (!p.partName.trim()) add('parts', `${p.key}-name`, 'errors.partNameRequired');
    if (!/^\d+$/.test(p.quantity)) add('parts', `${p.key}-qty`, 'errors.wholeNumber');
    else if (Number(p.quantity) < 1) add('parts', `${p.key}-qty`, 'errors.quantityMin');
    checkAmount('parts', `${p.key}-price`, p.unitPrice);
  }

  const labor = checkAmount('charges', 'labor', draft.laborCharge);
  const expenses = checkAmount('charges', 'expenses', draft.expenses);
  const discount = checkAmount('charges', 'discount', draft.discount);
  const totals = draftTotals(draft);
  const chargesFine = labor && expenses && discount;
  if (chargesFine && totals.discount > totals.subtotal) {
    add('charges', 'discount', 'errors.discountTooHigh');
  } else if (
    chargesFine &&
    services.length === 0 &&
    parts.length === 0 &&
    totals.laborCharge === 0 &&
    totals.expenses === 0
  ) {
    // Known only here: until now something could still have been added.
    add('charges', 'labor', 'errors.jobEmpty');
  }

  if (!draft.paidInFull && checkAmount('payment', 'amount-paid', draft.amountPaid)) {
    if (totals.total >= 0 && totals.amountPaid > totals.total) {
      add('payment', 'amount-paid', 'errors.amountPaidTooHigh');
    }
  }

  if (!isYmd(draft.date)) add('review', 'job-date', 'errors.invalidDate');
  else if (draft.date > today) add('review', 'job-date', 'errors.futureDate');

  return found;
}

/**
 * The step to show when `asked` is wanted. The later steps mean nothing without
 * a customer and a car, so an old link or the Back button cannot land there.
 */
export function reachableStep(asked: WizardStep, draft: JobDraft): WizardStep {
  if (!draft.customerId) return 'customer';
  const beyondVehicle = WIZARD_STEPS.indexOf(asked) > WIZARD_STEPS.indexOf('vehicle');
  return !draft.vehicleId && beyondVehicle ? 'vehicle' : asked;
}

/** The job as the save action takes it. */
export function toSaveInput(draft: JobDraft, nextVisit: NextVisit) {
  const { services, parts } = filledLines(draft);
  // Nothing paid means there is no "how it was paid" either.
  const paid = draftTotals(draft).amountPaid > 0;
  return {
    customerId: draft.customerId ?? '',
    vehicleId: draft.vehicleId ?? '',
    mechanicId: draft.mechanicId,
    date: draft.date,
    laborCharge: draft.laborCharge || '0',
    expenses: draft.expenses || '0',
    discount: draft.discount || '0',
    amountPaid: amountPaidText(draft) || '0',
    paymentMethod: (paid && draft.paymentMethod) || null,
    notes: draft.notes,
    parts: parts.map((p) => ({
      partName: p.partName,
      quantity: p.quantity,
      unitPrice: p.unitPrice || '0',
    })),
    services: services.map((s) => ({
      serviceId: s.serviceId,
      serviceName: s.serviceName,
      price: s.price || '0',
    })),
    odometerKm: draft.odometer,
    nextVisitOn: nextVisit.on,
    nextVisitKm: nextVisit.km,
  };
}
