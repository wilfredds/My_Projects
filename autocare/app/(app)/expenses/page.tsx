import Link from 'next/link';
import { getLocale, getTranslations } from 'next-intl/server';
import { ArrowRight } from 'lucide-react';
import { prisma } from '@/lib/prisma';
import { requirePageUser } from '@/lib/session';
import { can } from '@/lib/rbac';
import { intlTagFor } from '@/i18n/locales';
import { formatPeso } from '@/lib/calc';
import { formatDate, formatTime } from '@/lib/utils';
import { addDays, isYmd, shopToday } from '@/lib/reminders';
import { monthStart } from '@/lib/payments';
import {
  canRemoveExpense,
  expensesOn,
  spentBetween,
  summarizeExpenses,
} from '@/lib/expenses';
import { Button } from '@/components/ui/button';
import { Card, Ledger, LedgerRow, RowList } from '@/components/ui/card';
import { DayControls } from '@/components/ui/day-controls';
import { PageHeader } from '@/components/ui/page-header';
import { EmptyState } from '@/components/ui/misc';
import { ExpenseForm } from './expense-form';
import { RemoveExpenseButton } from './remove-expense-button';

export const metadata = { title: 'Gastos — AutoCare' };
export const dynamic = 'force-dynamic';

/**
 * Gastos — money that left the shop.
 *
 * Everyone who works the shop can record one here. What they are shown
 * differs: the owner sees every expense of any day (wages included), with the
 * day's and the month's totals; staff see only what they themselves recorded
 * today, so they can check it and fix a slip, and nothing else.
 */
export default async function ExpensesPage({
  searchParams,
}: {
  searchParams: Promise<{ date?: string }>;
}) {
  const user = await requirePageUser();
  const params = await searchParams;
  const [t, tc, locale] = await Promise.all([
    getTranslations('expenses'),
    getTranslations('closing'),
    getLocale(),
  ]);
  const tag = intlTagFor(locale);
  const peso = (v: number) => formatPeso(v, tag);

  const seesAll = can.viewAllExpenses(user.role);
  const today = shopToday();
  // Only the owner can look at another day; anything else is today.
  const day =
    seesAll && params.date && isYmd(params.date) && params.date <= today ? params.date : today;

  const [expenses, monthSpent] = await Promise.all([
    expensesOn(prisma, day, seesAll ? {} : { recordedById: user.id }),
    seesAll && day === today ? spentBetween(prisma, monthStart(today), today) : Promise.resolve(null),
  ]);
  const summary = summarizeExpenses(expenses);
  const describe = (e: (typeof expenses)[number]) =>
    e.note ? `${t(`category_${e.category}`)} · ${e.note}` : t(`category_${e.category}`);

  return (
    <div className="space-y-8">
      <PageHeader
        eyebrow={formatDate(`${day}T00:00:00`, tag)}
        title={t('title')}
        description={t('subtitle')}
      />

      {seesAll ? (
        <DayControls
          basePath="/expenses"
          day={day}
          today={today}
          prevDay={addDays(day, -1)}
          nextDay={day < today ? addDays(day, 1) : null}
          labels={{ prev: tc('prevDay'), next: tc('nextDay'), date: tc('pickDate') }}
        />
      ) : null}

      <div className="grid items-start gap-8 lg:grid-cols-2">
        <Card className="p-5 sm:p-6">
          <ExpenseForm day={day} today={today} dayLabel={formatDate(`${day}T00:00:00`, tag)} />
        </Card>

        <div className="space-y-6">
          {seesAll ? (
            <Ledger>
              <div data-testid="expenses-day-total">
                <LedgerRow
                  label={t('dayTotal')}
                  hint={t('count', { count: summary.count })}
                  value={peso(summary.total)}
                  emphasis
                />
              </div>
              <div data-testid="expenses-from-drawer">
                <LedgerRow label={t('fromDrawer')} value={peso(summary.cash)} />
              </div>
              {monthSpent !== null ? (
                <LedgerRow label={t('monthTotal')} value={peso(monthSpent)} />
              ) : null}
            </Ledger>
          ) : null}

          <section className="space-y-3" aria-labelledby="expense-list-title">
            <h2 id="expense-list-title">{seesAll ? t('listTitle') : t('myListTitle')}</h2>
            {expenses.length === 0 ? (
              <EmptyState title={seesAll ? t('empty') : t('myEmpty')} />
            ) : (
              <RowList>
                {expenses.map((e) => (
                  <li
                    key={e.id}
                    className="flex flex-wrap items-center gap-x-4 gap-y-2 px-5 py-4 sm:px-6"
                    data-testid="expense-row"
                  >
                    <span className="min-w-0 flex-1 basis-48">
                      <span className="block text-lg font-semibold [overflow-wrap:anywhere]">
                        {t(`category_${e.category}`)}
                      </span>
                      {e.note ? (
                        <span className="block text-lg [overflow-wrap:anywhere]">{e.note}</span>
                      ) : null}
                      <span className="block text-base text-muted-foreground">
                        {[
                          formatTime(e.recordedAt, tag),
                          t(`method_${e.method}`),
                          seesAll ? (e.recordedBy ?? t('unknownRecorder')) : null,
                        ]
                          .filter(Boolean)
                          .join(' · ')}
                      </span>
                    </span>
                    <span className="num ml-auto text-money font-bold">{peso(e.amount)}</span>
                    {canRemoveExpense(user, e, today) ? (
                      <RemoveExpenseButton id={e.id} amount={peso(e.amount)} what={describe(e)} />
                    ) : null}
                  </li>
                ))}
              </RowList>
            )}
            {!seesAll ? <p className="text-base text-muted-foreground">{t('staffNote')}</p> : null}
          </section>

          {seesAll ? (
            <Button asChild variant="outline" className="w-full justify-between">
              <Link href={day === today ? '/reports/day' : `/reports/day?date=${day}`}>
                <span>{t('seeClosing')}</span>
                <ArrowRight aria-hidden />
              </Link>
            </Button>
          ) : null}
        </div>
      </div>
    </div>
  );
}
