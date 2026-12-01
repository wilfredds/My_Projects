'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { ArrowLeft, ArrowRight, Printer } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';

/**
 * Which day a page shows: previous / next day, a date field, and optionally a
 * Print button. Hidden on paper (`no-print`). The date field cannot go past
 * today. The day travels in the address as `?date=YYYY-MM-DD` on `basePath`.
 */
export function DayControls({
  basePath,
  day,
  today,
  prevDay,
  nextDay,
  labels,
}: {
  /** The page these controls move, e.g. "/reports/day". */
  basePath: string;
  day: string;
  today: string;
  prevDay: string;
  /** Null when `day` is already today. */
  nextDay: string | null;
  /** Without `print`, there is no Print button. */
  labels: { prev: string; next: string; date: string; print?: string };
}) {
  const router = useRouter();
  return (
    <div className="no-print flex flex-col gap-3 sm:flex-row sm:flex-wrap sm:items-end">
      <div className="flex gap-3">
        <Button asChild variant="outline" className="flex-1 sm:flex-none">
          <Link href={`${basePath}?date=${prevDay}`}>
            <ArrowLeft aria-hidden />
            <span>{labels.prev}</span>
          </Link>
        </Button>
        {nextDay ? (
          <Button asChild variant="outline" className="flex-1 sm:flex-none">
            <Link href={`${basePath}?date=${nextDay}`}>
              <span>{labels.next}</span>
              <ArrowRight aria-hidden />
            </Link>
          </Button>
        ) : null}
      </div>

      <label className="flex flex-col gap-1 sm:w-56">
        <span className="text-base font-semibold">{labels.date}</span>
        <Input
          id="day-date"
          type="date"
          value={day}
          max={today}
          onChange={(e) => {
            const value = e.target.value;
            if (/^\d{4}-\d{2}-\d{2}$/.test(value) && value <= today) {
              router.push(`${basePath}?date=${value}`);
            }
          }}
        />
      </label>

      {labels.print ? (
        <Button className="sm:ml-auto" onClick={() => window.print()}>
          <Printer aria-hidden />
          <span>{labels.print}</span>
        </Button>
      ) : null}
    </div>
  );
}
