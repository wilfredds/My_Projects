import Link from 'next/link';
import { getLocale, getTranslations } from 'next-intl/server';
import { ArrowLeft } from 'lucide-react';
import { prisma } from '@/lib/prisma';
import { requirePageAdmin } from '@/lib/session';
import { getShopInfo } from '@/lib/settings';
import { intlTagFor } from '@/i18n/locales';
import { formatPeso } from '@/lib/calc';
import { formatDate, formatDateTime, formatTime } from '@/lib/utils';
import { addDays, isYmd, shopToday } from '@/lib/reminders';
import { METHOD_KEYS, dayClosing } from '@/lib/payments';
import { Button } from '@/components/ui/button';
import { Ledger, LedgerRow } from '@/components/ui/card';
import { Meter } from '@/components/ui/meter';
import { PageHeader } from '@/components/ui/page-header';
import { EmptyState } from '@/components/ui/misc';
import { DayControls } from './day-controls';

export const metadata = { title: 'Daily closing — AutoCare' };
export const dynamic = 'force-dynamic';

/**
 * Pagsasara ng araw — the day's money, to count the drawer against.
 *
 * Everything received on one shop day, whenever the job was done: in all, by
 * method (the Cash line is what should be in the drawer), by who took it, and
 * each payment in the order it came in. It prints on one sheet, in black, so
 * it can be kept with the day's cash.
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
  const [t, tj, tp, locale, shop] = await Promise.all([
    getTranslations('closing'),
    getTranslations('job'),
    getTranslations('payments'),
    getLocale(),
    getShopInfo(),
  ]);
  const tag = intlTagFor(locale);
  const peso = (v: number) => formatPeso(v, tag);
  const signed = (v: number) => (v < 0 ? `−${peso(-v)}` : peso(v));

  const today = shopToday();
  // Anything that is not a real day up to today falls back to today.
  const day = params.date && isYmd(params.date) && params.date <= today ? params.date : today;
  const closing = await dayClosing(prisma, day);
  const { summary } = closing;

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
          details={[{ label: t('cashInDrawer'), value: signed(summary.cash) }]}
        />
        {/* The meter is a dark panel; on paper the same two figures are plain. */}
        <dl className="print-only space-y-1 text-lg">
          <div className="flex justify-between gap-4 font-bold">
            <dt>{t('total')}</dt>
            <dd className="num">{signed(summary.total)}</dd>
          </div>
        </dl>

        {summary.count === 0 ? (
          <EmptyState title={t('empty')} />
        ) : (
          <>
            <Ledger title={t('byMethod')}>
              {METHOD_KEYS.filter((k) => summary.byMethod[k].count > 0).map((key) => (
                <div key={key} data-testid={`method-${key}`}>
                  <LedgerRow
                    label={key === 'CASH' ? t('cashInDrawer') : methodLabel(key)}
                    hint={t('paymentCount', { count: summary.byMethod[key].count })}
                    value={signed(summary.byMethod[key].amount)}
                    emphasis={key === 'CASH'}
                  />
                </div>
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

        <Ledger title={t('workTitle')}>
          <LedgerRow label={t('jobsRecorded')} value={String(closing.jobs.count)} />
          <LedgerRow label={t('billed')} value={peso(closing.jobs.billed)} />
          <LedgerRow
            label={t('newDebt')}
            value={peso(closing.jobs.unpaid)}
            tone={closing.jobs.unpaid > 0 ? 'owed' : 'default'}
          />
          <div data-testid="collected-debt">
            <LedgerRow label={t('collectedDebt')} value={signed(summary.collected)} />
          </div>
        </Ledger>

        {summary.count > 0 ? (
          <section className="space-y-3" aria-labelledby="each-payment">
            <h2 id="each-payment">{t('listTitle')}</h2>
            <ul className="divide-y divide-border rounded-2xl border border-border bg-card shadow-surface">
              {closing.payments.map((p) => (
                <li
                  key={p.id}
                  className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 px-5 py-3"
                >
                  <span className="min-w-0">
                    <span className="block text-lg [overflow-wrap:anywhere]">
                      <span className="num">{formatTime(p.recordedAt, tag)}</span> ·{' '}
                      <Link href={`/jobs/${p.jobId}`} className="underline underline-offset-4">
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
