import Link from 'next/link';
import { getLocale, getTranslations } from 'next-intl/server';
import { ArrowLeft, ReceiptText } from 'lucide-react';
import { prisma } from '@/lib/prisma';
import { requirePageAdmin } from '@/lib/session';
import { getShopInfo } from '@/lib/settings';
import { intlTagFor } from '@/i18n/locales';
import { formatPeso } from '@/lib/calc';
import { formatDate, formatDateTime, formatTime } from '@/lib/utils';
import { addDays, isYmd, shopToday } from '@/lib/reminders';
import { METHOD_KEYS, dayClosing } from '@/lib/payments';
import { expensesOn, lessExpenses, summarizeExpenses } from '@/lib/expenses';
import { Button } from '@/components/ui/button';
import { Ledger, LedgerRow } from '@/components/ui/card';
import { Meter } from '@/components/ui/meter';
import { PageHeader } from '@/components/ui/page-header';
import { EmptyState } from '@/components/ui/misc';
import { DayControls } from '@/components/ui/day-controls';

export const metadata = { title: 'Daily closing — AutoCare' };
export const dynamic = 'force-dynamic';

/**
 * Pagsasara ng araw — the day's money, to count the drawer against.
 *
 * Everything received on one shop day, whenever the job was done: in all, by
 * method, by who took it, and each payment in the order it came in — and what
 * went out again (Gastos). The drawer line is cash received less cash paid
 * out. It prints on one sheet, in black, so it can be kept with the day's
 * cash.
 *
 * Owner only, like the rest of Reports (re-checked here, not just in the
 * middleware).
 */
export default async function DayClosingPage({
  searchParams,
}: {
  searchParams: Promise<{ date?: string }>;
}) {
  await requirePageAdmin();
  const params = await searchParams;
  const [t, tj, tp, te, locale, shop] = await Promise.all([
    getTranslations('closing'),
    getTranslations('job'),
    getTranslations('payments'),
    getTranslations('expenses'),
    getLocale(),
    getShopInfo(),
  ]);
  const tag = intlTagFor(locale);
  const peso = (v: number) => formatPeso(v, tag);
  const signed = (v: number) => (v < 0 ? `−${peso(-v)}` : peso(v));

  const today = shopToday();
  // Anything that is not a real day up to today falls back to today.
  const day = params.date && isYmd(params.date) && params.date <= today ? params.date : today;
  const [closing, expenses] = await Promise.all([dayClosing(prisma, day), expensesOn(prisma, day)]);
  const { summary } = closing;
  const spent = summarizeExpenses(expenses);
  // What the drawer should hold from the day: cash in, less cash paid out.
  const drawer = lessExpenses(summary.cash, spent.cash);
  const leftOver = lessExpenses(summary.total, spent.total);

  const dayLabel = formatDate(`${day}T00:00:00`, tag);
  const methodLabel = (key: (typeof METHOD_KEYS)[number]) =>
    key === 'NONE' ? t('methodNone') : tj(`method_${key}` as never);

  return (
    <div className="space-y-6">
      <div className="no-print space-y-6">
        <Button asChild variant="ghost" size="compact" className="-ml-2">
          <Link href="/reports">
            <ArrowLeft aria-hidden />
            <span>{t('backToReports')}</span>
          </Link>
        </Button>
        <PageHeader
          eyebrow={day === today ? t('today') : undefined}
          title={t('title')}
          description={t('subtitle')}
        />
        <DayControls
          basePath="/reports/day"
          day={day}
          today={today}
          prevDay={addDays(day, -1)}
          nextDay={day < today ? addDays(day, 1) : null}
          labels={{ prev: t('prevDay'), next: t('nextDay'), date: t('pickDate'), print: t('print') }}
        />
      </div>

      {/* The sheet: what is on screen is what prints. */}
      <article className="receipt-sheet closing-sheet space-y-6">
        <header className="print-only border-b-2 border-foreground pb-2 text-center">
          <p className="text-xl font-bold uppercase">{shop.name}</p>
          <p className="text-lg font-bold">{t('title')}</p>
        </header>

        <p className="text-xl font-bold" data-testid="closing-day">
          {dayLabel}
        </p>

        <Meter
          className="no-print"
          label={t('total')}
          amount={signed(summary.total)}
          status={
            <span className="rounded-full bg-white/10 px-3 py-1 text-base font-semibold text-white">
              {t('paymentCount', { count: summary.count })}
            </span>
          }
          details={[{ label: t('cashInDrawer'), value: signed(drawer) }]}
        />
        {/* The meter is a dark panel; on paper the same two figures are plain. */}
        <dl className="print-only space-y-1 text-lg">
          <div className="flex justify-between gap-4 font-bold">
            <dt>{t('total')}</dt>
            <dd className="num">{signed(summary.total)}</dd>
          </div>
        </dl>

        {/* One under the other on the screen, two across on paper. */}
        <div className="closing-parts space-y-6">
          {/* The drawer: the one figure to count the cash against. */}
          <Ledger title={t('drawerTitle')}>
            <LedgerRow testId="drawer-cash-in" label={t('cashReceived')} value={signed(summary.cash)} />
            <LedgerRow
              testId="drawer-cash-out"
              label={t('cashOut')}
              hint={te('count', { count: expenses.filter((e) => e.method === 'CASH').length })}
              value={spent.cash > 0 ? `−${peso(spent.cash)}` : peso(0)}
            />
            <LedgerRow
              testId="drawer-expected"
              label={t('cashInDrawer')}
              hint={drawer < 0 ? t('drawerShort') : undefined}
              value={signed(drawer)}
              tone={drawer < 0 ? 'owed' : 'default'}
              emphasis
            />
          </Ledger>

          {summary.count === 0 ? (
            <EmptyState title={t('empty')} />
          ) : (
            <>
              <Ledger title={t('byMethod')}>
                {METHOD_KEYS.filter((k) => summary.byMethod[k].count > 0).map((key) => (
                  <LedgerRow
                    key={key}
                    testId={`method-${key}`}
                    label={methodLabel(key)}
                    hint={t('paymentCount', { count: summary.byMethod[key].count })}
                    value={signed(summary.byMethod[key].amount)}
                  />
                ))}
              </Ledger>

              <Ledger title={t('byReceiver')}>
                {summary.byReceiver.map((r) => (
                  <LedgerRow
                    key={r.id ?? '-'}
                    label={r.name ?? t('unknownReceiver')}
                    hint={`${t('paymentCount', { count: r.count })} · ${tj('method_CASH')}: ${signed(r.cash)}`}
                    value={signed(r.total)}
                  />
                ))}
              </Ledger>
            </>
          )}

          {/* Money out: every expense of the day, and what was left of it. */}
          {expenses.length > 0 ? (
            <Ledger title={t('expensesTitle')}>
              {expenses.map((e) => (
                <LedgerRow
                  key={e.id}
                  testId="closing-expense"
                  label={e.note ? `${te(`category_${e.category}`)} · ${e.note}` : te(`category_${e.category}`)}
                  hint={[te(`method_${e.method}`), e.recordedBy].filter(Boolean).join(' · ')}
                  value={peso(e.amount)}
                />
              ))}
              <LedgerRow
                testId="closing-expenses-total"
                label={t('expensesTotal')}
                value={peso(spent.total)}
              />
              <LedgerRow
                testId="closing-left-over"
                label={t('leftOver')}
                value={signed(leftOver)}
                tone={leftOver < 0 ? 'owed' : 'default'}
                emphasis
              />
            </Ledger>
          ) : null}
          <p className="no-print">
            <Button asChild variant="outline" className="w-full justify-start sm:w-auto">
              <Link href={day === today ? '/expenses' : `/expenses?date=${day}`}>
                <ReceiptText aria-hidden />
                <span>{t('addExpense')}</span>
              </Link>
            </Button>
          </p>

          <Ledger title={t('workTitle')}>
            <LedgerRow label={t('jobsRecorded')} value={String(closing.jobs.count)} />
            <LedgerRow label={t('billed')} value={peso(closing.jobs.billed)} />
            <LedgerRow
              label={t('newDebt')}
              value={peso(closing.jobs.unpaid)}
              tone={closing.jobs.unpaid > 0 ? 'owed' : 'default'}
            />
            <LedgerRow
              testId="collected-debt"
              label={t('collectedDebt')}
              value={signed(summary.collected)}
            />
          </Ledger>
        </div>

        {summary.count > 0 ? (
          <section className="closing-payments space-y-3" aria-labelledby="each-payment">
            <h2 id="each-payment">{t('listTitle')}</h2>
            <ul className="divide-y divide-border rounded-2xl border border-border bg-card shadow-surface">
              {closing.payments.map((p) => (
                <li
                  key={p.id}
                  className="relative flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 px-5 py-3 hover:bg-accent"
                >
                  <span className="min-w-0">
                    <span className="block text-lg [overflow-wrap:anywhere]">
                      <span className="num">{formatTime(p.recordedAt, tag)}</span> ·{' '}
                      {/* Stretched over the row, so there is more than a job
                          number to aim at. */}
                      <Link
                        href={`/jobs/${p.jobId}`}
                        className="underline underline-offset-4 after:absolute after:inset-0 after:content-[''] focus-visible:outline-none focus-visible:after:ring-4 focus-visible:after:ring-inset focus-visible:after:ring-ring"
                      >
                        {p.jobNumber}
                      </Link>{' '}
                      · {p.customer}
                    </span>
                    <span className="block text-base text-muted-foreground">
                      {[
                        p.plate,
                        tp(`kind_${p.kind}` as never),
                        methodLabel(p.method ?? 'NONE'),
                        p.receivedBy,
                      ]
                        .filter(Boolean)
                        .join(' · ')}
                    </span>
                  </span>
                  <span className="num ml-auto text-xl font-semibold">{signed(p.amount)}</span>
                </li>
              ))}
            </ul>
          </section>
        ) : null}

        <footer className="print-only space-y-6 pt-4 text-base">
          <p>
            {t('printedOn')}: {formatDateTime(new Date(), tag)}
          </p>
          <p>{t('countedBy')}: ______________________________</p>
        </footer>
      </article>
    </div>
  );
}
