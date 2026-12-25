'use client';

import * as React from 'react';
import { useLocale, useTranslations } from 'next-intl';
import {
  Search,
  UserPlus,
  Check,
  Car,
  CircleAlert,
  Pencil,
  ChevronRight,
} from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input, KmInput } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import { EmptyState } from '@/components/ui/misc';
import { Plate } from '@/components/ui/plate';
import { cn } from '@/lib/utils';
import { describeVehicle } from '@/lib/jobs';
import { customerMatches, nameKey, plateKey } from '@/lib/search';
import { intlTagFor } from '@/i18n/locales';
import { parseKm, type CustomerOption, type VehicleOption } from './wizard-types';

/** How many customers are listed at once; more than this and typing is quicker. */
const LISTED = 40;

/* ------------------------------------------------------------------ step 1 */

/**
 * Choose the customer.
 *
 * A returning customer is found by typing a few letters of their name, their
 * plate or their number, and tapping a row — the name is never re-typed. "New
 * Customer" is only for genuinely new people, and asks for one required field
 * (the name). If someone of that name is already there, they are offered.
 */
export function CustomerStep({
  customers,
  selectedId,
  onSelect,
  onClear,
  onCreate,
  creating,
}: {
  customers: CustomerOption[];
  selectedId: string | null;
  onSelect: (customer: CustomerOption) => void;
  /** Deselect the current customer so the search list comes back. */
  onClear: () => void;
  /** Resolves to false when it was not saved, so what was typed is kept. */
  onCreate: (input: { fullName: string; phone: string; address: string }) => Promise<boolean>;
  creating: boolean;
}) {
  const t = useTranslations('wizard');
  const tc = useTranslations('customers');
  const tcom = useTranslations('common');

  const [query, setQuery] = React.useState('');
  const [showNew, setShowNew] = React.useState(false);
  const [fullName, setFullName] = React.useState('');
  const [phone, setPhone] = React.useState('');
  const [address, setAddress] = React.useState('');
  const [nameError, setNameError] = React.useState<string | null>(null);

  const selected = customers.find((c) => c.id === selectedId) ?? null;

  const matches = React.useMemo(
    () => customers.filter((c) => customerMatches(c, query)),
    [customers, query],
  );
  const listed = matches.slice(0, LISTED);

  // Someone of this name is already in the list: most often the same person.
  const known = React.useMemo(() => {
    const typed = nameKey(fullName);
    return typed ? customers.filter((c) => nameKey(c.fullName) === typed).slice(0, 3) : [];
  }, [customers, fullName]);

  if (selected && !showNew) {
    return (
      <div className="space-y-6">
        <h2 className="text-xl font-bold">{t('customerSelected')}</h2>
        <div className="rounded-2xl border-2 border-primary bg-primary-tint p-5 sm:p-6">
          <div className="flex items-start gap-4">
            <span className="flex size-12 shrink-0 items-center justify-center rounded-full bg-primary text-primary-foreground">
              <Check className="size-7" aria-hidden strokeWidth={3} />
            </span>
            <div className="min-w-0">
              <p className="text-2xl font-bold [overflow-wrap:anywhere]">{selected.fullName}</p>
              {selected.phone ? (
                <p className="text-lg text-muted-foreground">{selected.phone}</p>
              ) : null}
            </div>
          </div>
        </div>
        <Button variant="outline" size="lg" onClick={onClear}>
          <Pencil aria-hidden />
          <span>{t('customerChange')}</span>
        </Button>
      </div>
    );
  }

  if (showNew) {
    return (
      <div className="space-y-6">
        <h2 className="text-xl font-bold">{tc('addTitle')}</h2>

        <Field label={tc('fullName')} htmlFor="new-customer-name" error={nameError}>
          <Input
            id="new-customer-name"
            value={fullName}
            onChange={(e) => {
              setFullName(e.target.value);
              setNameError(null);
            }}
            maxLength={120}
            autoFocus
          />
        </Field>

        {known.length > 0 ? (
          <AlreadyThere title={t('customerKnown')}>
            {known.map((customer) => (
              <KnownRow
                key={customer.id}
                action={t('customerUseKnown')}
                onUse={() => {
                  setShowNew(false);
                  onSelect(customer);
                }}
              >
                <span className="block text-lg font-bold [overflow-wrap:anywhere]">
                  {customer.fullName}
                </span>
                {customer.phone ? <span className="block text-base">{customer.phone}</span> : null}
                <PlateList vehicles={customer.vehicles} />
              </KnownRow>
            ))}
          </AlreadyThere>
        ) : null}

        <Field label={tc('phone')} hint={tcom('optional')} htmlFor="new-customer-phone">
          <Input
            id="new-customer-phone"
            maxLength={40}
            inputMode="tel"
            value={phone}
            onChange={(e) => setPhone(e.target.value)}
          />
        </Field>

        <Field label={tc('address')} hint={tcom('optional')} htmlFor="new-customer-address">
          <Input
            id="new-customer-address"
            maxLength={300}
            value={address}
            onChange={(e) => setAddress(e.target.value)}
          />
        </Field>

        <div className="flex flex-col gap-3 sm:flex-row">
          <Button
            size="lg"
            className="flex-1"
            disabled={creating}
            onClick={async () => {
              if (!fullName.trim()) {
                setNameError(tcom('required'));
                return;
              }
              if (!(await onCreate({ fullName: fullName.trim(), phone, address }))) return;
              setShowNew(false);
              setFullName('');
              setPhone('');
              setAddress('');
            }}
          >
            <Check aria-hidden />
            <span>{creating ? tcom('saving') : tcom('save')}</span>
          </Button>
          <Button variant="outline" size="lg" onClick={() => setShowNew(false)} disabled={creating}>
            <span>{tcom('cancel')}</span>
          </Button>
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <h2 className="text-xl font-bold">{t('customerQuestion')}</h2>

      <div className="relative">
        <Search
          className="pointer-events-none absolute left-4 top-1/2 size-6 -translate-y-1/2 text-muted-foreground"
          aria-hidden
        />
        <Input
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          placeholder={t('customerSearch')}
          aria-label={t('customerSearch')}
          className="pl-14"
          autoComplete="off"
        />
      </div>

      <Button variant="secondary" size="lg" className="w-full" onClick={() => setShowNew(true)}>
        <UserPlus aria-hidden />
        <span>{t('customerNew')}</span>
      </Button>

      {listed.length === 0 ? (
        <EmptyState title={t('customerNoResults')} />
      ) : (
        <ul className="divide-y divide-border overflow-hidden rounded-2xl border border-border bg-card shadow-surface">
          {listed.map((customer) => (
            <li key={customer.id}>
              <button
                type="button"
                onClick={() => onSelect(customer)}
                className={cn(
                  'flex min-h-tap w-full items-center gap-4 px-5 py-4 text-left hover:bg-accent',
                  'focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-inset focus-visible:ring-ring',
                )}
              >
                <span className="min-w-0 flex-1">
                  <span className="block text-xl font-semibold leading-snug [overflow-wrap:anywhere]">
                    {customer.fullName}
                  </span>
                  {customer.phone ? (
                    <span className="block text-base text-muted-foreground">{customer.phone}</span>
                  ) : null}
                  <PlateList vehicles={customer.vehicles} />
                </span>
                {/* An arrow, not a tick: nothing is chosen until the row is tapped. */}
                <ChevronRight className="size-7 shrink-0 text-muted-foreground" aria-hidden />
              </button>
            </li>
          ))}
        </ul>
      )}
      {/* Never cut the list short without saying so: a customer who is not
          shown looks like a customer who is not there. */}
      {matches.length > LISTED ? (
        <p className="text-lg text-muted-foreground" role="status">
          {t('customerMore', { shown: LISTED, total: matches.length })}
        </p>
      ) : null}
    </div>
  );
}

/** A customer's plates, the first three of them. */
function PlateList({ vehicles }: { vehicles: VehicleOption[] }) {
  if (vehicles.length === 0) return null;
  return (
    <span className="mt-2 flex flex-wrap gap-2">
      {vehicles.slice(0, 3).map((v) => (
        <Plate key={v.id} className="text-base">
          {v.plateNumber}
        </Plate>
      ))}
      {vehicles.length > 3 ? (
        <span className="self-center text-base font-semibold text-muted-foreground">
          +{vehicles.length - 3}
        </span>
      ) : null}
    </span>
  );
}

/**
 * "Already in your list" — shown while a new customer or car is being typed.
 * It never stops anyone: two people can share a name, and a car can be sold.
 * It only offers the one that is there, before the shop has it twice.
 */
function AlreadyThere({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <div role="status" className="rounded-2xl border-2 border-warning/40 bg-warning-tint p-5">
      <p className="flex items-start gap-3 text-lg font-bold text-warning">
        <CircleAlert aria-hidden className="mt-0.5 size-6 shrink-0" />
        <span>{title}</span>
      </p>
      <ul className="mt-4 space-y-4">{children}</ul>
    </div>
  );
}

function KnownRow({
  action,
  onUse,
  children,
}: {
  action: string;
  onUse: () => void;
  children: React.ReactNode;
}) {
  return (
    <li className="flex flex-wrap items-center gap-x-4 gap-y-3">
      <div className="min-w-0 flex-1 basis-48">{children}</div>
      <Button variant="outline" onClick={onUse}>
        <Check aria-hidden />
        <span>{action}</span>
      </Button>
    </li>
  );
}

/* ------------------------------------------------------------------ step 2 */

/**
 * Choose the vehicle. Only this customer's vehicles are offered, so a plate
 * number is never re-typed for a returning customer.
 *
 * Typing a plate the shop already has says whose it is, with one tap to use
 * that car — and its owner, if the wrong customer had been picked.
 */
export function VehicleStep({
  customerId,
  customers,
  vehicles,
  selectedId,
  onSelect,
  onUseKnown,
  onCreate,
  creating,
  odometer,
  onOdometer,
  odometerError,
}: {
  customerId: string | null;
  /** Everyone, to recognise a plate that is already recorded. */
  customers: CustomerOption[];
  vehicles: VehicleOption[];
  selectedId: string | null;
  onSelect: (vehicleId: string) => void;
  /** Use a car already recorded, along with its owner. */
  onUseKnown: (customer: CustomerOption, vehicle: VehicleOption) => void;
  /** Resolves to false when it was not saved, so what was typed is kept. */
  onCreate: (input: {
    plateNumber: string;
    make: string;
    model: string;
    color: string;
  }) => Promise<boolean>;
  creating: boolean;
  odometer: string;
  onOdometer: (value: string) => void;
  odometerError?: string | null;
}) {
  const t = useTranslations('wizard');
  const tv = useTranslations('vehicles');
  const tcom = useTranslations('common');
  const tag = intlTagFor(useLocale());
  const selected = vehicles.find((v) => v.id === selectedId) ?? null;

  const [showNew, setShowNew] = React.useState(vehicles.length === 0);
  const [plateNumber, setPlateNumber] = React.useState('');
  const [make, setMake] = React.useState('');
  const [model, setModel] = React.useState('');
  const [color, setColor] = React.useState('');
  const [plateError, setPlateError] = React.useState<string | null>(null);

  const known = React.useMemo(() => {
    const typed = plateKey(plateNumber);
    if (!typed) return [];
    return customers
      .flatMap((customer) => customer.vehicles.map((vehicle) => ({ customer, vehicle })))
      .filter(({ vehicle }) => plateKey(vehicle.plateNumber) === typed)
      .slice(0, 3);
  }, [customers, plateNumber]);

  if (showNew) {
    return (
      <div className="space-y-6">
        <h2 className="text-xl font-bold">{tv('addTitle')}</h2>

        <Field label={tv('plateNumber')} htmlFor="new-plate" error={plateError}>
          <Input
            id="new-plate"
            value={plateNumber}
            onChange={(e) => {
              setPlateNumber(e.target.value.toUpperCase());
              setPlateError(null);
            }}
            autoCapitalize="characters"
            autoComplete="off"
            maxLength={24}
            autoFocus
          />
        </Field>

        {known.length > 0 ? (
          <AlreadyThere title={t('plateKnown')}>
            {known.map(({ customer, vehicle }) => (
              <KnownRow
                key={vehicle.id}
                action={
                  customer.id === customerId
                    ? t('plateUseKnown')
                    : t('plateUseOwner', { owner: customer.fullName })
                }
                onUse={() => {
                  setShowNew(false);
                  setPlateNumber('');
                  onUseKnown(customer, vehicle);
                }}
              >
                <Plate className="text-lg">{vehicle.plateNumber}</Plate>
                <span className="mt-2 block text-lg font-bold [overflow-wrap:anywhere]">
                  {customer.fullName}
                </span>
              </KnownRow>
            ))}
          </AlreadyThere>
        ) : null}

        <div className="grid gap-6 sm:grid-cols-2">
          <Field label={tv('make')} hint={tcom('optional')} htmlFor="new-make">
            <Input id="new-make" maxLength={60} value={make} onChange={(e) => setMake(e.target.value)} />
          </Field>
          <Field label={tv('model')} hint={tcom('optional')} htmlFor="new-model">
            <Input id="new-model" maxLength={60} value={model} onChange={(e) => setModel(e.target.value)} />
          </Field>
        </div>

        <Field label={tv('color')} hint={tcom('optional')} htmlFor="new-color">
          <Input id="new-color" maxLength={40} value={color} onChange={(e) => setColor(e.target.value)} />
        </Field>

        <div className="flex flex-col gap-3 sm:flex-row">
          <Button
            size="lg"
            className="flex-1"
            disabled={creating}
            onClick={async () => {
              if (!plateNumber.trim()) {
                setPlateError(tcom('required'));
                return;
              }
              if (!(await onCreate({ plateNumber: plateNumber.trim(), make, model, color }))) return;
              setShowNew(false);
              setPlateNumber('');
              setMake('');
              setModel('');
              setColor('');
            }}
          >
            <Check aria-hidden />
            <span>{creating ? tcom('saving') : tcom('save')}</span>
          </Button>
          {vehicles.length > 0 ? (
            <Button
              variant="outline"
              size="lg"
              onClick={() => setShowNew(false)}
              disabled={creating}
            >
              <span>{tcom('cancel')}</span>
            </Button>
          ) : null}
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <h2 className="text-xl font-bold">{t('vehicleQuestion')}</h2>

      <ul className="space-y-3">
        {vehicles.map((vehicle) => {
          const active = vehicle.id === selectedId;
          const details = describeVehicle(vehicle).replace(`${vehicle.plateNumber} — `, '');
          return (
            <li key={vehicle.id}>
              <button
                type="button"
                onClick={() => onSelect(vehicle.id)}
                aria-pressed={active}
                className={cn(
                  'flex min-h-tap w-full items-center gap-4 rounded-2xl border-2 px-5 py-4 text-left',
                  'focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-ring',
                  active
                    ? 'border-primary bg-primary-tint'
                    : 'border-border bg-card hover:border-input',
                )}
              >
                <span className="min-w-0 flex-1">
                  <Plate className="text-xl">{vehicle.plateNumber}</Plate>
                  <span className="mt-2 block text-lg text-muted-foreground">
                    {details && details !== vehicle.plateNumber ? details : tcom('none')}
                  </span>
                </span>
                <SelectedMark active={active} />
              </button>
            </li>
          );
        })}
      </ul>

      {selected ? (
        <OdometerField
          value={odometer}
          onChange={onOdometer}
          lastKm={selected.lastOdometerKm ?? null}
          tag={tag}
          error={odometerError}
        />
      ) : null}

      <Button variant="secondary" size="lg" className="w-full" onClick={() => setShowNew(true)}>
        <Car aria-hidden />
        <span>{t('vehicleNew')}</span>
      </Button>
    </div>
  );
}

/**
 * The odometer reading, optional. The car's last recorded reading is shown as
 * a hint, and a reading below it gets a gentle warning (not a block — the
 * odometer may have been replaced).
 */
export function OdometerField({
  value,
  onChange,
  lastKm,
  tag,
  error,
}: {
  value: string;
  onChange: (value: string) => void;
  lastKm: number | null;
  tag: string;
  error?: string | null;
}) {
  const t = useTranslations('wizard');
  const fmt = (n: number) => new Intl.NumberFormat(tag).format(n);
  const typed = parseKm(value);
  const lower = typed !== null && lastKm !== null && typed < lastKm;

  return (
    <Field
      label={t('odometerLabel')}
      hint={lastKm !== null ? t('odometerLast', { km: fmt(lastKm) }) : t('odometerHint')}
      htmlFor="odometer"
      error={error}
    >
      <div className="space-y-2">
        <KmInput
          id="odometer"
          value={value}
          onChange={(e) => onChange(e.target.value)}
          placeholder={lastKm !== null ? fmt(lastKm) : '0'}
          aria-describedby={lower ? 'odometer-lower' : undefined}
          aria-invalid={error ? true : undefined}
        />
        {lower ? (
          <p id="odometer-lower" className="text-base font-semibold text-warning">
            {t('odometerLower', { km: fmt(lastKm!) })}
          </p>
        ) : null}
      </div>
    </Field>
  );
}

/**
 * The tick on a chosen option: a solid orange disc with a white check when
 * chosen, an empty ring when not — so "chosen" never depends on colour alone.
 */
export function SelectedMark({ active }: { active: boolean }) {
  return (
    <span
      aria-hidden
      className={cn(
        'flex size-9 shrink-0 items-center justify-center rounded-full border-2',
        active ? 'border-primary bg-primary text-primary-foreground' : 'border-input bg-card',
      )}
    >
      {active ? <Check className="size-6" strokeWidth={3} /> : null}
    </span>
  );
}
