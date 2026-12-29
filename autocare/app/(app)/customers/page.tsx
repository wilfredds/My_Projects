import Link from 'next/link';
import { getTranslations } from 'next-intl/server';
import { Search, ChevronRight } from 'lucide-react';
import type { Prisma } from '@prisma/client';
import { findByText } from '@/lib/search-queries';
import { prisma } from '@/lib/prisma';
import { requirePageUser } from '@/lib/session';
import { Input } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import { Button } from '@/components/ui/button';
import { EmptyState } from '@/components/ui/misc';
import { RowList } from '@/components/ui/card';
import { Plate } from '@/components/ui/plate';
import { CustomerFormDialog } from '@/components/forms/customer-form';
import { PageHeader } from '@/components/ui/page-header';

export const metadata = { title: 'Customers — AutoCare' };
export const dynamic = 'force-dynamic';

/** Rows shown at once. More than this is said below the list, never hidden. */
const LISTED = 200;

export default async function CustomersPage({
  searchParams,
}: {
  searchParams: Promise<{ q?: string }>;
}) {
  await requirePageUser();
  const q = (await searchParams).q?.trim();
  const [t, tcom, td] = await Promise.all([
    getTranslations('customers'),
    getTranslations('common'),
    getTranslations('dashboard'),
  ]);

  // By name, phone, or the plate of one of their cars.
  const found = q ? await findByText(prisma, q) : null;
  const where: Prisma.CustomerWhereInput = found
    ? {
        OR: [
          { id: { in: found.customerIds } },
          { vehicles: { some: { id: { in: found.vehicleIds } } } },
        ],
      }
    : {};

  const [total, customers] = await Promise.all([
    prisma.customer.count({ where }),
    prisma.customer.findMany({
      where,
      orderBy: [{ fullName: 'asc' }, { id: 'asc' }],
      take: LISTED,
      include: {
        _count: { select: { vehicles: true, jobs: true } },
        vehicles: { select: { id: true, plateNumber: true }, take: 3 },
      },
    }),
  ]);

  return (
    <div className="space-y-6">
      <PageHeader
        title={t('title')}
        description={t('subtitle')}
        actions={
          <CustomerFormDialog />
        }
      />

      {/* A plain GET form keeps search working even without JavaScript. */}
      <form className="rounded-2xl border border-border bg-card shadow-surface p-4 sm:p-5">
        <Field label={t('searchPlaceholder')} htmlFor="customer-search">
          <div className="flex flex-col gap-3 sm:flex-row">
            <div className="relative flex-1">
              <Search
                className="pointer-events-none absolute left-4 top-1/2 size-6 -translate-y-1/2 text-muted-foreground"
                aria-hidden
              />
              <Input
                id="customer-search"
                name="q"
                type="search"
                defaultValue={q ?? ''}
                className="pl-14"
              />
            </div>
            <Button type="submit" variant="secondary">
              <Search aria-hidden />
              <span>{tcom('search')}</span>
            </Button>
          </div>
        </Field>
      </form>

      {customers.length === 0 ? (
        <EmptyState title={q ? tcom('noResults') : t('empty')} />
      ) : (
        <RowList>
          {customers.map((customer) => {
            const extra = customer._count.vehicles - customer.vehicles.length;
            return (
              <li key={customer.id}>
                <Link
                  href={`/customers/${customer.id}`}
                  className="flex items-center gap-4 px-5 py-4 hover:bg-accent focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-inset focus-visible:ring-ring sm:px-6"
                >
                  <span className="min-w-0 flex-1">
                    <span className="block text-lg font-semibold leading-snug [overflow-wrap:anywhere]">
                      {customer.fullName}
                    </span>
                    <span className="mt-0.5 block text-base text-muted-foreground">
                      {[customer.phone, td('jobsCount', { count: customer._count.jobs })]
                        .filter(Boolean)
                        .join(' · ')}
                    </span>
                    {customer.vehicles.length > 0 ? (
                      <span className="mt-2 flex flex-wrap items-center gap-2">
                        {customer.vehicles.map((v) => (
                          <Plate key={v.id} className="text-base">
                            {v.plateNumber}
                          </Plate>
                        ))}
                        {extra > 0 ? (
                          <span className="text-base font-semibold text-muted-foreground">+{extra}</span>
                        ) : null}
                      </span>
                    ) : null}
                  </span>
                  <ChevronRight className="size-6 shrink-0 text-muted-foreground" aria-hidden />
                </Link>
              </li>
            );
          })}
        </RowList>
      )}
      {total > customers.length ? (
        <p className="text-lg text-muted-foreground" role="status">
          {tcom('listCut', { shown: customers.length, total })}
        </p>
      ) : null}
    </div>
  );
}
