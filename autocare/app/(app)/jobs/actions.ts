'use server';

import { revalidatePath } from 'next/cache';
import { prisma } from '@/lib/prisma';
import { audit } from '@/lib/audit';
import { can } from '@/lib/rbac';
import { requireCapability, guarded, type ActionResult } from '@/lib/session';
import { jobSchema, customerSchema, vehicleSchema, fieldErrors } from '@/lib/validation';
import { notDeleted, onlyDeleted } from '@/lib/jobs';
import { decimalToNumber } from '@/lib/utils';
import { receivePayment } from '@/lib/payments';
import { createJob, updateJob, type SaveJobResult } from '@/lib/save-job';
import { cleanRequestId } from '@/lib/request-id';
import { findPlate } from '@/lib/search-queries';
import { money } from '@/lib/validation';

/**
 * Job mutations.
 *
 * Non-negotiable rule in here: subtotal, total, balance and status are NEVER
 * read from the request. They are recomputed from the line items with
 * `computeJobTotals` — the same function that drives the live figure in the
 * browser — right before the write (lib/save-job.ts). A client that posts its
 * own total is simply ignored.
 */

export interface SaveJobInput {
  id?: string;
  customerId: string;
  vehicleId: string;
  mechanicId: string | null;
  date: string;
  laborCharge: string;
  expenses: string;
  discount: string;
  amountPaid: string;
  paymentMethod: 'CASH' | 'GCASH' | 'OTHER' | null;
  notes: string;
  parts: { partName: string; quantity: string; unitPrice: string }[];
  services: { serviceId: string | null; serviceName: string; price: string }[];
  /** Odometer reading in km, as typed ("45,210"); blank for none. */
  odometerKm?: string;
  /** "YYYY-MM-DD" the car is due back, or null for no reminder. */
  nextVisitOn?: string | null;
  nextVisitKm?: number | null;
  /** New job: the phone's id for this save (lib/request-id.ts). */
  requestId?: string;
  /** Edit: the job's `updatedAt` when the screen was opened, as an ISO string. */
  expectedUpdatedAt?: string;
}

/** Why a job was not saved, as something the person can act on. */
const SAVE_REFUSED = {
  notFound: 'errors.notFound',
  vehicle: 'wizard.missingVehicle',
  futureDate: 'errors.futureDate',
  changed: 'errors.jobChanged',
} as const;

export async function saveJobAction(
  input: SaveJobInput,
): Promise<ActionResult<{ id: string; jobNumber: string }>> {
  return guarded(async () => {
    const user = await requireCapability(can.manageJobs);

    const parsed = jobSchema.safeParse(input);
    if (!parsed.success) {
      return {
        ok: false,
        messageKey: 'common.unknownError',
        fieldErrors: fieldErrors(parsed.error),
      };
    }

    const isUpdate = Boolean(input.id);
    let result: SaveJobResult;
    if (isUpdate) {
      const expected = new Date(input.expectedUpdatedAt ?? '');
      // No way to tell whether the screen is out of date: treat it as if it is.
      if (Number.isNaN(expected.getTime())) return { ok: false, messageKey: SAVE_REFUSED.changed };
      result = await updateJob(prisma, {
        id: String(input.id),
        data: parsed.data,
        userId: user.id,
        expectedUpdatedAt: expected,
      });
    } else {
      result = await createJob(prisma, {
        data: parsed.data,
        userId: user.id,
        requestId: cleanRequestId(input.requestId),
      });
    }
    if (!result.ok) return { ok: false, messageKey: SAVE_REFUSED[result.reason] };

    const { job, totals } = result;
    if (!result.repeated) {
      await audit({
        userId: user.id,
        action: isUpdate ? 'UPDATE_JOB' : 'CREATE_JOB',
        entity: 'Job',
        entityId: job.id,
        metadata: { jobNumber: job.jobNumber, total: totals.total, status: totals.status },
      });
    }

    revalidatePath('/jobs');
    revalidatePath('/dashboard');
    revalidatePath('/reminders');
    revalidatePath('/collect');
    revalidatePath(`/jobs/${job.id}`);

    return {
      ok: true,
      data: job,
      messageKey: isUpdate ? 'jobs.updated' : 'jobs.saved',
    };
  });
}

/**
 * "Tumanggap ng bayad": record money handed over later for a job still owed.
 * Anyone who records jobs can take a payment. The amount cannot be more than
 * what is still owed, and the job's totals are recomputed from its line items.
 */
export async function receivePaymentAction(input: {
  jobId: string;
  amount: string;
  method: 'CASH' | 'GCASH' | 'OTHER' | null;
  /** The phone's id for this payment (lib/request-id.ts). */
  requestId?: string;
}): Promise<ActionResult<{ balance: number; status: 'PAID' | 'UNPAID' | 'PARTIAL' }>> {
  return guarded(async () => {
    const user = await requireCapability(can.manageJobs);

    const amount = money.safeParse(input.amount);
    const method =
      input.method === 'CASH' || input.method === 'GCASH' || input.method === 'OTHER'
        ? input.method
        : null;
    if (!amount.success || typeof input.jobId !== 'string' || input.jobId.length > 64) {
      return { ok: false, messageKey: 'errors.invalidNumber' };
    }

    const result = await receivePayment(prisma, {
      jobId: input.jobId,
      amount: amount.data,
      method,
      userId: user.id,
      requestId: cleanRequestId(input.requestId),
    });
    if (!result.ok) {
      const messageKey =
        result.reason === 'notFound'
          ? 'errors.notFound'
          : result.reason === 'tooMuch'
            ? 'errors.amountPaidTooHigh'
            : 'errors.invalidNumber';
      return { ok: false, messageKey };
    }

    if (!result.repeated) {
      await audit({
        userId: user.id,
        action: 'RECEIVE_PAYMENT',
        entity: 'Job',
        entityId: input.jobId,
        metadata: {
          jobNumber: result.jobNumber,
          amount: amount.data,
          method,
          balanceBefore: result.before.balance,
          balanceAfter: result.after.balance,
        },
      });
    }

    revalidatePath('/jobs');
    revalidatePath('/dashboard');
    revalidatePath('/collect');
    revalidatePath(`/jobs/${input.jobId}`);
    return {
      ok: true,
      data: { balance: result.after.balance, status: result.after.status },
      messageKey: 'payments.received',
    };
  });
}

/**
 * "Burahin" on a job.
 *
 * This is a SOFT delete: the row is stamped, not destroyed. The job vanishes
 * from every list, report and total immediately, but an owner can bring it
 * back from the Trash page. That matters because the person using this every
 * day is not comfortable with computers, and a mis-tap on a financial record
 * should never be final.
 */
export async function deleteJobAction(jobId: string): Promise<ActionResult> {
  return guarded(async () => {
    const user = await requireCapability(can.deleteJobs);

    const job = await prisma.job.findFirst({
      where: { id: jobId, ...notDeleted },
      select: { id: true, jobNumber: true, total: true, customer: { select: { fullName: true } } },
    });
    if (!job) return { ok: false, messageKey: 'errors.notFound' };

    await prisma.job.update({
      where: { id: jobId },
      data: { deletedAt: new Date(), deletedById: user.id },
    });

    await audit({
      userId: user.id,
      action: 'DELETE_JOB',
      entity: 'Job',
      entityId: jobId,
      metadata: {
        jobNumber: job.jobNumber,
        customer: job.customer.fullName,
        total: decimalToNumber(job.total),
        soft: true,
      },
    });

    revalidatePath('/jobs');
    revalidatePath('/dashboard');
    revalidatePath('/trash');
    return { ok: true, messageKey: 'jobs.deleted' };
  });
}

/** Bring a job back from the Trash. ADMIN only. */
export async function restoreJobAction(jobId: string): Promise<ActionResult> {
  return guarded(async () => {
    const user = await requireCapability(can.restoreJobs);

    const job = await prisma.job.findFirst({
      where: { id: jobId, ...onlyDeleted },
      select: { id: true, jobNumber: true },
    });
    if (!job) return { ok: false, messageKey: 'errors.notFound' };

    await prisma.job.update({
      where: { id: jobId },
      data: { deletedAt: null, deletedById: null },
    });

    await audit({
      userId: user.id,
      action: 'RESTORE_JOB',
      entity: 'Job',
      entityId: jobId,
      metadata: { jobNumber: job.jobNumber },
    });

    revalidatePath('/jobs');
    revalidatePath('/dashboard');
    revalidatePath('/trash');
    return { ok: true, messageKey: 'trash.restored' };
  });
}

/**
 * Destroy a trashed job for good. ADMIN only, and only reachable from the
 * Trash page behind its own confirmation — this is the one genuinely
 * irreversible action in the app.
 */
export async function purgeJobAction(jobId: string): Promise<ActionResult> {
  return guarded(async () => {
    const user = await requireCapability(can.purgeJobs);

    const job = await prisma.job.findFirst({
      where: { id: jobId, ...onlyDeleted },
      select: { id: true, jobNumber: true, total: true, customer: { select: { fullName: true } } },
    });
    if (!job) return { ok: false, messageKey: 'errors.notFound' };

    // JobPart and JobService cascade from the Job.
    await prisma.job.delete({ where: { id: jobId } });

    await audit({
      userId: user.id,
      action: 'PURGE_JOB',
      entity: 'Job',
      entityId: jobId,
      metadata: {
        jobNumber: job.jobNumber,
        customer: job.customer.fullName,
        total: decimalToNumber(job.total),
      },
    });

    revalidatePath('/trash');
    return { ok: true, messageKey: 'trash.purged' };
  });
}

/* ------------------------------------------------ inline creation in wizard */

/**
 * Add a customer without leaving the wizard. Deliberately asks for the minimum:
 * a name. Everything else can be filled in later from the Customers page.
 */
export async function createCustomerInline(input: {
  fullName: string;
  phone: string;
  address: string;
}): Promise<ActionResult<{ id: string; fullName: string; phone: string | null }>> {
  return guarded(async () => {
    const user = await requireCapability(can.manageCustomers);

    const parsed = customerSchema.safeParse(input);
    if (!parsed.success) {
      return { ok: false, messageKey: 'errors.nameRequired', fieldErrors: fieldErrors(parsed.error) };
    }

    const customer = await prisma.customer.create({
      data: { ...parsed.data, createdById: user.id },
      select: { id: true, fullName: true, phone: true },
    });

    await audit({
      userId: user.id,
      action: 'CREATE_CUSTOMER',
      entity: 'Customer',
      entityId: customer.id,
      metadata: { fullName: customer.fullName, via: 'job-wizard' },
    });

    revalidatePath('/customers');
    return { ok: true, data: customer, messageKey: 'customers.created' };
  });
}

/** Add a vehicle to the chosen customer without leaving the wizard. */
export async function createVehicleInline(input: {
  customerId: string;
  plateNumber: string;
  make: string;
  model: string;
  color: string;
}): Promise<
  ActionResult<{
    id: string;
    plateNumber: string;
    make: string | null;
    model: string | null;
    year: number | null;
    color: string | null;
  }>
> {
  return guarded(async () => {
    const user = await requireCapability(can.manageCustomers);

    const parsed = vehicleSchema.safeParse(input);
    if (!parsed.success) {
      return { ok: false, messageKey: 'errors.plateRequired', fieldErrors: fieldErrors(parsed.error) };
    }

    const customer = await prisma.customer.findUnique({
      where: { id: parsed.data.customerId },
      select: { id: true },
    });
    if (!customer) return { ok: false, messageKey: 'errors.notFound' };

    // The wizard has already shown whose plate it is, and offered that car.
    // Recording it for another customer is allowed (cars are sold); twice for
    // the same one never makes sense.
    const same = await findPlate(prisma, parsed.data.plateNumber);
    if (same.some((v) => v.customerId === parsed.data.customerId)) {
      return { ok: false, messageKey: 'vehicles.plateExistsSame' };
    }

    const vehicle = await prisma.vehicle.create({
      data: parsed.data,
      select: { id: true, plateNumber: true, make: true, model: true, year: true, color: true },
    });

    await audit({
      userId: user.id,
      action: 'CREATE_VEHICLE',
      entity: 'Vehicle',
      entityId: vehicle.id,
      metadata: { plateNumber: vehicle.plateNumber, via: 'job-wizard' },
    });

    revalidatePath('/vehicles');
    return { ok: true, data: vehicle, messageKey: 'vehicles.created' };
  });
}
