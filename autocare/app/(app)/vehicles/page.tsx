import Link from 'next/link';
import { getTranslations } from 'next-intl/server';
import { Search, Car } from 'lucide-react';
import type { Prisma } from '@prisma/client';
import { findByText } from '@/lib/search-queries';
import { prisma } from '@/lib/prisma';
import { requirePageUser } from '@/lib/session';
import { can } from '@/lib/rbac';
import { describeVehicle } from '@/lib/jobs';
import { Input } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import { Button } from '@/components/ui/button';
import { EmptyState } from '@/components/ui/misc';
import { RowList } from '@/components/ui/card';
import { Plate } from '@/components/ui/plate';
import { VehicleFormDialog } from '@/components/forms/vehicle-form';
import { PageHeader } from '@/components/ui/page-header';

export const metadata = { title: 'Vehicles — AutoCare' };
export const dynamic = 'force-dynamic';

/** Rows shown at once. More than this is said below the list, never hidden. */
const LISTED = 200;

export default async function VehiclesPage({
  searchParams,
}: {
  searchParams: Promise<{ q?: string }>;
}) {
  const user = await requirePageUser();
  const q = (await searchParams).q?.trim();
  const [t, tcom, td] = await Promise.all([
    getTranslations('vehicles'),
    getTranslations('common'),
    getTranslations('dashboard'),
  ]);

  // By plate, however it is spaced, or by the owner's name or phone.
  const found = q ? await findByText(prisma, q) : null;
  const where: Prisma.VehicleWhereInput = found
    ? { OR: [{ id: { in: found.vehicleIds } }, { customerId: { in: found.customerIds } }] }
    : {};

  const [total, vehicles, customers] = await Promise.all([
    prisma.vehicle.count({ where }),
    prisma.vehicle.findMany({
      where,
      orderBy: [{ plateNumber: 'asc' }, { id: 'asc' }],
      take: LISTED,
      include: {
        customer: { select: { id: true, fullName: true } },
        _count: { select: { jobs: true } },
      },
    }),
    prisma.customer.findMany({ orderBy: { fullName: 'asc' }, select: { id: true, fullName: true } }),
  ]);

  return (
    <div className="space-y-6">
      <PageHeader
        title={t('title')}
        description={t('subtitle')}
        actions={
          <VehicleFormDialog customers={customers} />
        }
      />

      <form className="rounded-2xl border border-border bg-card shadow-surface p-4 sm:p-5">
        <Field label={t('searchPlaceholder')} htmlFor="vehicle-search">
          <div className="flex flex-col gap-3 sm:flex-row">
            <div className="relative flex-1">
              <Search
                className="pointer-events-none absolute left-4 top-1/2 size-6 -translate-y-1/2 text-muted-foreground"
                aria-hidden
              />
              <Input
                id="vehicle-search"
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

      {vehicles.length === 0 ? (
        <EmptyState title={q ? tcom('noResults') : t('empty')} icon={<Car className="size-12" />} />
      ) : (
        <RowList>
          {vehicles.map((vehicle) => {
            const details = describeVehicle(vehicle).replace(`${vehicle.plateNumber} — `, '');
            const hasDetails = details && details !== vehicle.plateNumber;
            return (
              <li key={vehicle.id} className="flex flex-wrap items-start justify-between gap-x-4 gap-y-3 px-5 py-4 sm:px-6">
                {/* The whole of this side opens the owner's page. */}
                <Link
                  href={`/customers/${vehicle.customer.id}`}
                  className="group min-w-0 flex-1 basis-56 rounded-lg focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-ring"
                >
                  <Plate>{vehicle.plateNumber}</Plate>
                  <span className="mt-2 block text-lg">
                    {hasDetails ? details : tcom('notSet')}
                  </span>
                  <span className="mt-0.5 block text-base text-muted-foreground">
                    <span className="font-semibold text-primary-strong underline underline-offset-4 group-hover:no-underline">
                      {vehicle.customer.fullName}
                    </span>
                    {' · '}
                    {td('jobsCount', { count: vehicle._count.jobs })}
                  </span>
                </Link>
                <VehicleFormDialog
                  customers={customers}
                  canDelete={can.deleteCustomers(user.role) && vehicle._count.jobs === 0}
                  initial={{
                    id: vehicle.id,
                    customerId: vehicle.customerId,
                    plateNumber: vehicle.plateNumber,
                    make: vehicle.make ?? '',
                    model: vehicle.model ?? '',
                    year: vehicle.year ? String(vehicle.year) : '',
                    color: vehicle.color ?? '',
                  }}
                />
              </li>
            );
          })}
        </RowList>
      )}
      {total > vehicles.length ? (
        <p className="text-lg text-muted-foreground" role="status">
          {tcom('listCut', { shown: vehicles.length, total })}
        </p>
      ) : null}
    </div>
  );
}
