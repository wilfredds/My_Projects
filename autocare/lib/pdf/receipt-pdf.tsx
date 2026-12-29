import React from 'react';
import { Document, Page, Text, View, Image, StyleSheet } from '@react-pdf/renderer';
import { formatPeso } from '@/lib/calc';
import { formatDate } from '@/lib/utils';
import { describeVehicle, type SerializedJob } from '@/lib/jobs';
import type { ShopInfo } from '@/lib/settings';

/**
 * The A4 PDF receipt.
 *
 * Built with the standard Helvetica family only, so no font files need to be
 * bundled or fetched at runtime (the Content-Security-Policy forbids remote
 * fonts anyway). Peso amounts are written as "PHP 1,234.00" rather than "₱"
 * because the built-in fonts have no peso glyph — see `peso()` below.
 *
 * An ordinary job — a handful of services and parts — has to fit on one sheet.
 * It used to run over by a single line, so nearly every receipt printed a
 * second page holding only "this is not an official receipt". The spacing here
 * is measured for that (tests/receipt-pdf.test.ts), and what belongs together
 * is never split: the totals, and the closing lines.
 */

const styles = StyleSheet.create({
  page: {
    paddingVertical: 32,
    paddingHorizontal: 40,
    fontSize: 10,
    fontFamily: 'Helvetica',
    color: '#000',
  },

  header: {
    borderBottomWidth: 2,
    borderBottomColor: '#000',
    paddingBottom: 8,
    marginBottom: 10,
    alignItems: 'center',
  },
  logo: { width: 48, height: 48, objectFit: 'contain', marginBottom: 4 },
  shopName: { fontSize: 16, fontFamily: 'Helvetica-Bold', textAlign: 'center', letterSpacing: 0.5 },
  shopLine: { fontSize: 9, textAlign: 'center', marginTop: 2 },

  metaRow: { flexDirection: 'row', justifyContent: 'space-between', marginBottom: 4 },
  metaBlock: { maxWidth: '48%' },
  metaLabel: { fontFamily: 'Helvetica-Bold', fontSize: 9 },
  metaValue: { fontSize: 10, marginBottom: 2 },

  sectionTitle: {
    fontSize: 11,
    fontFamily: 'Helvetica-Bold',
    borderBottomWidth: 1,
    borderBottomColor: '#000',
    paddingBottom: 3,
    marginTop: 8,
    marginBottom: 2,
  },

  row: { flexDirection: 'row', paddingVertical: 3, borderBottomWidth: 0.5, borderBottomColor: '#999' },
  headRow: {
    flexDirection: 'row',
    paddingTop: 2,
    paddingBottom: 3,
    borderBottomWidth: 1,
    borderBottomColor: '#000',
  },
  cellName: { flex: 4 },
  cellQty: { flex: 1, textAlign: 'right' },
  cellPrice: { flex: 2, textAlign: 'right' },
  cellAmount: { flex: 2, textAlign: 'right' },
  bold: { fontFamily: 'Helvetica-Bold' },

  totalsBlock: { marginTop: 8 },
  totalLine: { flexDirection: 'row', justifyContent: 'space-between', paddingVertical: 1.5 },
  subtotalLine: { borderTopWidth: 1, borderTopColor: '#000', paddingTop: 4, marginTop: 2 },
  grandRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    borderTopWidth: 2,
    borderBottomWidth: 2,
    borderColor: '#000',
    paddingVertical: 6,
    marginVertical: 5,
  },
  grandLabel: { fontSize: 14, fontFamily: 'Helvetica-Bold' },
  grandValue: { fontSize: 16, fontFamily: 'Helvetica-Bold' },

  notes: { marginTop: 10, borderTopWidth: 0.5, borderTopColor: '#666', paddingTop: 5 },

  nextVisit: {
    marginTop: 10,
    borderWidth: 1.5,
    borderStyle: 'dashed',
    borderColor: '#000',
    borderRadius: 6,
    paddingVertical: 6,
    paddingHorizontal: 10,
    alignItems: 'center',
  },
  nextVisitTitle: { fontSize: 9, fontFamily: 'Helvetica-Bold', letterSpacing: 0.5 },
  nextVisitDate: { fontSize: 13, fontFamily: 'Helvetica-Bold', marginTop: 3 },

  footer: {
    marginTop: 12,
    borderTopWidth: 1,
    borderTopColor: '#000',
    paddingTop: 8,
    textAlign: 'center',
  },
  thanks: { fontSize: 11, fontFamily: 'Helvetica-Bold' },
  footerLine: { fontSize: 9, marginTop: 2 },
  notOfficial: { fontSize: 8, marginTop: 5, fontFamily: 'Helvetica-Oblique', color: '#444' },
});

/** Message keys the PDF needs, resolved by the caller so the PDF is translated. */
export interface ReceiptLabels {
  jobNumber: string;
  date: string;
  customer: string;
  vehicle: string;
  servicesDone: string;
  spareParts: string;
  item: string;
  qty: string;
  unitPrice: string;
  amount: string;
  labor: string;
  expenses: string;
  subtotal: string;
  discount: string;
  total: string;
  amountPaid: string;
  balance: string;
  /** Instead of the balance, on a job paid for more than it cost. */
  overpaid: string;
  paymentMethod: string;
  paymentMethodValue: string;
  status: string;
  statusValue: string;
  notes: string;
  thankYou: string;
  servedBy: string;
  tin: string;
  notOfficial: string;
  odometer: string;
  nextVisit: string;
  /** The km part of the next visit, already worded ("o sa 50,210 km, …"). */
  nextVisitKm: string;
}

/**
 * Helvetica has no ₱ glyph, so the currency is spelled out. Falling back to the
 * symbol here would render a blank box in every PDF reader.
 */
function peso(value: number, tag: string): string {
  return formatPeso(value, tag).replace(/^(₱|PHP\s?)/, 'PHP ');
}

export function ReceiptPdf({
  job,
  shop,
  labels,
  intlTag,
}: {
  job: SerializedJob;
  shop: ShopInfo;
  labels: ReceiptLabels;
  intlTag: string;
}) {
  const money = (v: number) => peso(v, intlTag);

  return (
    <Document
      title={`${job.jobNumber} — ${shop.name}`}
      author={shop.name}
      subject={labels.total}
    >
      <Page size="A4" style={styles.page}>
        <View style={styles.header}>
          {/* A PNG data URL, checked on upload (lib/logo.ts). */}
          {/* react-pdf's Image is not an HTML <img>; it has no alt attribute. */}
          {/* eslint-disable-next-line jsx-a11y/alt-text */}
          {shop.logo ? <Image src={shop.logo} style={styles.logo} /> : null}
          <Text style={styles.shopName}>{shop.name.toUpperCase()}</Text>
          <Text style={styles.shopLine}>{shop.address}</Text>
          <Text style={styles.shopLine}>
            {[shop.phone, shop.email, shop.tin ? `${labels.tin}: ${shop.tin}` : null]
              .filter(Boolean)
              .join('  ·  ')}
          </Text>
        </View>

        <View style={styles.metaRow}>
          <View style={styles.metaBlock}>
            <Text style={styles.metaLabel}>{labels.jobNumber}</Text>
            <Text style={styles.metaValue}>{job.jobNumber}</Text>
            <Text style={styles.metaLabel}>{labels.date}</Text>
            <Text style={styles.metaValue}>{formatDate(job.date, intlTag)}</Text>
            {job.odometerKm !== null ? (
              <>
                <Text style={styles.metaLabel}>{labels.odometer}</Text>
                <Text style={styles.metaValue}>
                  {new Intl.NumberFormat(intlTag).format(job.odometerKm)} km
                </Text>
              </>
            ) : null}
          </View>
          <View style={styles.metaBlock}>
            <Text style={styles.metaLabel}>{labels.customer}</Text>
            <Text style={styles.metaValue}>{job.customer.fullName}</Text>
            {job.customer.phone ? (
              <Text style={styles.metaValue}>{job.customer.phone}</Text>
            ) : null}
            <Text style={styles.metaLabel}>{labels.vehicle}</Text>
            <Text style={styles.metaValue}>{describeVehicle(job.vehicle)}</Text>
          </View>
        </View>

        {job.services.length > 0 ? (
          <View>
            <Text style={styles.sectionTitle}>{labels.servicesDone}</Text>
            {job.services.map((service) => (
              <View key={service.id} style={styles.row} wrap={false}>
                <Text style={styles.cellName}>{service.serviceName}</Text>
                <Text style={styles.cellAmount}>{money(service.price)}</Text>
              </View>
            ))}
          </View>
        ) : null}

        {job.parts.length > 0 ? (
          <View>
            <Text style={styles.sectionTitle}>{labels.spareParts}</Text>
            <View style={styles.headRow}>
              <Text style={[styles.cellName, styles.bold]}>{labels.item}</Text>
              <Text style={[styles.cellQty, styles.bold]}>{labels.qty}</Text>
              <Text style={[styles.cellPrice, styles.bold]}>{labels.unitPrice}</Text>
              <Text style={[styles.cellAmount, styles.bold]}>{labels.amount}</Text>
            </View>
            {job.parts.map((part) => (
              <View key={part.id} style={styles.row} wrap={false}>
                <Text style={styles.cellName}>{part.partName}</Text>
                <Text style={styles.cellQty}>{part.quantity}</Text>
                <Text style={styles.cellPrice}>{money(part.unitPrice)}</Text>
                <Text style={styles.cellAmount}>{money(part.lineTotal)}</Text>
              </View>
            ))}
          </View>
        ) : null}

        <View style={styles.totalsBlock} wrap={false}>
          <View style={styles.totalLine}>
            <Text>{labels.labor}</Text>
            <Text>{money(job.laborCharge)}</Text>
          </View>
          <View style={styles.totalLine}>
            <Text>{labels.expenses}</Text>
            <Text>{money(job.expenses)}</Text>
          </View>

          <View style={[styles.totalLine, styles.subtotalLine]}>
            <Text style={styles.bold}>{labels.subtotal}</Text>
            <Text style={styles.bold}>{money(job.subtotal)}</Text>
          </View>

          {job.discount > 0 ? (
            <View style={styles.totalLine}>
              <Text>{labels.discount}</Text>
              <Text>- {money(job.discount)}</Text>
            </View>
          ) : null}

          <View style={styles.grandRow}>
            <Text style={styles.grandLabel}>{labels.total.toUpperCase()}</Text>
            <Text style={styles.grandValue}>{money(job.total)}</Text>
          </View>

          <View style={styles.totalLine}>
            <Text style={styles.bold}>{labels.amountPaid}</Text>
            <Text style={styles.bold}>{money(job.amountPaid)}</Text>
          </View>
          <View style={styles.totalLine}>
            <Text style={styles.bold}>{job.balance < 0 ? labels.overpaid : labels.balance}</Text>
            <Text style={styles.bold}>{money(Math.abs(job.balance))}</Text>
          </View>
          {job.paymentMethod ? (
            <View style={styles.totalLine}>
              <Text>{labels.paymentMethod}</Text>
              <Text>{labels.paymentMethodValue}</Text>
            </View>
          ) : null}
          <View style={styles.totalLine}>
            <Text>{labels.status}</Text>
            <Text style={styles.bold}>{labels.statusValue}</Text>
          </View>
        </View>

        {job.nextVisitOn || job.nextVisitKm ? (
          <View style={styles.nextVisit} wrap={false}>
            <Text style={styles.nextVisitTitle}>{labels.nextVisit.toUpperCase()}</Text>
            {job.nextVisitOn ? (
              <Text style={styles.nextVisitDate}>
                {formatDate(`${job.nextVisitOn}T00:00:00`, intlTag)}
              </Text>
            ) : null}
            {labels.nextVisitKm ? (
              <Text style={job.nextVisitOn ? styles.footerLine : styles.nextVisitDate}>
                {labels.nextVisitKm}
              </Text>
            ) : null}
          </View>
        ) : null}

        {job.notes ? (
          <View style={styles.notes}>
            <Text style={styles.bold}>{labels.notes}</Text>
            <Text>{job.notes}</Text>
          </View>
        ) : null}

        <View style={styles.footer} wrap={false}>
          <Text style={styles.thanks}>{shop.footer || labels.thankYou}</Text>
          {job.mechanic || job.createdBy ? (
            <Text style={styles.footerLine}>
              {labels.servedBy}: {job.mechanic?.name ?? job.createdBy?.name}
            </Text>
          ) : null}
          <Text style={styles.notOfficial}>{labels.notOfficial}</Text>
        </View>
      </Page>
    </Document>
  );
}
