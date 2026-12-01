'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { ArrowLeft, ArrowRight, Printer } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';

/**
 * Which day to close, and the Print button. Hidden on paper (`no-print`).
 * The date field cannot go past today: there is nothing to close tomorrow.
 */
export function DayControls({
  day,
  today,
  prevDay,
  nextDay,
  labels,
}: {
  day: string;
  today: string;
  prevDay: string;
  /** Null when `day` is already today. */
  nextDay: string | null;
  labels: { prev: string; next: string; date: string; print: string };
}) {
  const router = useRouter();
  return (
    <div className="no-print flex flex-col gap-3 sm:flex-row sm:flex-wrap sm:items-end">
      <div className="flex gap-3">
        <Button asChild variant="outline" className="flex-1 sm:flex-none">
          <Link href={`/reports/day?date=${prevDay}`}>
            <ArrowLeft aria-hidden />
            <span>{labels.prev}</span>
          </Link>
        </Button>
        {nextDay ? (
          <Button asChild variant="outline" className="flex-1 sm:flex-none">
            <Link href={`/reports/day?date=${nextDay}`}>
              <span>{labels.next}</span>
              <ArrowRight aria-hidden />
            </Link>
          </Button>
        ) : null}
      </div>

      <label className="flex flex-col gap-1 sm:w-56">
        <span className="text-base font-semibold">{labels.date}</span>
        <Input
          id="closing-date"
          type="date"
          value={day}
          max={today}
          onChange={(e) => {
            const value = e.target.value;
            if (/^\d{4}-\d{2}-\d{2}$/.test(value) && value <= today) {
              router.push(`/reports/day?date=${value}`);
            }
          }}
        />
      </label>

      <Button className="sm:ml-auto" onClick={() => window.print()}>
        <Printer aria-hidden />
        <span>{labels.print}</span>
      </Button>
    </div>
  );
}
