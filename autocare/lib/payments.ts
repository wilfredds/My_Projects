import type { PaymentMethod, Prisma, PrismaClient } from '@prisma/client';
import { computeJobTotals, toCentavos, toDecimalString, toPesos, type JobTotals } from './calc';
import { addDays, dateToYmd, shopToday, ymdToDate } from './reminders';

/**
 * The payment ledger.
 *
 * Every peso that reaches a job is one Payment row, dated on the shop's
 * calendar day it arrived. The rule kept by every function here, always
 * inside the same transaction that changes the job:
 *
 *     sum(Payment.amount for a job) === Job.amountPaid
 *
 * Job.amountPaid stays as the running total because balance and status are
 * derived from it (lib/calc.ts). The ledger adds *when*, which is what makes
 * "Pera ngayong araw" count a debt collected today.
 */

type Tx = Prisma.TransactionClient;

/** The shop's calendar date of a moment (a job date, or now). */
export function shopDayOf(date: Date): string {
  return shopToday(undefined, date);
}

/** What a newly recorded job was paid on the spot, on the job's own date. */
export async function recordPaymentForNewJob(
  tx: Tx,
  input: {
    jobId: string;
    amountPaid: number;
    method: PaymentMethod | null;
    jobDate: Date;
    userId: string;
  },
): Promise<void> {
  if (toCentavos(input.amountPaid) === 0) return;
  await tx.payment.create({
    data: {
      jobId: input.jobId,
      amount: toDecimalString(input.amountPaid),
      method: input.method,
      kind: 'WITH_JOB',
      receivedOn: ymdToDate(shopDayOf(input.jobDate)),
      receivedById: input.userId,
    },
  });
}

/**
 * After a job is edited, bring its payments back in line:
 *
 * - a changed amount paid becomes one ADJUSTMENT for the difference, dated
 *   today (an increase is usually money just handed over; a decrease, a
 *   correction — either way it happened today);
 * - a changed job date moves the WITH_JOB payment with it, since that money
 *   came in with the job;
 * - a changed payment method is carried to the WITH_JOB payment. Not when the
 *   edit takes everything paid back: that corrects the money that came in, so
 *   it keeps the method it came in by, and that day's closing still adds up.
 */
export async function syncPaymentsAfterEdit(
  tx: Tx,
  input: {
    jobId: string;
    before: { amountPaid: number; date: Date; method: PaymentMethod | null };
    after: { amountPaid: number; date: Date; method: PaymentMethod | null };
    userId: string;
    today?: string;
  },
): Promise<void> {
  const { before } = input;
  const after =
    toCentavos(input.after.amountPaid) === 0
      ? { ...input.after, method: before.method }
      : input.after;

  const movedDay = shopDayOf(before.date) !== shopDayOf(after.date);
  if (movedDay || before.method !== after.method) {
    await tx.payment.updateMany({
      where: { jobId: input.jobId, kind: 'WITH_JOB' },
      data: {
        ...(movedDay ? { receivedOn: ymdToDate(shopDayOf(after.date)) } : {}),
        ...(before.method !== after.method ? { method: after.method } : {}),
      },
    });
  }

  const deltaCentavos = toCentavos(after.amountPaid) - toCentavos(before.amountPaid);
  if (deltaCentavos !== 0) {
    await tx.payment.create({
      data: {
        jobId: input.jobId,
        amount: toDecimalString(toPesos(deltaCentavos)),
        method: after.method,
        kind: 'ADJUSTMENT',
        receivedOn: ymdToDate(input.today ?? shopToday()),
        receivedById: input.userId,
      },
    });
  }
}

export type ReceivePaymentResult =
  | {
      ok: true;
      jobNumber: string;
      before: JobTotals;
      after: JobTotals;
      /** True when this exact payment had already been taken (lib/request-id.ts). */
      repeated: boolean;
    }
  | { ok: false; reason: 'notFound' | 'invalidAmount' | 'tooMuch' };

/**
 * "Tumanggap ng bayad": money handed over later for a job still owed.
 *
 * The job's row is locked for the length of the transaction, so two people
 * recording the same payment at the same moment cannot both succeed and push
 * the job past its total. The totals are recomputed from the line items with
 * lib/calc.ts — the same function as everywhere else — never taken from the
 * request.
 *
 * With a `requestId`, sending the same payment again (the signal dropped before
 * the phone heard it was saved) takes nothing more: it reports the job as it is.
 */
export async function receivePayment(
  db: PrismaClient,
  input: {
    jobId: string;
    amount: number;
    method: PaymentMethod | null;
    userId: string;
    requestId?: string | null;
    today?: string;
  },
): Promise<ReceivePaymentResult> {
  const cents = toCentavos(input.amount);
  if (!Number.isFinite(input.amount) || cents <= 0) return { ok: false, reason: 'invalidAmount' };

  return db.$transaction(async (tx) => {
    await tx.$queryRaw`SELECT "id" FROM "Job" WHERE "id" = ${input.jobId} FOR UPDATE`;
    const job = await tx.job.findFirst({
      where: { id: input.jobId, deletedAt: null },
      include: { parts: true, services: true },
    });
    if (!job) return { ok: false as const, reason: 'notFound' as const };

    const base = {
      laborCharge: job.laborCharge,
      expenses: job.expenses,
      discount: job.discount,
      parts: job.parts,
      services: job.services,
    };
    const before = computeJobTotals({ ...base, amountPaid: job.amountPaid });

    // The job is locked, so two copies of one payment are looked at in turn.
    if (input.requestId) {
      const already = await tx.payment.findUnique({
        where: { requestId: input.requestId },
        select: { jobId: true, receivedById: true },
      });
      if (already && already.jobId === job.id && already.receivedById === input.userId) {
        return {
          ok: true as const,
          jobNumber: job.jobNumber,
          before,
          after: before,
          repeated: true,
        };
      }
    }

    if (cents > toCentavos(before.balance)) return { ok: false as const, reason: 'tooMuch' as const };

    const after = computeJobTotals({
      ...base,
      amountPaid: toPesos(toCentavos(before.amountPaid) + cents),
    });

    await tx.payment.create({
      data: {
        jobId: job.id,
        amount: toDecimalString(toPesos(cents)),
        method: input.method,
        kind: 'COLLECTED',
        receivedOn: ymdToDate(input.today ?? shopToday()),
        receivedById: input.userId,
        requestId: input.requestId ?? null,
      },
    });
    await tx.job.update({
      where: { id: job.id },
      data: {
        amountPaid: toDecimalString(after.amountPaid),
        balance: toDecimalString(after.balance),
        status: after.status,
        paymentMethod: input.method ?? job.paymentMethod,
      },
    });

    return { ok: true as const, jobNumber: job.jobNumber, before, after, repeated: false };
  });
}

/* ------------------------------------------------------------------ income */

/** Payments that count: their job is not in the Trash. */
const livePayments = { job: { deletedAt: null } } as const;

/** Money received from `from` to `to` (inclusive, shop calendar dates). */
export async function incomeBetween(db: PrismaClient, from: string, to: string): Promise<number> {
  const result = await db.payment.aggregate({
    _sum: { amount: true },
    where: { ...livePayments, receivedOn: { gte: ymdToDate(from), lte: ymdToDate(to) } },
  });
  return toPesos(toCentavos(result._sum.amount ?? 0));
}

/** Money received per day, "YYYY-MM-DD" → pesos, days with nothing left out. */
export async function incomeByDay(
  db: PrismaClient,
  from: string,
  to: string,
): Promise<Map<string, number>> {
  const rows = await db.payment.groupBy({
    by: ['receivedOn'],
    _sum: { amount: true },
    where: { ...livePayments, receivedOn: { gte: ymdToDate(from), lte: ymdToDate(to) } },
    orderBy: { receivedOn: 'asc' },
  });
  const map = new Map<string, number>();
  for (const row of rows) {
    const pesos = toPesos(toCentavos(row._sum.amount ?? 0));
    if (pesos !== 0) map.set(dateToYmd(row.receivedOn), pesos);
  }
  return map;
}

/** Fold daily income into months, "YYYY-MM" → pesos. */
export function byMonth(daily: Map<string, number>): Map<string, number> {
  const months = new Map<string, number>();
  for (const [day, pesos] of daily) {
    const key = day.slice(0, 7);
    months.set(key, toPesos(toCentavos((months.get(key) ?? 0) + pesos)));
  }
  return months;
}

/** The first day of the shop's current month, and the same twelve months back. */
export function monthStart(today: string, monthsBack = 0): string {
  const [y, m] = today.split('-').map(Number);
  const d = new Date(Date.UTC(y!, m! - 1 - monthsBack, 1));
  return dateToYmd(d);
}

/** The day after `ymd`, for half-open ranges over job dates. */
export function dayAfter(ymd: string): Date {
  return ymdToDate(addDays(ymd, 1));
}

/* ----------------------------------------------------------- daily closing */

/** One payment as the closing page lists it. */
export interface ClosingPayment {
  id: string;
  /** When it was recorded (for the time of day). */
  recordedAt: Date;
  amount: number;
  method: PaymentMethod | null;
  kind: 'WITH_JOB' | 'COLLECTED' | 'ADJUSTMENT';
  jobId: string;
  jobNumber: string;
  /** The day the work was done, "YYYY-MM-DD" — not always the day it was paid. */
  jobDay: string;
  customer: string;
  plate: string;
  /** Who took the money: the account (two people can share a name) and its name. */
  receivedById: string | null;
  receivedBy: string | null;
}

export type MethodKey = PaymentMethod | 'NONE';
export const METHOD_KEYS: MethodKey[] = ['CASH', 'GCASH', 'OTHER', 'NONE'];

export interface ClosingSummary {
  total: number;
  count: number;
  /** What should be in the cash drawer from today's takings. */
  cash: number;
  byMethod: Record<MethodKey, { amount: number; count: number }>;
  /** Per person who took the money, largest first. */
  byReceiver: { id: string | null; name: string | null; total: number; cash: number; count: number }[];
  /** Old utang paid on this day — money for jobs done on an earlier day. */
  collected: number;
}

/**
 * Add up a day's payments: in all, by method, and by who received them. Pure,
 * and in centavos, so the figures a shop counts its drawer against cannot
 * drift. Corrections (negative adjustments) are included, so every figure is
 * net.
 */
export function summarizePayments(payments: ClosingPayment[], day: string): ClosingSummary {
  const methods = Object.fromEntries(
    METHOD_KEYS.map((k) => [k, { cents: 0, count: 0 }]),
  ) as Record<MethodKey, { cents: number; count: number }>;
  const receivers = new Map<
    string,
    { id: string | null; name: string | null; cents: number; cash: number; count: number }
  >();
  let total = 0;
  let collected = 0;

  for (const p of payments) {
    const cents = toCentavos(p.amount);
    const key: MethodKey = p.method ?? 'NONE';
    total += cents;
    methods[key].cents += cents;
    methods[key].count += 1;
    // By the job's date, not the payment's kind: a balance settled later the
    // same afternoon is that day's work being paid, not an old debt.
    if (p.jobDay < day) collected += cents;

    const who = p.receivedById ?? '';
    const entry = receivers.get(who) ?? {
      id: p.receivedById,
      name: p.receivedBy,
      cents: 0,
      cash: 0,
      count: 0,
    };
    entry.cents += cents;
    if (key === 'CASH') entry.cash += cents;
    entry.count += 1;
    receivers.set(who, entry);
  }

  return {
    total: toPesos(total),
    count: payments.length,
    cash: toPesos(methods.CASH.cents),
    byMethod: Object.fromEntries(
      METHOD_KEYS.map((k) => [k, { amount: toPesos(methods[k].cents), count: methods[k].count }]),
    ) as ClosingSummary['byMethod'],
    byReceiver: Array.from(receivers.values())
      .map((r) => ({
        id: r.id,
        name: r.name,
        total: toPesos(r.cents),
        cash: toPesos(r.cash),
        count: r.count,
      }))
      .sort((a, b) => b.total - a.total || (a.name ?? '').localeCompare(b.name ?? '')),
    collected: toPesos(collected),
  };
}

export interface DayClosing {
  day: string;
  payments: ClosingPayment[];
  summary: ClosingSummary;
  /** The work recorded for that day: how many jobs, billed, and left unpaid. */
  jobs: { count: number; billed: number; unpaid: number };
}

/**
 * Everything about one shop day's money: each payment received (jobs in the
 * Trash left out), the summary to count the drawer against, and the work
 * recorded for that day.
 */
export async function dayClosing(db: PrismaClient, day: string): Promise<DayClosing> {
  const dayJobs = { deletedAt: null, date: { gte: ymdToDate(day), lt: dayAfter(day) } };
  const [rows, jobs, owed] = await Promise.all([
    db.payment.findMany({
      where: { ...livePayments, receivedOn: ymdToDate(day) },
      orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
      select: {
        id: true,
        createdAt: true,
        amount: true,
        method: true,
        kind: true,
        receivedBy: { select: { id: true, name: true } },
        job: {
          select: {
            id: true,
            jobNumber: true,
            date: true,
            customer: { select: { fullName: true } },
            vehicle: { select: { plateNumber: true } },
          },
        },
      },
    }),
    db.job.aggregate({ _count: { _all: true }, _sum: { total: true }, where: dayJobs }),
    // Apart, so that a job once paid for too much is not taken off what the
    // others owe (see sumOwed in lib/calc.ts).
    db.job.aggregate({ _sum: { balance: true }, where: { ...dayJobs, balance: { gt: 0 } } }),
  ]);

  const payments: ClosingPayment[] = rows.map((r) => ({
    id: r.id,
    recordedAt: r.createdAt,
    amount: toPesos(toCentavos(r.amount)),
    method: r.method,
    kind: r.kind,
    jobId: r.job.id,
    jobNumber: r.job.jobNumber,
    jobDay: dateToYmd(r.job.date),
    customer: r.job.customer.fullName,
    plate: r.job.vehicle.plateNumber,
    receivedById: r.receivedBy?.id ?? null,
    receivedBy: r.receivedBy?.name ?? null,
  }));

  return {
    day,
    payments,
    summary: summarizePayments(payments, day),
    jobs: {
      count: jobs._count._all,
      billed: toPesos(toCentavos(jobs._sum.total ?? 0)),
      unpaid: toPesos(toCentavos(owed._sum.balance ?? 0)),
    },
  };
}
