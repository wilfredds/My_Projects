'use client';

import * as React from 'react';
import { useTranslations, useLocale } from 'next-intl';
import { Check, Plus, Trash2, Wrench, Package } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input, MoneyInput } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import { QuantityStepper } from '@/components/ui/quantity-stepper';
import { EmptyState } from '@/components/ui/misc';
import { cn } from '@/lib/utils';
import { formatPeso, computeLineTotal } from '@/lib/calc';
import { intlTagFor } from '@/i18n/locales';
import { nextKey, type DraftPart, type DraftService, type ServiceOption } from './wizard-types';

/* ------------------------------------------------------------------ step 3 */

/** The message for a field with a problem, by the field's id. */
export type ErrorFor = (field: string) => string | undefined;

const noErrors: ErrorFor = () => undefined;

/**
 * Services done. The catalog is shown as big tap-to-add tiles; tapping a tile
 * adds it at its default price, tapping it again removes it. Prices stay
 * editable per job without touching the catalog.
 *
 * A service that is not in the catalog is typed straight into the list below,
 * like a part is. (It used to be typed in a separate box with its own "Add"
 * button, and was lost without a word if Next was pressed instead.)
 */
export function ServicesStep({
  catalog,
  services,
  onChange,
  errorFor = noErrors,
}: {
  catalog: ServiceOption[];
  services: DraftService[];
  onChange: (services: DraftService[]) => void;
  errorFor?: ErrorFor;
}) {
  const t = useTranslations('wizard');
  const tcom = useTranslations('common');
  const tag = intlTagFor(useLocale());

  // The row just added, so that its name field is ready to type in.
  const [justAdded, setJustAdded] = React.useState<string | null>(null);

  const chosenCatalogIds = new Set(services.map((s) => s.serviceId).filter(Boolean));

  function toggleCatalog(service: ServiceOption) {
    if (chosenCatalogIds.has(service.id)) {
      onChange(services.filter((s) => s.serviceId !== service.id));
    } else {
      onChange([
        ...services,
        {
          key: nextKey('svc'),
          serviceId: service.id,
          serviceName: service.name,
          price: service.defaultPrice.toFixed(2),
        },
      ]);
    }
  }

  function update(key: string, patch: Partial<DraftService>) {
    onChange(services.map((s) => (s.key === key ? { ...s, ...patch } : s)));
  }

  function addTyped() {
    const key = nextKey('svc');
    setJustAdded(key);
    onChange([...services, { key, serviceId: null, serviceName: '', price: '' }]);
  }

  return (
    <div className="space-y-8">
      <div className="space-y-2">
        <h2 className="text-xl font-bold">{t('servicesQuestion')}</h2>
        <p className="text-lg text-muted-foreground">{t('servicesHint')}</p>
      </div>

      <div className="grid gap-3 sm:grid-cols-2">
        {catalog.map((service) => {
          const active = chosenCatalogIds.has(service.id);
          return (
            <button
              key={service.id}
              type="button"
              onClick={() => toggleCatalog(service)}
              aria-pressed={active}
              className={cn(
                'flex min-h-[5.5rem] items-center gap-4 rounded-2xl border-2 px-5 py-4 text-left',
                'focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-ring',
                active ? 'border-primary bg-primary-tint' : 'border-border bg-card hover:border-input',
              )}
            >
              <span
                className={cn(
                  'flex size-12 shrink-0 items-center justify-center rounded-full border-2',
                  active
                    ? 'border-primary bg-primary text-primary-foreground'
                    : 'border-transparent bg-muted text-muted-foreground',
                )}
                aria-hidden
              >
                {active ? <Check className="size-7" strokeWidth={3} /> : <Wrench className="size-6" />}
              </span>
              <span className="min-w-0 flex-1">
                <span className="block text-lg font-semibold leading-snug [overflow-wrap:anywhere]">
                  {service.name}
                </span>
                <span className="num block text-xl font-semibold text-muted-foreground">
                  {formatPeso(service.defaultPrice, tag)}
                </span>
              </span>
            </button>
          );
        })}
      </div>

      <div className="space-y-3">
        <h3>{t('servicesAdded')}</h3>
        {services.length === 0 ? (
          <EmptyState title={t('servicesNone')} />
        ) : (
          <ul className="divide-y divide-border rounded-2xl border border-border bg-card shadow-surface">
            {services.map((service) => {
              const nameError = errorFor(`${service.key}-name`);
              const priceError = errorFor(`${service.key}-price`);
              return (
                <li key={service.key} className="space-y-3 p-4 sm:px-5">
                  {service.serviceId ? (
                    <p className="text-lg font-semibold [overflow-wrap:anywhere]">
                      {service.serviceName}
                    </p>
                  ) : (
                    <Field
                      label={t('servicesCustomName')}
                      htmlFor={`${service.key}-name`}
                      error={nameError}
                    >
                      <Input
                        id={`${service.key}-name`}
                        value={service.serviceName}
                        onChange={(e) => update(service.key, { serviceName: e.target.value })}
                        maxLength={120}
                        autoFocus={service.key === justAdded}
                        aria-invalid={nameError ? true : undefined}
                      />
                    </Field>
                  )}
                  <div className="flex flex-wrap items-end gap-3">
                    <div className="min-w-40 flex-1 sm:max-w-56">
                      <MoneyInput
                        id={`${service.key}-price`}
                        aria-label={`${service.serviceName || t('servicesCustomName')} — ${t('servicesCustomPrice')}`}
                        value={service.price}
                        onChange={(e) => update(service.key, { price: e.target.value })}
                        placeholder="0.00"
                        aria-invalid={priceError ? true : undefined}
                        aria-describedby={priceError ? `${service.key}-price-error` : undefined}
                      />
                    </div>
                    <Button
                      variant="outline"
                      size="compact"
                      onClick={() => onChange(services.filter((s) => s.key !== service.key))}
                      aria-label={
                        service.serviceName
                          ? `${tcom('delete')} — ${service.serviceName}`
                          : tcom('delete')
                      }
                    >
                      <Trash2 aria-hidden />
                      <span>{tcom('delete')}</span>
                    </Button>
                  </div>
                  {priceError ? (
                    <p
                      id={`${service.key}-price-error`}
                      role="alert"
                      className="text-base font-medium text-destructive"
                    >
                      {priceError}
                    </p>
                  ) : null}
                </li>
              );
            })}
          </ul>
        )}
      </div>

      <Button variant="secondary" size="lg" className="w-full" onClick={addTyped}>
        <Plus aria-hidden />
        <span>{t('servicesCustom')}</span>
      </Button>
    </div>
  );
}

/* ------------------------------------------------------------------ step 4 */

/** Spare parts. Optional — the whole step can be skipped with Next. */
export function PartsStep({
  parts,
  onChange,
  errorFor = noErrors,
}: {
  parts: DraftPart[];
  onChange: (parts: DraftPart[]) => void;
  errorFor?: ErrorFor;
}) {
  const t = useTranslations('wizard');
  const tcom = useTranslations('common');
  const tag = intlTagFor(useLocale());

  function update(key: string, patch: Partial<DraftPart>) {
    onChange(parts.map((p) => (p.key === key ? { ...p, ...patch } : p)));
  }

  return (
    <div className="space-y-8">
      <div className="space-y-2">
        <h2 className="text-xl font-bold">{t('partsQuestion')}</h2>
        <p className="text-lg text-muted-foreground">{t('partsHint')}</p>
      </div>

      {parts.length === 0 ? (
        <EmptyState
          title={t('partsNone')}
          icon={<Package className="size-12" aria-hidden />}
        />
      ) : (
        <ul className="space-y-5">
          {parts.map((part, index) => (
            <li key={part.key} className="space-y-5 rounded-2xl border border-border bg-card shadow-surface p-5">
              <Field
                label={t('partsName')}
                htmlFor={`${part.key}-name`}
                error={errorFor(`${part.key}-name`)}
              >
                <Input
                  id={`${part.key}-name`}
                  value={part.partName}
                  onChange={(e) => update(part.key, { partName: e.target.value })}
                  maxLength={120}
                  autoFocus={index === parts.length - 1 && part.partName === ''}
                  aria-invalid={errorFor(`${part.key}-name`) ? true : undefined}
                />
              </Field>

              <div className="grid gap-5 sm:grid-cols-2">
                <Field
                  label={t('partsQty')}
                  htmlFor={`${part.key}-qty`}
                  error={errorFor(`${part.key}-qty`)}
                >
                  <QuantityStepper
                    id={`${part.key}-qty`}
                    invalid={Boolean(errorFor(`${part.key}-qty`))}
                    label={t('partsQty')}
                    value={part.quantity}
                    onChange={(quantity) => update(part.key, { quantity })}
                  />
                </Field>
                <Field
                  label={t('partsUnitPrice')}
                  htmlFor={`${part.key}-price`}
                  error={errorFor(`${part.key}-price`)}
                >
                  <MoneyInput
                    id={`${part.key}-price`}
                    value={part.unitPrice}
                    onChange={(e) => update(part.key, { unitPrice: e.target.value })}
                    placeholder="0.00"
                    aria-invalid={errorFor(`${part.key}-price`) ? true : undefined}
                  />
                </Field>
              </div>

              <div className="flex flex-wrap items-center justify-between gap-4 border-t border-border pt-4">
                <p className="text-lg">
                  <span className="text-muted-foreground">{t('partsLineTotal')}: </span>
                  {/* Auto-computed — there is no input for this figure. */}
                  <span className="money text-foreground">
                    {formatPeso(computeLineTotal(part.quantity, part.unitPrice), tag)}
                  </span>
                </p>
                <Button
                  variant="outline"
                  size="compact"
                  onClick={() => onChange(parts.filter((p) => p.key !== part.key))}
                >
                  <Trash2 aria-hidden />
                  <span>{t('partsRemove')}</span>
                </Button>
              </div>
            </li>
          ))}
        </ul>
      )}

      <Button
        variant="secondary"
        size="lg"
        className="w-full"
        onClick={() =>
          onChange([
            ...parts,
            { key: nextKey('part'), partName: '', quantity: '1', unitPrice: '' },
          ])
        }
      >
        <Plus aria-hidden />
        <span>{t('partsAdd')}</span>
      </Button>

      <p className="sr-only">{tcom('optional')}</p>
    </div>
  );
}
