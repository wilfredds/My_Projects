'use client';

import * as React from 'react';
import { useRouter } from 'next/navigation';
import { useTranslations } from 'next-intl';
import { CalendarRange } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import { addDays, readRange } from '@/lib/reminders';

/**
 * Date-range picker with one-tap presets so no typing is needed.
 *
 * `today` is the shop's day, from the server. Worked out from the phone's own
 * clock, "Ngayong araw" was the wrong day on a phone set to another timezone.
 */
export function ReportRangePicker({
  defaultFrom,
  defaultTo,
  today,
}: {
  defaultFrom: string;
  defaultTo: string;
  today: string;
}) {
  const t = useTranslations('reports');
  const tcom = useTranslations('common');
  const router = useRouter();

  const [from, setFrom] = React.useState(defaultFrom);
  const [to, setTo] = React.useState(defaultTo);

  function go(nextFrom: string, nextTo: string) {
    const range = readRange(nextFrom, nextTo);
    const sp = new URLSearchParams();
    if (range.from) sp.set('from', range.from);
    if (range.to) sp.set('to', range.to);
    router.push(`/reports${sp.size > 0 ? `?${sp.toString()}` : ''}`);
  }

  const presets = [
    { label: t('presetToday'), from: today },
    { label: t('presetWeek'), from: addDays(today, -6) },
    { label: t('presetMonth'), from: `${today.slice(0, 7)}-01` },
    { label: t('presetYear'), from: `${today.slice(0, 4)}-01-01` },
  ];

  return (
    <section className="space-y-5 rounded-2xl border border-border bg-card shadow-surface p-4 sm:p-5">
      <h2 className="text-xl font-bold">{t('dateRange')}</h2>

      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {presets.map((preset) => (
          <Button
            key={preset.label}
            variant="outline"
            size="default"
            onClick={() => go(preset.from, today)}
          >
            <span>{preset.label}</span>
          </Button>
        ))}
      </div>

      <div className="grid gap-5 sm:grid-cols-2">
        <Field label={tcom('from')} htmlFor="report-from">
          <Input
            id="report-from"
            type="date"
            value={from}
            onChange={(e) => setFrom(e.target.value)}
          />
        </Field>
        <Field label={tcom('to')} htmlFor="report-to">
          <Input id="report-to" type="date" value={to} onChange={(e) => setTo(e.target.value)} />
        </Field>
      </div>

      <Button size="default" className="w-full sm:w-auto" onClick={() => go(from, to)}>
        <CalendarRange aria-hidden />
        <span>{tcom('apply')}</span>
      </Button>
    </section>
  );
}
