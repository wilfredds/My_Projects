import Link from 'next/link';
import { Check, ChevronDown, ChevronLeft, ChevronRight } from 'lucide-react';
import { getTranslations, getLocale } from 'next-intl/server';
import type { Prisma } from '@prisma/client';
import { prisma } from '@/lib/prisma';
import { requirePageAdmin } from '@/lib/session';
import { intlTagFor } from '@/i18n/locales';
import { formatPeso } from '@/lib/calc';
import { cn, formatDate, formatTime } from '@/lib/utils';
import { shopToday } from '@/lib/reminders';
import { shopDayOf } from '@/lib/payments';
import { AUDIT_ACTIONS } from '@/lib/audit';
import { auditDetails } from '@/lib/audit-details';
import { Button } from '@/components/ui/button';
import { EmptyState } from '@/components/ui/misc';
import { RowList } from '@/components/ui/card';
import { PageHeader } from '@/components/ui/page-header';

export const metadata = { title: 'Activity Log — AutoCare' };
export const dynamic = 'force-dynamic';

const PAGE_SIZE = 50;

/** A failed login names the account that was tried, not who tried it. */
const aboutAccount = (action: string) => action === 'LOGIN_FAILED' || action === 'ACCOUNT_LOCKED';

/**
 * Talaan ng Ginawa — who did what, and when, newest first. Owner only.
 *
 * Read like a logbook: a heading for each day, then what was done, to which job
 * or account, for how much, and by whom (lib/audit-details.ts puts the stored
 * codes in words).
 */
export default async function AuditPage({
  searchParams,
}: {
  searchParams: Promise<{ action?: string; page?: string }>;
}) {
  await requirePageAdmin();
  const params = await searchParams;
  const [t, tcom, tclosing, say, locale] = await Promise.all([
    getTranslations('audit'),
    getTranslations('common'),
    getTranslations('closing'),
    getTranslations(),
    getLocale(),
  ]);
  const tag = intlTagFor(locale);
  const dayLabel = (ymd: string) => formatDate(`${ymd}T00:00:00`, tag);

  const action =
    params.action && (AUDIT_ACTIONS as readonly string[]).includes(params.action)
      ? params.action
      : undefined;
  const page = Math.max(1, Number(params.page) || 1);

  const where: Prisma.AuditLogWhereInput = action ? { action } : {};

  const [total, entries] = await Promise.all([
    prisma.auditLog.count({ where }),
    prisma.auditLog.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      skip: (page - 1) * PAGE_SIZE,
      take: PAGE_SIZE,
      include: { user: { select: { name: true, username: true } } },
    }),
  ]);

  const pageCount = Math.max(1, Math.ceil(total / PAGE_SIZE));

  // The jobs and customers that can still be opened: a job number alone says
  // little, so whose job it was is shown beside it.
  const idsOf = (entity: string) =>
    entries.flatMap((e) => (e.entity === entity && e.entityId ? [e.entityId] : []));
  const [jobs, customers] = await Promise.all([
    prisma.job.findMany({
      where: { id: { in: idsOf('Job') } },
      select: {
        id: true,
        deletedAt: true,
        customer: { select: { fullName: true } },
        vehicle: { select: { plateNumber: true } },
      },
    }),
    prisma.customer.findMany({ where: { id: { in: idsOf('Customer') } }, select: { id: true } }),
  ]);
  const jobById = new Map(jobs.map((job) => [job.id, job]));
  const customerIds = new Set(customers.map((customer) => customer.id));

  const today = shopToday();
  const rows = entries.map((entry) => {
    const day = shopDayOf(entry.createdAt);
    const { subject, customer, facts } = auditDetails(
      { action: entry.action, metadata: entry.metadata, day },
      say,
      { money: (amount) => formatPeso(amount, tag), date: dayLabel },
    );
    const job = entry.entity === 'Job' && entry.entityId ? jobById.get(entry.entityId) : undefined;
    const href =
      job && !job.deletedAt
        ? `/jobs/${job.id}`
        : entry.entity === 'Customer' && entry.entityId && customerIds.has(entry.entityId)
          ? `/customers/${entry.entityId}`
          : null;
    const own = entry.user ? `@${entry.user.username}` : null;
    return {
      ...entry,
      day,
      href,
      // "Pinalitan ang sariling password" by @jun is about @jun already.
      subject: subject === own ? null : subject,
      whose: job ? [job.customer.fullName, job.vehicle?.plateNumber].filter(Boolean).join(' · ') : customer,
      facts,
    };
  });
  const days = [...new Set(rows.map((row) => row.day))];

  /** Known actions get a translated label; anything else falls back to its code. */
  const describe = (value: string) => {
    const key = `action_${value}`;
    const label = t.has(key as never) ? t(key as never) : value;
    return label;
  };

  return (
    <div className="space-y-6">
      <PageHeader title={t('title')} description={t('subtitle')} />

      {/* The list of action types is long, so it folds away; it opens by
          itself when a filter is in use so the current choice stays visible. */}
      <details className="group rounded-2xl border border-border bg-card shadow-surface" open={action ? true : undefined}>
        <summary className="flex min-h-tap cursor-pointer list-none items-center justify-between gap-3 rounded-2xl px-5 py-3 text-lg font-semibold hover:bg-accent focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-ring [&::-webkit-details-marker]:hidden">
          <span>
            {t('filterAction')}:{' '}
            <span className="font-normal text-muted-foreground">
              {action ? describe(action) : tcom('all')}
            </span>
          </span>
          <ChevronDown
            aria-hidden
            className="size-6 shrink-0 text-muted-foreground transition-transform group-open:rotate-180"
          />
        </summary>
        <div className="flex flex-wrap gap-2 border-t border-border p-4">
          <FilterChip href="/audit" active={!action}>
            {tcom('all')}
          </FilterChip>
          {AUDIT_ACTIONS.map((value) => (
            <FilterChip key={value} href={`/audit?action=${value}`} active={action === value}>
              {describe(value)}
            </FilterChip>
          ))}
        </div>
      </details>

      {entries.length === 0 ? (
        <EmptyState title={t('empty')} />
      ) : (
        days.map((day) => (
          <section key={day} className="space-y-3" aria-labelledby={`day-${day}`}>
            <h2 id={`day-${day}`} className="flex flex-wrap items-baseline gap-x-3">
              {day === today ? (
                <>
                  <span>{tclosing('today')}</span>{' '}
                  <span className="text-lg font-normal text-muted-foreground">{dayLabel(day)}</span>
                </>
              ) : (
                dayLabel(day)
              )}
            </h2>
            <RowList>
              {rows
                .filter((row) => row.day === day)
                .map((row) => (
                  <li
                    key={row.id}
                    className={cn('relative px-5 py-4 sm:px-6', row.href && 'hover:bg-accent')}
                  >
                    <div className="flex items-baseline justify-between gap-x-4">
                      <p className="min-w-0 text-lg font-semibold">{describe(row.action)}</p>
                      <p className="num shrink-0 text-lg">{formatTime(row.createdAt, tag)}</p>
                    </div>
                    {row.subject || row.whose ? (
                      <p className="text-lg [overflow-wrap:anywhere]">
                        {row.href ? (
                          <Link
                            href={row.href}
                            className="font-semibold underline underline-offset-4 after:absolute after:inset-0 after:content-[''] focus-visible:outline-none focus-visible:after:ring-4 focus-visible:after:ring-inset focus-visible:after:ring-ring"
                          >
                            {row.subject ?? row.whose}
                          </Link>
                        ) : (
                          <span className="font-semibold">{row.subject ?? row.whose}</span>
                        )}
                        {row.subject && row.whose ? ` · ${row.whose}` : null}
                      </p>
                    ) : null}
                    {row.facts.length > 0 ? (
                      <p className="text-lg [overflow-wrap:anywhere]">{row.facts.join(' · ')}</p>
                    ) : null}
                    <p className="text-base text-muted-foreground [overflow-wrap:anywhere]">
                      {[
                        row.user
                          ? `${aboutAccount(row.action) ? t('account') : t('who')}: ${row.user.name} (@${row.user.username})`
                          : null,
                        row.ipAddress ? `${t('ipAddress')}: ${row.ipAddress}` : null,
                      ]
                        .filter(Boolean)
                        .join(' · ')}
                    </p>
                  </li>
                ))}
            </RowList>
          </section>
        ))
      )}

      {pageCount > 1 ? (
        <nav className="flex flex-wrap items-center justify-between gap-3" aria-label={tcom('pages')}>
          {page > 1 ? (
            <Button asChild variant="outline" size="compact">
              <Link href={`/audit?${action ? `action=${action}&` : ''}page=${page - 1}`}>
                <ChevronLeft aria-hidden />
                <span>{tcom('previous')}</span>
              </Link>
            </Button>
          ) : (
            <span />
          )}
          <span className="text-lg font-semibold">
            {tcom('pageOf', { current: page, total: pageCount })}
          </span>
          {page < pageCount ? (
            <Button asChild variant="outline" size="compact">
              <Link href={`/audit?${action ? `action=${action}&` : ''}page=${page + 1}`}>
                <span>{tcom('next')}</span>
                <ChevronRight aria-hidden />
              </Link>
            </Button>
          ) : (
            <span />
          )}
        </nav>
      ) : null}
    </div>
  );
}

/** One filter option. The chosen one is marked with an orange edge and a tick. */
function FilterChip({
  href,
  active,
  children,
}: {
  href: string;
  active: boolean;
  children: React.ReactNode;
}) {
  return (
    <Button
      asChild
      variant="outline"
      size="compact"
      className={active ? 'border-primary bg-primary-tint hover:bg-primary-tint' : undefined}
    >
      <Link href={href} aria-current={active ? 'true' : undefined}>
        {active ? <Check aria-hidden strokeWidth={3} className="text-primary-strong" /> : null}
        <span>{children}</span>
      </Link>
    </Button>
  );
}
