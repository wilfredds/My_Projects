import type { ExpenseCategory, PaymentMethod, PrismaClient, Role } from '@prisma/client';
import { toCentavos, toDecimalString, toPesos, type MoneyLike } from './calc';
import { dateToYmd, ymdToDate } from './reminders';
import { dayAfter } from './payments';
import { isDuplicateRequest } from './request-id';

/**
 * Gastos — money that left the shop.
 *
 * Income alone flatters a talyer: ₱8,000 came in, but ₱3,500 of it went
 * straight back out for the parts. A `ShopExpense` row is one such outgoing,
 * on the shop's calendar day. Three things read them:
 *
 *   * the Gastos page, where they are recorded;
 *   * the daily closing, which takes the CASH ones off the drawer;
 *   * the reports, which take all of them off income to show what was left.
 *
 * They never touch a job. `Job.expenses` is something else — an extra charge
 * billed to a customer.
 *
 * The adding-up is pure and in centavos, like the rest of the money maths.
 */

export const EXPENSE_CATEGORIES = [
  'PARTS',
  'SUPPLIES',
  'SALARY',
  'UTILITIES',
  'RENT',
  'OTHER',
] as const satisfies readonly ExpenseCategory[];

export const EXPENSE_METHODS = ['CASH', 'GCASH', 'OTHER'] as const satisfies readonly PaymentMethod[];

/** The longest note kept with an expense. */
export const EXPENSE_NOTE_MAX = 200;

export interface ExpenseRow {
  id: string;
  /** "YYYY-MM-DD", the shop's calendar day. */
  spentOn: string;
  recordedAt: Date;
  amount: number;
  category: ExpenseCategory;
  method: PaymentMethod;
  note: string | null;
  recordedById: string | null;
  recordedBy: string | null;
}

export interface ExpenseSummary {
  total: number;
  count: number;
  /** Paid out of the cash drawer — what the daily closing subtracts. */
  cash: number;
  /** Only the categories that were used, largest first. */
  byCategory: { category: ExpenseCategory; amount: number; count: number }[];
}

/** Add up expenses: in all, out of the drawer, and by what they were for. */
export function summarizeExpenses(
  expenses: Pick<ExpenseRow, 'amount' | 'category' | 'method'>[],
): ExpenseSummary {
  const categories = new Map<ExpenseCategory, { cents: number; count: number }>();
  let total = 0;
  let cash = 0;
  for (const e of expenses) {
    const cents = toCentavos(e.amount);
    total += cents;
    if (e.method === 'CASH') cash += cents;
    const entry = categories.get(e.category) ?? { cents: 0, count: 0 };
    entry.cents += cents;
    entry.count += 1;
    categories.set(e.category, entry);
  }
  return {
    total: toPesos(total),
    count: expenses.length,
    cash: toPesos(cash),
    byCategory: Array.from(categories.entries())
      .map(([category, v]) => ({ category, amount: toPesos(v.cents), count: v.count }))
      .sort(
        (a, b) =>
          b.amount - a.amount ||
          EXPENSE_CATEGORIES.indexOf(a.category) - EXPENSE_CATEGORIES.indexOf(b.category),
      ),
  };
}

/** One amount less another, in centavos (so 0.3 − 0.1 is 0.2, not 0.19999…). */
export function lessExpenses(received: number, spent: number): number {
  return toPesos(toCentavos(received) - toCentavos(spent));
}

/**
 * Who may remove an expense.
 *
 * The owner, always. Anyone else only what they recorded themselves, and only
 * on the day they recorded it for — enough to fix a mistyped amount on the
 * spot, not enough to tidy away yesterday's cash-out.
 */
export function canRemoveExpense(
  user: { id: string; role: Role },
  expense: Pick<ExpenseRow, 'recordedById' | 'spentOn'>,
  today: string,
): boolean {
  if (user.role === 'ADMIN') return true;
  return expense.recordedById === user.id && expense.spentOn === today;
}

/**
 * The day a new expense is recorded for.
 *
 * Today unless another day is asked for. Never a future day; and an earlier
 * day only for someone who may back-date (the owner) — it changes the figures
 * of a day that was already closed.
 */
export function resolveExpenseDay(input: {
  requested: string | null;
  today: string;
  canBackdate: boolean;
}): { ok: true; day: string } | { ok: false; reason: 'future' | 'forbidden' } {
  const day = input.requested ?? input.today;
  if (day > input.today) return { ok: false, reason: 'future' };
  if (day !== input.today && !input.canBackdate) return { ok: false, reason: 'forbidden' };
  return { ok: true, day };
}

/* ------------------------------------------------------------------ queries */

/** Live expenses only: removed ones are left out of everything. */
export const liveExpenses = { deletedAt: null } as const;

type Db = PrismaClient;

const rowSelect = {
  id: true,
  spentOn: true,
  createdAt: true,
  amount: true,
  category: true,
  method: true,
  note: true,
  recordedBy: { select: { id: true, name: true } },
} as const;

function toRow(r: {
  id: string;
  spentOn: Date;
  createdAt: Date;
  amount: MoneyLike;
  category: ExpenseCategory;
  method: PaymentMethod;
  note: string | null;
  recordedBy: { id: string; name: string } | null;
}): ExpenseRow {
  return {
    id: r.id,
    spentOn: dateToYmd(r.spentOn),
    recordedAt: r.createdAt,
    amount: toPesos(toCentavos(r.amount)),
    category: r.category,
    method: r.method,
    note: r.note,
    recordedById: r.recordedBy?.id ?? null,
    recordedBy: r.recordedBy?.name ?? null,
  };
}

/**
 * The expenses of one shop day, in the order they were recorded. With
 * `recordedById`, only that person's — what a staff member is shown.
 */
export async function expensesOn(
  db: Db,
  day: string,
  options: { recordedById?: string } = {},
): Promise<ExpenseRow[]> {
  const rows = await db.shopExpense.findMany({
    where: {
      ...liveExpenses,
      spentOn: ymdToDate(day),
      ...(options.recordedById ? { recordedById: options.recordedById } : {}),
    },
    orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
    select: rowSelect,
  });
  return rows.map(toRow);
}

/** Every live expense from one shop day to another, inclusive, oldest first. */
export async function expensesBetween(db: Db, from: string, to: string): Promise<ExpenseRow[]> {
  const rows = await db.shopExpense.findMany({
    where: { ...liveExpenses, spentOn: { gte: ymdToDate(from), lt: dayAfter(to) } },
    orderBy: [{ spentOn: 'asc' }, { createdAt: 'asc' }, { id: 'asc' }],
    select: rowSelect,
  });
  return rows.map(toRow);
}

/** What was spent from one shop day to another, inclusive. */
export async function spentBetween(db: Db, from: string, to: string): Promise<number> {
  const sum = await db.shopExpense.aggregate({
    _sum: { amount: true },
    where: { ...liveExpenses, spentOn: { gte: ymdToDate(from), lt: dayAfter(to) } },
  });
  return toPesos(toCentavos(sum._sum.amount ?? 0));
}

/* ------------------------------------------------------------------- writes */

export interface NewExpense {
  spentOn: string;
  amount: number;
  category: ExpenseCategory;
  method: PaymentMethod;
  note: string | null;
  userId: string;
  /** The phone's id for this save; the same one twice is one expense. */
  requestId?: string | null;
}

export async function addExpense(
  db: Db,
  input: NewExpense,
): Promise<ExpenseRow & { repeated: boolean }> {
  try {
    const row = await db.shopExpense.create({
      data: {
        spentOn: ymdToDate(input.spentOn),
        amount: toDecimalString(input.amount),
        category: input.category,
        method: input.method,
        note: input.note,
        recordedById: input.userId,
        requestId: input.requestId ?? null,
      },
      select: rowSelect,
    });
    return { ...toRow(row), repeated: false };
  } catch (error) {
    if (input.requestId && isDuplicateRequest(error)) {
      const already = await db.shopExpense.findUnique({
        where: { requestId: input.requestId },
        select: rowSelect,
      });
      if (already?.recordedBy?.id === input.userId) return { ...toRow(already), repeated: true };
    }
    throw error;
  }
}

export type RemoveExpenseResult =
  | { ok: true; expense: ExpenseRow }
  | { ok: false; reason: 'notFound' | 'forbidden' };

/**
 * Take an expense off the books (soft delete). The permission is decided here,
 * from the row as it is in the database — never from what the page claims.
 */
export async function removeExpense(
  db: Db,
  input: { id: string; user: { id: string; role: Role }; today: string },
): Promise<RemoveExpenseResult> {
  const found = await db.shopExpense.findFirst({
    where: { id: input.id, ...liveExpenses },
    select: rowSelect,
  });
  if (!found) return { ok: false, reason: 'notFound' };
  const expense = toRow(found);
  if (!canRemoveExpense(input.user, expense, input.today)) {
    return { ok: false, reason: 'forbidden' };
  }
  // `deletedAt: null` in the filter, so two removals at once cannot both win.
  const done = await db.shopExpense.updateMany({
    where: { id: input.id, ...liveExpenses },
    data: { deletedAt: new Date(), deletedById: input.user.id },
  });
  if (done.count === 0) return { ok: false, reason: 'notFound' };
  return { ok: true, expense };
}

/**
 * Undo a removal. The owner can bring back anything; anyone else only what
 * they themselves just removed (the "Ibalik" button on the toast).
 */
export async function restoreExpense(
  db: Db,
  input: { id: string; user: { id: string; role: Role }; today: string },
): Promise<RemoveExpenseResult> {
  const found = await db.shopExpense.findFirst({
    where: { id: input.id, deletedAt: { not: null } },
    select: { ...rowSelect, deletedById: true },
  });
  if (!found) return { ok: false, reason: 'notFound' };
  const expense = toRow(found);
  const mayRestore =
    input.user.role === 'ADMIN' ||
    (found.deletedById === input.user.id && canRemoveExpense(input.user, expense, input.today));
  if (!mayRestore) return { ok: false, reason: 'forbidden' };
  await db.shopExpense.update({
    where: { id: input.id },
    data: { deletedAt: null, deletedById: null },
  });
  return { ok: true, expense };
}
