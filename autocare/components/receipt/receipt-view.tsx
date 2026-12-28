import { getTranslations, getLocale } from 'next-intl/server';
import { formatPeso } from '@/lib/calc';
import { intlTagFor } from '@/i18n/locales';
import { formatDate, formatDateTime } from '@/lib/utils';
import { describeVehicle, type SerializedJob } from '@/lib/jobs';
import type { ShopInfo } from '@/lib/settings';
import { ShopLogo } from '@/components/app-shell/shop-logo';

/**
 * The on-screen receipt.
 *
 * The same layout is used for the browser-print fallback: `globals.css` hides
 * every bit of app chrome under `@media print` so Ctrl+P produces the same
 * document as the generated PDF.
 *
 * `alone` is the print page, where the shop's name is the page's own heading.
 * Under a job's page it is one part of a page that already has one.
 */
export async function ReceiptView({
  job,
  shop,
  alone = false,
}: {
  job: SerializedJob;
  shop: ShopInfo;
  alone?: boolean;
}) {
  const [t, tj, locale] = await Promise.all([
    getTranslations('receipt'),
    getTranslations('job'),
    getLocale(),
  ]);
  const tag = intlTagFor(locale);
  const peso = (v: number) => formatPeso(v, tag);
  const km = (v: number) => new Intl.NumberFormat(tag).format(v);
  const servedBy = job.mechanic?.name ?? job.createdBy?.name;
  const ShopName = alone ? 'h1' : 'p';

  return (
    <article className="receipt-sheet mx-auto max-w-3xl rounded-2xl border border-border bg-card shadow-surface p-5 text-lg text-foreground sm:p-8">
      <header className="flex flex-col items-center border-b-4 border-foreground pb-4 text-center">
        {shop.logo ? <ShopLogo name={shop.name} logo={shop.logo} className="mb-2 size-16" /> : null}
        <ShopName className="receipt-shop font-display text-2xl font-bold uppercase tracking-wide">
          {shop.name}
        </ShopName>
        <p className="mt-1 text-base leading-snug">{shop.address}</p>
        {/* On one line where there is room, one under the other on a phone. */}
        <p className="flex flex-wrap justify-center gap-x-5 text-base">
          <span>{shop.phone}</span>
          {shop.email ? <span className="[overflow-wrap:anywhere]">{shop.email}</span> : null}
          {shop.tin ? (
            <span>
              {t('tin')}: <span className="num">{shop.tin}</span>
            </span>
          ) : null}
        </p>
      </header>

      <div className="mt-6 grid gap-4 sm:grid-cols-2">
        <dl className="space-y-1">
          <div className="flex flex-wrap gap-x-2">
            <dt className="font-bold">{t('jobNumber')}</dt>
            <dd className="num">{job.jobNumber}</dd>
          </div>
          <div className="flex flex-wrap gap-x-2">
            <dt className="font-bold">{t('date')}</dt>
            <dd>{formatDate(job.date, tag)}</dd>
          </div>
          {job.odometerKm !== null ? (
            <div className="flex flex-wrap gap-x-2">
              <dt className="font-bold">{t('odometer')}</dt>
              <dd className="num">{km(job.odometerKm)} km</dd>
            </div>
          ) : null}
        </dl>
        <dl className="space-y-1 sm:text-right">
          <div className="flex flex-wrap gap-x-2 sm:justify-end">
            <dt className="font-bold">{t('customer')}</dt>
            <dd className="[overflow-wrap:anywhere]">
              {job.customer.fullName}
              {job.customer.phone ? (
                <span className="block text-base">{job.customer.phone}</span>
              ) : null}
            </dd>
          </div>
          <div className="flex flex-wrap gap-x-2 sm:justify-end">
            <dt className="font-bold">{t('vehicle')}</dt>
            <dd>{describeVehicle(job.vehicle)}</dd>
          </div>
        </dl>
      </div>

      {job.services.length > 0 ? (
        <section className="mt-6">
          <h2 className="border-b-2 border-foreground pb-1 text-lg font-bold uppercase tracking-wide">
            {t('servicesDone')}
          </h2>
          <ul>
            {job.services.map((service) => (
              <li
                key={service.id}
                className="flex items-baseline justify-between gap-4 border-b border-border py-2"
              >
                <span className="min-w-0 [overflow-wrap:anywhere]">{service.serviceName}</span>
                <span className="num">{peso(service.price)}</span>
              </li>
            ))}
          </ul>
        </section>
      ) : null}

      {job.parts.length > 0 ? (
        <section className="mt-6">
          <h2 className="border-b-2 border-foreground pb-1 text-lg font-bold uppercase tracking-wide">
            {t('spareParts')}
          </h2>
          {/* On a phone, two lines per part rather than a four-column table, so
              nothing scrolls sideways: the name, then "2 × ₱350.00" and the
              line amount. On a wider screen and on paper, all on one line. */}
          <ul>
            {job.parts.map((part) => (
              <li
                key={part.id}
                className="flex flex-wrap items-baseline justify-between gap-x-4 border-b border-border py-2 sm:flex-nowrap print:flex-nowrap"
              >
                <span className="min-w-0 basis-full [overflow-wrap:anywhere] sm:flex-1 print:flex-1">
                  {part.partName}
                </span>
                <span className="num text-base text-muted-foreground">
                  {part.quantity} × {peso(part.unitPrice)}
                </span>
                <span className="num sm:min-w-28 sm:text-right print:min-w-28 print:text-right">
                  {peso(part.lineTotal)}
                </span>
              </li>
            ))}
          </ul>
        </section>
      ) : null}

      <section className="receipt-totals mt-6 space-y-1.5">
        <Line label={t('labor')} value={peso(job.laborCharge)} />
        <Line label={t('expenses')} value={peso(job.expenses)} />
        <div className="border-t-2 border-foreground pt-1.5">
          <Line label={t('subtotal')} value={peso(job.subtotal)} bold />
        </div>
        {job.discount > 0 ? (
          <Line label={t('discount')} value={`− ${peso(job.discount)}`} />
        ) : null}

        <div className="receipt-total mt-2 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 border-y-4 border-foreground py-3">
          <span className="font-display text-xl font-bold uppercase tracking-wide">{t('total')}</span>
          <span className="grand-total ml-auto font-bold">{peso(job.total)}</span>
        </div>

        <div className="pt-2">
          <Line label={t('amountPaid')} value={peso(job.amountPaid)} bold />
          {/* Paid for more than it cost: nothing is owed, least of all a minus. */}
          {job.balance < 0 ? (
            <Line label={t('overpaid')} value={peso(-job.balance)} bold />
          ) : (
            <Line label={t('balance')} value={peso(job.balance)} bold />
          )}
          {job.paymentMethod ? (
            <Line label={t('paymentMethod')} value={tj(`method_${job.paymentMethod}` as never)} />
          ) : null}
          <Line label={tj('status')} value={tj(`status_${job.status}` as never)} bold />
        </div>
      </section>

      {/* Like the change-oil sticker on a windshield: when to come back. */}
      {job.nextVisitOn || job.nextVisitKm ? (
        <section
          className="next-visit mt-6 rounded-xl border-2 border-dashed border-foreground px-4 py-3 text-center"
          aria-label={t('nextVisit')}
        >
          <h2 className="text-base font-bold uppercase tracking-wide">{t('nextVisit')}</h2>
          <p className="text-xl font-bold">
            {job.nextVisitOn
              ? formatDate(`${job.nextVisitOn}T00:00:00`, tag)
              : t('nextVisitAtKm', { km: km(job.nextVisitKm!) })}
          </p>
          {job.nextVisitOn && job.nextVisitKm ? (
            <p className="text-base">{t('nextVisitKm', { km: km(job.nextVisitKm) })}</p>
          ) : null}
        </section>
      ) : null}

      {job.notes ? (
        <section className="mt-6 border-t border-border pt-3">
          <h2 className="text-base font-bold">{t('notes')}</h2>
          <p className="whitespace-pre-wrap text-base">{job.notes}</p>
        </section>
      ) : null}

      <footer className="mt-8 space-y-1 border-t-2 border-foreground pt-4 text-center">
        <p className="text-lg font-bold">{shop.footer || t('thankYou')}</p>
        <p className="flex flex-wrap justify-center gap-x-5 text-base">
          {servedBy ? (
            <span>
              {t('servedBy')}: {servedBy}
            </span>
          ) : null}
          <span>
            {t('printedOn')}: {formatDateTime(new Date(), tag)}
          </span>
        </p>
        {/* This app is not a BIR-registered receipting system, so the printout
            must not pass for an official receipt. */}
        <p className="pt-2 text-base italic text-muted-foreground">{t('notOfficial')}</p>
      </footer>
    </article>
  );
}

function Line({ label, value, bold }: { label: string; value: string; bold?: boolean }) {
  return (
    <div className="flex items-baseline justify-between gap-4">
      <span className={bold ? 'font-bold' : ''}>{label}</span>
      <span className={`num ${bold ? 'font-bold' : ''}`}>{value}</span>
    </div>
  );
}
