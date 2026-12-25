'use client';

import * as React from 'react';
import { useRouter } from 'next/navigation';
import { useTranslations } from 'next-intl';
import { toast } from 'sonner';
import {
  Banknote,
  Check,
  Cog,
  HandCoins,
  MoreHorizontal,
  PackageOpen,
  Save,
  Smartphone,
  Store,
  Zap,
  type LucideIcon,
} from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input, MoneyInput } from '@/components/ui/input';
import { Field } from '@/components/ui/label';
import { cn } from '@/lib/utils';
import { parseAmount } from '@/lib/calc';
import { callAction } from '@/lib/call-action';
import { newRequestId } from '@/lib/request-id';
import { useFailure } from '@/lib/use-failure';
import { EXPENSE_CATEGORIES, EXPENSE_METHODS, EXPENSE_NOTE_MAX } from '@/lib/expenses';
import { addExpenseAction } from './actions';

type Category = (typeof EXPENSE_CATEGORIES)[number];
type Method = (typeof EXPENSE_METHODS)[number];

const CATEGORY_ICONS: Record<Category, LucideIcon> = {
  PARTS: Cog,
  SUPPLIES: PackageOpen,
  SALARY: HandCoins,
  UTILITIES: Zap,
  RENT: Store,
  OTHER: MoreHorizontal,
};

const METHOD_ICONS: Record<Method, LucideIcon> = {
  CASH: Banknote,
  GCASH: Smartphone,
  OTHER: MoreHorizontal,
};

/**
 * "Magtala ng gastos" — three answers and a save: how much, what for, and
 * where the money came from. The amount is the only thing typed; the rest is
 * one tap each. "Cash sa kaha" is already chosen, because that is what a
 * talyer pays most things with, and it is what the daily closing subtracts.
 *
 * There is no date field: an expense is recorded for the day the page is
 * showing. That is today for everyone; the owner can move the page to an
 * earlier day with the controls above, and the form then says so plainly.
 * Staff record for today only — the server refuses anything else.
 */
export function ExpenseForm({
  day,
  today,
  dayLabel,
}: {
  /** The day the page is showing: the day a new expense is recorded for. */
  day: string;
  today: string;
  /** `day` written out, shown when it is not today. */
  dayLabel: string;
}) {
  const t = useTranslations('expenses');
  const tcom = useTranslations('common');
  const terr = useTranslations('errors');
  const router = useRouter();
  const failure = useFailure();

  const [requestId, setRequestId] = React.useState(newRequestId);
  const [amount, setAmount] = React.useState('');
  const [category, setCategory] = React.useState<Category | null>(null);
  const [method, setMethod] = React.useState<Method>('CASH');
  const [note, setNote] = React.useState('');
  const [errors, setErrors] = React.useState<{ amount?: string; category?: string }>({});
  const [pending, start] = React.useTransition();
  const amountRef = React.useRef<HTMLInputElement>(null);

  function submit(event: React.FormEvent) {
    event.preventDefault();
    const next: typeof errors = {};
    if (!(parseAmount(amount) > 0)) next.amount = terr('invalidNumber');
    if (!category) next.category = terr('requiredField');
    setErrors(next);
    if (Object.keys(next).length > 0 || !category) {
      if (next.amount) amountRef.current?.focus();
      return;
    }

    start(async () => {
      const result = await callAction(() =>
        addExpenseAction({
          amount,
          category,
          method,
          note,
          // Today is left for the server to decide, so a page left open past
          // midnight still records on the real day.
          spentOn: day === today ? null : day,
          requestId,
        }),
      );
      if (!result.ok) {
        // The fields keep what was typed, and the same id: pressing Save again
        // cannot record it twice.
        failure.show(result);
        return;
      }
      toast.dismiss('failure');
      setRequestId(newRequestId());
      toast.success(t('saved'));
      setAmount('');
      setCategory(null);
      setMethod('CASH');
      setNote('');
      setErrors({});
      router.refresh();
    });
  }

  return (
    <form onSubmit={submit} className="space-y-5" aria-labelledby="expense-form-title" noValidate>
      <h2 id="expense-form-title">{t('formTitle')}</h2>

      {day !== today ? (
        <p
          className="rounded-xl border-[1.5px] border-dashed border-input bg-muted px-4 py-3 text-lg font-semibold"
          data-testid="expense-recording-for"
        >
          {t('recordingFor', { date: dayLabel })}
        </p>
      ) : null}

      <Field label={t('amount')} htmlFor="expense-amount" error={errors.amount}>
        <MoneyInput
          id="expense-amount"
          ref={amountRef}
          value={amount}
          onChange={(e) => {
            setAmount(e.target.value);
            setErrors((prev) => ({ ...prev, amount: undefined }));
          }}
          placeholder="0.00"
          aria-invalid={errors.amount ? true : undefined}
        />
      </Field>

      <Field label={t('category')} error={errors.category}>
        <div className="grid grid-cols-2 gap-2" role="group" aria-label={t('category')}>
          {EXPENSE_CATEGORIES.map((value) => {
            const Icon = CATEGORY_ICONS[value];
            const active = category === value;
            return (
              <Button
                key={value}
                type="button"
                variant="outline"
                aria-pressed={active}
                onClick={() => {
                  setCategory(value);
                  setErrors((prev) => ({ ...prev, category: undefined }));
                }}
                className={cn(
                  'h-auto min-h-tap justify-start whitespace-normal px-3 py-2 text-left',
                  active && 'border-primary bg-primary-tint hover:bg-primary-tint',
                )}
              >
                <Icon aria-hidden className="shrink-0" />
                <span className="min-w-0 flex-1 leading-tight">{t(`category_${value}`)}</span>
                {active ? (
                  <Check aria-hidden strokeWidth={3} className="shrink-0 text-primary-strong" />
                ) : null}
              </Button>
            );
          })}
        </div>
      </Field>

      <Field label={t('method')}>
        <div className="grid gap-2 sm:grid-cols-3" role="group" aria-label={t('method')}>
          {EXPENSE_METHODS.map((value) => {
            const Icon = METHOD_ICONS[value];
            const active = method === value;
            return (
              <Button
                key={value}
                type="button"
                variant="outline"
                aria-pressed={active}
                onClick={() => setMethod(value)}
                className={cn(
                  'justify-start',
                  active && 'border-primary bg-primary-tint hover:bg-primary-tint',
                )}
              >
                <Icon aria-hidden className="shrink-0" />
                <span className="min-w-0 flex-1 text-left">{t(`method_${value}`)}</span>
                {active ? (
                  <Check aria-hidden strokeWidth={3} className="shrink-0 text-primary-strong" />
                ) : null}
              </Button>
            );
          })}
        </div>
      </Field>

      <Field label={t('note')} hint={tcom('optional')} htmlFor="expense-note">
        <Input
          id="expense-note"
          value={note}
          onChange={(e) => setNote(e.target.value)}
          placeholder={t('notePlaceholder')}
          maxLength={EXPENSE_NOTE_MAX}
          autoComplete="off"
        />
      </Field>

      <Button type="submit" size="lg" disabled={pending} className="w-full">
        <Save aria-hidden />
        <span>{pending ? tcom('saving') : t('save')}</span>
      </Button>
    </form>
  );
}
