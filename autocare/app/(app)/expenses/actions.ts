'use server';

import { revalidatePath } from 'next/cache';
import { prisma } from '@/lib/prisma';
import { audit } from '@/lib/audit';
import { can } from '@/lib/rbac';
import { requireCapability, guarded, type ActionResult } from '@/lib/session';
import { expenseSchema, fieldErrors } from '@/lib/validation';
import { shopToday } from '@/lib/reminders';
import { addExpense, removeExpense, resolveExpenseDay, restoreExpense } from '@/lib/expenses';
import { cleanRequestId } from '@/lib/request-id';

/**
 * Gastos — recording money that left the shop.
 *
 * Anyone who works the shop can record one. The day is the shop's today
 * unless the owner picks an earlier one; nobody can record tomorrow's, and
 * staff cannot back-date. Every write is in the activity log.
 */

function refresh() {
  revalidatePath('/expenses');
  revalidatePath('/dashboard');
  revalidatePath('/reports');
  revalidatePath('/reports/day');
}

export async function addExpenseAction(input: {
  amount: string;
  category: string;
  method: string;
  note: string;
  spentOn?: string | null;
  requestId?: string;
}): Promise<ActionResult<{ id: string }>> {
  return guarded(async () => {
    const user = await requireCapability(can.recordExpenses);

    const parsed = expenseSchema.safeParse(input);
    if (!parsed.success) {
      return {
        ok: false,
        messageKey: 'errors.invalidNumber',
        fieldErrors: fieldErrors(parsed.error),
      };
    }

    // Back-dating is the owner's; nobody records tomorrow's.
    const when = resolveExpenseDay({
      requested: parsed.data.spentOn,
      today: shopToday(),
      canBackdate: can.viewAllExpenses(user.role),
    });
    if (!when.ok) {
      return {
        ok: false,
        messageKey: when.reason === 'future' ? 'errors.invalidDate' : 'errors.forbidden',
      };
    }

    const expense = await addExpense(prisma, {
      spentOn: when.day,
      amount: parsed.data.amount,
      category: parsed.data.category,
      method: parsed.data.method,
      note: parsed.data.note,
      userId: user.id,
      requestId: cleanRequestId(input.requestId),
    });

    if (!expense.repeated) {
      await audit({
        userId: user.id,
        action: 'CREATE_EXPENSE',
        entity: 'ShopExpense',
        entityId: expense.id,
        metadata: {
          amount: expense.amount,
          category: expense.category,
          method: expense.method,
          spentOn: expense.spentOn,
          note: expense.note,
        },
      });
    }

    refresh();
    return { ok: true, data: { id: expense.id }, messageKey: 'expenses.saved' };
  });
}

/** "Burahin" on an expense. Soft: it can be brought back. */
export async function removeExpenseAction(id: string): Promise<ActionResult> {
  return change(id, 'remove');
}

/** "Ibalik": undo a removal. */
export async function restoreExpenseAction(id: string): Promise<ActionResult> {
  return change(id, 'restore');
}

async function change(id: string, what: 'remove' | 'restore'): Promise<ActionResult> {
  return guarded(async () => {
    const user = await requireCapability(can.recordExpenses);
    if (typeof id !== 'string' || id.length === 0 || id.length > 64) {
      return { ok: false, messageKey: 'errors.notFound' };
    }

    const input = { id, user: { id: user.id, role: user.role }, today: shopToday() };
    const result =
      what === 'remove' ? await removeExpense(prisma, input) : await restoreExpense(prisma, input);
    if (!result.ok) {
      return {
        ok: false,
        messageKey: result.reason === 'forbidden' ? 'errors.forbidden' : 'errors.notFound',
      };
    }

    await audit({
      userId: user.id,
      action: what === 'remove' ? 'DELETE_EXPENSE' : 'RESTORE_EXPENSE',
      entity: 'ShopExpense',
      entityId: id,
      metadata: {
        amount: result.expense.amount,
        category: result.expense.category,
        spentOn: result.expense.spentOn,
      },
    });

    refresh();
    return { ok: true, messageKey: what === 'remove' ? 'expenses.removed' : 'expenses.restored' };
  });
}
