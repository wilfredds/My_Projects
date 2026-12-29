import { z } from 'zod';
import { PASSWORD_RULES } from './password';
import { localeCodes } from '@/i18n/locales';
import { MAX_AMOUNT, computeJobTotals, parseAmount } from './calc';
import { MAX_ODOMETER_KM, addMonths, dateToYmd, isYmd, shopToday, ymdToDate } from './reminders';

/**
 * Every mutation in AutoCare validates its input with one of these schemas —
 * on the client (for instant, friendly feedback) and again on the server (which
 * never trusts the client). Error messages are message-catalog keys so the UI
 * can show them in the user's own language.
 */

/**
 * A money field arriving from a form: "", "0", "1,250.50", 1250.5 — all fine.
 * Read by `parseAmount`, the same function that adds up the total on screen.
 */
export const money = z
  .union([z.string(), z.number()])
  .transform((v) => (typeof v === 'number' ? v : parseAmount(v)))
  .pipe(
    z
      .number({ invalid_type_error: 'errors.invalidNumber' })
      .finite('errors.invalidNumber')
      .min(0, 'errors.negativeNumber')
      .max(MAX_AMOUNT, 'errors.invalidNumber'),
  );

/**
 * A text field that may be left blank. Blank is null — "there is none" — and
 * only a field that was not sent at all is undefined, "leave it as it is".
 * They used to be the same, so clearing a wrong phone number and saving said
 * "Na-save na" and kept the number.
 */
const optionalText = (max = 500) =>
  z
    .string()
    .trim()
    .max(max, 'errors.tooLong')
    .optional()
    .transform((v) => (v === '' ? null : v));

/**
 * An optional whole number from a form — an odometer reading, a number of
 * months: "", null, "45,210", "45 210 km", 45210. Blank means none (null).
 */
const optionalWhole = (min: number, max: number) =>
  z
    .union([z.string(), z.number(), z.null()])
    .optional()
    .transform((v) => {
      if (v === undefined || v === null) return null;
      if (typeof v === 'number') return v;
      const cleaned = v.replace(/[,\s]/g, '').replace(/km$/i, '');
      return cleaned === '' ? null : Number(cleaned);
    })
    .pipe(
      z
        .number({ invalid_type_error: 'errors.invalidNumber' })
        .int('errors.invalidNumber')
        .min(min, 'errors.invalidNumber')
        .max(max, 'errors.invalidNumber')
        .nullable(),
    );

/**
 * A list of at most `max` rows, where a longer one is refused before any of its
 * rows is looked at.
 *
 * Zod 3's own `.max()` does not do that: it notes that the list is too long,
 * then checks every row anyway and keeps a note of everything wrong with each
 * (GHSA-mrhx-c7xc-m3w5). One request of 1 MB, the most Next.js lets through,
 * holds 350,000 empty rows; checking them took 5 seconds and 1.5 GB. `fatal`
 * stops there, so the totals further down never read unchecked rows either.
 *
 * Zod 4.6.6 stops by itself: once on it, `z.array(row).max(max)` is enough.
 */
const listUpTo = <T extends z.ZodTypeAny>(max: number, row: T) =>
  z
    .unknown()
    .superRefine((value, ctx) => {
      if (Array.isArray(value) && value.length > max) {
        ctx.addIssue({
          code: z.ZodIssueCode.too_big,
          type: 'array',
          maximum: max,
          inclusive: true,
          message: 'errors.tooLong',
          fatal: true,
        });
      }
    })
    .pipe(z.array(row));

/** An optional calendar date, "YYYY-MM-DD". Blank means none (null). */
const optionalYmd = z
  .union([z.string(), z.null()])
  .optional()
  .transform((v) => (v ? v.trim() : null) || null)
  .refine((v) => v === null || isYmd(v), 'errors.invalidDate');

export { MAX_ODOMETER_KM };

// ---------------------------------------------------------------- auth

export const loginSchema = z.object({
  username: z.string().trim().min(1, 'errors.requiredField').max(64),
  password: z.string().min(1, 'errors.requiredField').max(200),
});
export type LoginInput = z.infer<typeof loginSchema>;

export const passwordSchema = z
  .string()
  .min(PASSWORD_RULES.minLength, 'users.ruleLength')
  .max(200)
  .regex(PASSWORD_RULES.upper, 'users.ruleUpper')
  .regex(PASSWORD_RULES.lower, 'users.ruleLower')
  .regex(PASSWORD_RULES.number, 'users.ruleNumber')
  .regex(PASSWORD_RULES.symbol, 'users.ruleSymbol');

// ---------------------------------------------------------------- customer

export const customerSchema = z.object({
  fullName: z.string().trim().min(1, 'errors.nameRequired').max(120, 'errors.tooLong'),
  phone: optionalText(40),
  address: optionalText(300),
  notes: optionalText(1000),
});
export type CustomerInput = z.infer<typeof customerSchema>;

// ---------------------------------------------------------------- vehicle

export const vehicleSchema = z.object({
  customerId: z.string().trim().min(1, 'errors.requiredField'),
  plateNumber: z
    .string()
    .trim()
    .min(1, 'errors.plateRequired')
    .max(24, 'errors.tooLong')
    .transform((v) => v.toUpperCase()),
  make: optionalText(60),
  model: optionalText(60),
  year: z
    .union([z.string(), z.number()])
    .optional()
    .transform((v) => {
      if (v === undefined) return undefined;
      if (v === '') return null;
      const n = Number(v);
      return Number.isFinite(n) ? Math.floor(n) : Number.NaN;
    })
    .refine((v) => v == null || (v >= 1900 && v <= 2100), 'errors.invalidYear'),
  color: optionalText(40),
});
export type VehicleInput = z.infer<typeof vehicleSchema>;

// ---------------------------------------------------------------- service catalog

export const serviceSchema = z.object({
  name: z.string().trim().min(1, 'errors.serviceNameRequired').max(80, 'errors.tooLong'),
  defaultPrice: money,
  isActive: z.coerce.boolean().default(true),
  /** How often this service should be repeated, for the Babalikan reminders. */
  remindAfterMonths: optionalWhole(1, 60),
  remindAfterKm: optionalWhole(100, 200_000),
});
export type ServiceInput = z.infer<typeof serviceSchema>;

// ---------------------------------------------------------------- job

export const jobPartSchema = z.object({
  partName: z.string().trim().min(1, 'errors.partNameRequired').max(120, 'errors.tooLong'),
  quantity: z.coerce
    .number({ invalid_type_error: 'errors.wholeNumber' })
    .int('errors.wholeNumber')
    .min(1, 'errors.quantityMin')
    .max(10_000, 'errors.invalidNumber'),
  unitPrice: money,
});

export const jobServiceSchema = z.object({
  serviceId: z.string().trim().optional().nullable(),
  serviceName: z.string().trim().min(1, 'errors.serviceNameRequired').max(120, 'errors.tooLong'),
  price: money,
});

export const jobSchema = z
  .object({
    customerId: z.string().trim().min(1, 'wizard.missingCustomer'),
    vehicleId: z.string().trim().min(1, 'wizard.missingVehicle'),
    mechanicId: z
      .string()
      .trim()
      .optional()
      .nullable()
      .transform((v) => (v === '' || v === 'none' ? null : (v ?? null))),
    /**
     * The day the work was done, a shop calendar day stored at midnight UTC.
     * Left out, it is today. A blank or impossible date is refused: it used to
     * become "now" without a word, so clearing the date while editing an old
     * job moved it — and the money paid with it — to today.
     */
    date: z
      .union([z.string(), z.date()])
      .optional()
      .transform((v, ctx) => {
        if (v === undefined) return ymdToDate(shopToday());
        if (v instanceof Date && !Number.isNaN(v.getTime())) return v;
        const day = typeof v === 'string' ? v.trim().slice(0, 10) : '';
        if (isYmd(day)) return ymdToDate(day);
        ctx.addIssue({ code: z.ZodIssueCode.custom, message: 'errors.invalidDate' });
        return z.NEVER;
      }),
    laborCharge: money.default(0),
    expenses: money.default(0),
    discount: money.default(0),
    amountPaid: money.default(0),
    paymentMethod: z
      .enum(['CASH', 'GCASH', 'OTHER'])
      .optional()
      .nullable()
      .or(z.literal('').transform(() => null)),
    notes: optionalText(2000),
    parts: listUpTo(100, jobPartSchema).default([]),
    services: listUpTo(100, jobServiceSchema).default([]),
    odometerKm: optionalWhole(0, MAX_ODOMETER_KM),
    nextVisitOn: optionalYmd,
    nextVisitKm: optionalWhole(1, MAX_ODOMETER_KM),
  })
  // NOTE: subtotal / total / balance / status are deliberately absent. They are
  // never accepted from the client — the server always recomputes them with
  // lib/calc.ts from the fields above.
  .superRefine((data, ctx) => {
    // The next visit has to come after the job, and within five years of it.
    if (data.nextVisitOn) {
      const jobDay = dateToYmd(data.date);
      if (data.nextVisitOn <= jobDay || data.nextVisitOn > addMonths(jobDay, 60)) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          path: ['nextVisitOn'],
          message: 'errors.invalidDate',
        });
      }
    }
    // "Come back at 50,000 km" makes no sense for a car already past it.
    if (
      data.nextVisitKm !== null &&
      data.odometerKm !== null &&
      data.nextVisitKm <= data.odometerKm
    ) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['nextVisitKm'],
        message: 'errors.nextVisitKmTooLow',
      });
    }

    const totals = computeJobTotals(data);
    if (totals.discount > totals.subtotal) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['discount'],
        message: 'errors.discountTooHigh',
      });
    } else if (totals.amountPaid > totals.total) {
      // ₱1,000 handed over for a ₱850 job is ₱850 of income and ₱150 of
      // change. Recording the ₱1,000 overstated the day's income and what the
      // drawer should hold.
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['amountPaid'],
        message: 'errors.amountPaidTooHigh',
      });
    }

    // Nothing done, nothing sold, nothing charged: a slip, not a job.
    if (
      data.services.length === 0 &&
      data.parts.length === 0 &&
      data.laborCharge === 0 &&
      data.expenses === 0
    ) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['services'],
        message: 'errors.jobEmpty',
      });
    }
  });
export type JobInput = z.infer<typeof jobSchema>;

// ---------------------------------------------------------------- users

export const createUserSchema = z.object({
  name: z.string().trim().min(1, 'errors.requiredField').max(120, 'errors.tooLong'),
  username: z
    .string()
    .trim()
    .min(3, 'users.usernameRule')
    .max(40, 'users.usernameRule')
    .regex(/^[a-zA-Z0-9._-]+$/, 'users.usernameRule')
    .transform((v) => v.toLowerCase()),
  password: passwordSchema,
  // v1 only ever creates STAFF from the UI, but ADMIN is accepted so the owner
  // can promote a trusted person without a code change.
  role: z.enum(['ADMIN', 'STAFF']).default('STAFF'),
});
export type CreateUserInput = z.infer<typeof createUserSchema>;

export const resetPasswordSchema = z.object({
  userId: z.string().trim().min(1),
  password: passwordSchema,
});

export const userIdSchema = z.object({ userId: z.string().trim().min(1) });

/**
 * Changing your own password. The current one is required so that an unlocked
 * device cannot be used to take the account over.
 */
export const changeOwnPasswordSchema = z.object({
  currentPassword: z.string().min(1, 'errors.requiredField').max(200),
  newPassword: passwordSchema,
});

// ---------------------------------------------------------------- settings

export const shopSettingsSchema = z.object({
  name: z.string().trim().min(1, 'errors.requiredField').max(120, 'errors.tooLong'),
  address: z.string().trim().min(1, 'errors.requiredField').max(300, 'errors.tooLong'),
  phone: z.string().trim().min(1, 'errors.requiredField').max(60, 'errors.tooLong'),
  email: z
    .string()
    .trim()
    .max(120, 'errors.tooLong')
    .optional()
    .transform((v) => (v === '' ? null : v))
    .refine((v) => v == null || z.string().email().safeParse(v).success, 'errors.invalidEmail'),
  footer: optionalText(300),
  /** Philippine TIN, e.g. 123-456-789-000. Optional; digits, dashes and spaces. */
  tin: z
    .string()
    .trim()
    .max(30, 'errors.tooLong')
    .optional()
    .transform((v) => (v === '' ? null : v))
    .refine((v) => v == null || /^[0-9][0-9 -]*$/.test(v), 'errors.invalidNumber'),
  // The accent colour and logo are saved by their own actions, so saving the
  // details here never resets them.
});
export type ShopSettingsInput = z.infer<typeof shopSettingsSchema>;

// ------------------------------------------------------------------- setup

/**
 * First-run setup of a fresh install: the shop's details and its owner's
 * account, in one form. See lib/setup.ts for when it is allowed at all.
 */
export const setupSchema = z.object({
  code: z.string().min(1, 'errors.requiredField').max(200),
  shopName: z.string().trim().min(1, 'errors.requiredField').max(120, 'errors.tooLong'),
  address: z.string().trim().min(1, 'errors.requiredField').max(300, 'errors.tooLong'),
  phone: z.string().trim().min(1, 'errors.requiredField').max(60, 'errors.tooLong'),
  ownerName: z.string().trim().min(1, 'errors.requiredField').max(120, 'errors.tooLong'),
  username: createUserSchema.shape.username,
  password: passwordSchema,
  starterServices: z.boolean().default(true),
});
export type SetupInput = z.infer<typeof setupSchema>;

export const localeSchema = z.object({
  locale: z.enum(localeCodes as [string, ...string[]]),
});

// ---------------------------------------------------------------- filters

export const jobFilterSchema = z.object({
  q: z.string().trim().max(120).optional(),
  /**
   * A job status, or OWED for "anything not fully paid" (unpaid + part-paid),
   * which is what the home screen's "still owed" figure adds up. An unknown
   * value is ignored rather than failing the page.
   */
  status: z.enum(['PAID', 'UNPAID', 'PARTIAL', 'OWED']).optional().catch(undefined),
  from: z.string().trim().optional(),
  to: z.string().trim().optional(),
  page: z.coerce.number().int().min(1).default(1).catch(1),
});

/**
 * Flatten a ZodError into `{ fieldName: 'message.catalog.key' }` for forms.
 */
export function fieldErrors(error: z.ZodError): Record<string, string> {
  const out: Record<string, string> = {};
  for (const issue of error.issues) {
    const key = issue.path.join('.') || '_';
    if (!out[key]) out[key] = issue.message;
  }
  return out;
}

// ---------------------------------------------------------------- expense

/**
 * A shop expense ("Gastos"). The amount must be more than nothing; the date,
 * when given, must be a real day. Whether that day is allowed (not in the
 * future; today only for staff) is decided in the action, which knows who is
 * asking and what the shop's "today" is.
 */
export const expenseSchema = z.object({
  amount: money.refine((v) => v >= 0.01, 'errors.invalidNumber'),
  category: z.enum(['PARTS', 'SUPPLIES', 'SALARY', 'UTILITIES', 'RENT', 'OTHER'], {
    errorMap: () => ({ message: 'errors.requiredField' }),
  }),
  method: z.enum(['CASH', 'GCASH', 'OTHER']).default('CASH'),
  // Longer than the form allows is cut, not refused: it is a remark.
  note: z
    .string()
    .optional()
    .nullable()
    .transform((v) => (v && v.trim() ? v.trim().slice(0, 200) : null)),
  spentOn: z
    .string()
    .trim()
    .optional()
    .nullable()
    .transform((v) => (v ? v : null))
    .refine((v) => v === null || isYmd(v), 'errors.invalidDate'),
});
export type ExpenseInput = z.infer<typeof expenseSchema>;
