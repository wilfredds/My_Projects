import type { Prisma, PrismaClient } from '@prisma/client';
import { computeJobTotals, computeLineTotal, toDecimalString, type JobTotals } from './calc';
import { nextJobNumber, notDeleted } from './jobs';
import { recordPaymentForNewJob, syncPaymentsAfterEdit } from './payments';
import { dateToYmd, shopToday, ymdToDate } from './reminders';
import { isDuplicateRequest } from './request-id';
import { decimalToNumber } from './utils';
import type { JobInput } from './validation';

/**
 * Writing a job: a new one, or changes to an existing one.
 *
 * Called by `saveJobAction` once the request has been checked (signed in,
 * allowed, `jobSchema` passed). It lives here, away from the web request, so
 * tests/save-job-db.test.ts can prove the parts that involve money and timing
 * against a real database.
 *
 * Subtotal, total, balance and status are computed here from the line items.
 * They are never read from the request.
 */

export type SaveJobResult =
  | {
      ok: true;
      job: { id: string; jobNumber: string };
      totals: JobTotals;
      /** True when this exact save had already been done (see lib/request-id.ts). */
      repeated: boolean;
    }
  | { ok: false; reason: 'notFound' | 'vehicle' | 'futureDate' | 'changed' };

/** Everything about a job that is written the same way for a new and an old one. */
function rowsFor(data: JobInput) {
  const totals = computeJobTotals(data);
  return {
    totals,
    fields: {
      customerId: data.customerId,
      vehicleId: data.vehicleId,
      mechanicId: data.mechanicId,
      date: data.date,
      paymentMethod: data.paymentMethod ?? null,
      notes: data.notes ?? null,
      odometerKm: data.odometerKm,
      nextVisitOn: data.nextVisitOn ? ymdToDate(data.nextVisitOn) : null,
      nextVisitKm: data.nextVisitKm,
      laborCharge: toDecimalString(totals.laborCharge),
      expenses: toDecimalString(totals.expenses),
      discount: toDecimalString(totals.discount),
      subtotal: toDecimalString(totals.subtotal),
      total: toDecimalString(totals.total),
      amountPaid: toDecimalString(totals.amountPaid),
      balance: toDecimalString(totals.balance),
      status: totals.status,
    },
    parts: data.parts.map((p) => ({
      partName: p.partName,
      quantity: p.quantity,
      unitPrice: toDecimalString(p.unitPrice),
      lineTotal: toDecimalString(computeLineTotal(p.quantity, p.unitPrice)),
    })),
    services: data.services.map((s) => ({
      serviceId: s.serviceId || null,
      serviceName: s.serviceName,
      price: toDecimalString(s.price),
    })),
  };
}

/** Checks the database has to answer, the same for a new job and an edit. */
async function refusal(
  db: PrismaClient,
  data: JobInput,
  today: string,
): Promise<Extract<SaveJobResult, { ok: false }> | null> {
  // Work is recorded once it is done. A date typed a year ahead would take the
  // job, and the money paid with it, out of every report until then.
  if (dateToYmd(data.date) > today) return { ok: false, reason: 'futureDate' };

  // The vehicle must actually belong to the customer — never trust the pair.
  const vehicle = await db.vehicle.findUnique({
    where: { id: data.vehicleId },
    select: { customerId: true },
  });
  if (!vehicle || vehicle.customerId !== data.customerId) return { ok: false, reason: 'vehicle' };
  return null;
}

export async function createJob(
  db: PrismaClient,
  input: { data: JobInput; userId: string; requestId?: string | null; today?: string },
): Promise<SaveJobResult> {
  const { data, userId } = input;
  const requestId = input.requestId ?? null;
  const rows = rowsFor(data);

  /** The job this same save already made, if it did. Only ever the sender's own. */
  const alreadySaved = async (): Promise<SaveJobResult | null> => {
    if (!requestId) return null;
    const job = await db.job.findUnique({
      where: { requestId },
      select: { id: true, jobNumber: true, createdById: true },
    });
    if (!job || job.createdById !== userId) return null;
    return {
      ok: true,
      job: { id: job.id, jobNumber: job.jobNumber },
      totals: rows.totals,
      repeated: true,
    };
  };

  const already = await alreadySaved();
  if (already) return already;

  const refused = await refusal(db, data, input.today ?? shopToday());
  if (refused) return refused;

  try {
    const job = await db.$transaction(async (tx) => {
      const jobNumber = await nextJobNumber(tx, data.date);
      const created = await tx.job.create({
        data: {
          ...rows.fields,
          jobNumber,
          requestId,
          createdById: userId,
          parts: { create: rows.parts },
          services: { create: rows.services },
        },
        select: { id: true, jobNumber: true },
      });

      // Whatever was paid on the spot, received on the job's own date.
      await recordPaymentForNewJob(tx, {
        jobId: created.id,
        amountPaid: rows.totals.amountPaid,
        method: data.paymentMethod ?? null,
        jobDate: data.date,
        userId,
      });
      return created;
    });
    return { ok: true, job, totals: rows.totals, repeated: false };
  } catch (error) {
    // The same save arrived twice at once, and the other one won. Its whole
    // transaction is in; this one left nothing behind, not even a job number.
    if (isDuplicateRequest(error)) {
      const winner = await alreadySaved();
      if (winner) return winner;
    }
    throw error;
  }
}

/**
 * Save changes to a job.
 *
 * `expectedUpdatedAt` is the job's `updatedAt` as it was when the edit screen
 * was opened. If the job has changed since — most often because someone took a
 * payment on another phone — nothing is saved and the caller is told. Without
 * this, saving an old screen put the old amount paid back, and the payment
 * just received was cancelled by a "correction" nobody had asked for.
 */
export async function updateJob(
  db: PrismaClient,
  input: {
    id: string;
    data: JobInput;
    userId: string;
    expectedUpdatedAt: Date;
    today?: string;
  },
): Promise<SaveJobResult> {
  const { id, data, userId } = input;
  const today = input.today ?? shopToday();
  const refused = await refusal(db, data, today);
  if (refused) return refused;

  const rows = rowsFor(data);

  return db.$transaction(async (tx) => {
    // Locked until this save is done, as in `receivePayment`, so a payment
    // cannot slip in between the check below and the write.
    await tx.$queryRaw`SELECT "id" FROM "Job" WHERE "id" = ${id} FOR UPDATE`;
    const before = await tx.job.findFirst({
      where: { id, ...notDeleted },
      include: { parts: true, services: true },
    });
    if (!before) return { ok: false as const, reason: 'notFound' as const };

    if (before.updatedAt.getTime() !== input.expectedUpdatedAt.getTime()) {
      // Unless what is there is exactly what is being saved: then the change
      // was this same save, whose answer never reached the phone.
      if (sameJob(before, rows)) {
        return {
          ok: true as const,
          job: { id: before.id, jobNumber: before.jobNumber },
          totals: rows.totals,
          repeated: true,
        };
      }
      return { ok: false as const, reason: 'changed' as const };
    }

    // Replace the line items wholesale — simplest correct behaviour, and the
    // job is small enough that it costs nothing.
    await tx.jobPart.deleteMany({ where: { jobId: id } });
    await tx.jobService.deleteMany({ where: { jobId: id } });

    // A new due date is a new reminder: put it back on the Babalikan list even
    // if the old one had been marked done.
    const dueChanged =
      (before.nextVisitOn?.getTime() ?? null) !== (rows.fields.nextVisitOn?.getTime() ?? null);

    const updated = await tx.job.update({
      where: { id },
      data: {
        ...rows.fields,
        ...(dueChanged ? { reminderDoneAt: null } : {}),
        parts: { create: rows.parts },
        services: { create: rows.services },
      },
      select: { id: true, jobNumber: true },
    });

    // Keep the payment ledger adding up to the new amount paid.
    await syncPaymentsAfterEdit(tx, {
      jobId: id,
      before: {
        amountPaid: decimalToNumber(before.amountPaid),
        date: before.date,
        method: before.paymentMethod,
      },
      after: {
        amountPaid: rows.totals.amountPaid,
        date: data.date,
        method: data.paymentMethod ?? null,
      },
      userId,
      today,
    });

    return { ok: true as const, job: updated, totals: rows.totals, repeated: false };
  });
}

type StoredJob = Prisma.JobGetPayload<{ include: { parts: true; services: true } }>;

/** Is the job in the database already exactly what is being saved? */
function sameJob(stored: StoredJob, rows: ReturnType<typeof rowsFor>): boolean {
  const { fields } = rows;
  const time = (d: Date | null) => d?.getTime() ?? null;
  const money = [
    'laborCharge',
    'expenses',
    'discount',
    'subtotal',
    'total',
    'amountPaid',
    'balance',
  ] as const;
  const list = (lines: string[]) => [...lines].sort().join('\n');

  return (
    stored.customerId === fields.customerId &&
    stored.vehicleId === fields.vehicleId &&
    stored.mechanicId === fields.mechanicId &&
    stored.paymentMethod === fields.paymentMethod &&
    stored.notes === fields.notes &&
    stored.odometerKm === fields.odometerKm &&
    stored.nextVisitKm === fields.nextVisitKm &&
    time(stored.date) === time(fields.date) &&
    time(stored.nextVisitOn) === time(fields.nextVisitOn) &&
    money.every((key) => toDecimalString(stored[key]) === fields[key]) &&
    list(stored.parts.map((p) => `${p.partName}|${p.quantity}|${toDecimalString(p.unitPrice)}`)) ===
      list(rows.parts.map((p) => `${p.partName}|${p.quantity}|${p.unitPrice}`)) &&
    list(stored.services.map((s) => `${s.serviceName}|${toDecimalString(s.price)}`)) ===
      list(rows.services.map((s) => `${s.serviceName}|${s.price}`))
  );
}
