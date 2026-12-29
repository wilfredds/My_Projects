/**
 * What one activity-log entry says, in the owner's words: which job, whose
 * account, how much, what changed.
 *
 * The log stores codes — a database id, "wrong_password", "GCASH" — and the
 * page used to print them as they were ("Tungkol sa: User · cmxkfpt8a0000…").
 * The owner opens it to see who did what. So each entry is put in words here,
 * out of the messages the rest of the app uses. Anything without words is left
 * out, never printed raw; tests/audit-details.test.ts goes through every action
 * the app records, in every language.
 */

import type { AuditAction } from './audit';
import { isYmd } from './reminders';

/** All of the app's messages: next-intl's `t` without a namespace. */
export interface Say {
  (key: string, values?: Record<string, string | number>): string;
  has(key: string): boolean;
}

export interface AuditDetails {
  /** What it was about: a job number, a name, a plate, an account. */
  subject: string | null;
  /** The customer, for a job that is no longer there to ask. */
  customer: string | null;
  /** What was done, and how much. */
  facts: string[];
}

export function auditDetails(
  entry: {
    action: string;
    metadata: unknown;
    /** The shop's day it was recorded on, "YYYY-MM-DD". */
    day: string;
  },
  say: Say,
  format: { money: (amount: number) => string; date: (ymd: string) => string },
): AuditDetails {
  const data =
    entry.metadata && typeof entry.metadata === 'object'
      ? (entry.metadata as Record<string, unknown>)
      : {};

  const text = (key: string): string | null => {
    const value = data[key];
    return typeof value === 'string' && value.trim() ? value.trim() : null;
  };
  const number = (key: string): number | null => {
    const value = data[key];
    return typeof value === 'number' && Number.isFinite(value) ? value : null;
  };
  const money = (key: string): string | null => {
    const amount = number(key);
    return amount === null ? null : format.money(amount);
  };
  const labelled = (message: string, value: string | null): string | null =>
    value === null ? null : `${say(message)}: ${value}`;
  /** A stored code, by its message: 'job.method_' and "CASH" → job.method_CASH. */
  const word = (family: `${string}_`, key: string): string | null => {
    const code = text(key);
    return code && say.has(family + code) ? say(family + code) : null;
  };
  const account = (): string | null => {
    const username = text('username');
    return username ? `@${username}` : null;
  };
  /** The expense's own day, when it is not the day it was typed in. */
  const otherDay = (): string | null => {
    const day = text('spentOn');
    return day && isYmd(day) && day !== entry.day ? format.date(day) : null;
  };
  const joined = (...parts: (string | null)[]): string | null =>
    parts.filter(Boolean).join(' · ') || null;

  const [subject, facts] = ((): [string | null, (string | null)[]] => {
    const action = entry.action as AuditAction;
    switch (action) {
      case 'LOGIN':
      case 'LOGOUT':
      case 'ACCEPT_POLICY':
        return [null, []];

      case 'LOGIN_FAILED':
        return [
          account(),
          [
            text('reason') === 'wrong_password'
              ? say('audit.wrongInARow', { attempts: number('attempts') ?? 1 })
              : word('audit.reason_', 'reason'),
          ],
        ];
      case 'ACCOUNT_LOCKED':
        return [account(), [say('audit.lockedFor', { minutes: number('minutes') ?? 15 })]];

      case 'CREATE_JOB':
      case 'UPDATE_JOB':
        return [
          text('jobNumber'),
          [labelled('job.total', money('total')), word('job.status_', 'status')],
        ];
      case 'DELETE_JOB':
      case 'PURGE_JOB':
        return [text('jobNumber'), [labelled('job.total', money('total'))]];
      case 'RESTORE_JOB':
      case 'CLOSE_REMINDER':
      case 'REOPEN_REMINDER':
        return [text('jobNumber'), []];
      case 'RECEIVE_PAYMENT':
        return [
          text('jobNumber'),
          [
            money('amount'),
            word('job.method_', 'method'),
            number('balanceAfter') === 0
              ? say('job.status_PAID')
              : labelled('job.balance', money('balanceAfter')),
          ],
        ];

      case 'CREATE_CUSTOMER':
      case 'UPDATE_CUSTOMER':
      case 'DELETE_CUSTOMER':
        return [text('fullName'), []];
      case 'CREATE_VEHICLE':
      case 'UPDATE_VEHICLE':
      case 'DELETE_VEHICLE':
        return [text('plateNumber'), []];

      case 'CREATE_SERVICE':
      case 'UPDATE_SERVICE':
      case 'DELETE_SERVICE':
        return [
          text('name'),
          [
            money('defaultPrice'),
            data.isActive === false ? say('services.inactive') : null,
            data.isActive === true && action === 'UPDATE_SERVICE' ? say('services.active') : null,
          ],
        ];

      case 'CREATE_USER':
        return [account(), [word('users.role_', 'role')]];
      case 'UPDATE_USER':
        return [
          account(),
          [
            data.isActive === true ? say('users.activated') : null,
            data.isActive === false ? say('users.deactivated') : null,
            data.unlocked === true ? say('users.unlocked') : null,
          ],
        ];
      case 'DELETE_USER':
      case 'RESET_PASSWORD':
      case 'CHANGE_OWN_PASSWORD':
        return [account(), []];

      case 'SHOP_SETUP':
        return [text('shopName'), []];
      case 'UPDATE_SETTINGS':
        return [
          null,
          [
            text('name') ? say('settings.shopSection') : null,
            labelled('settings.accent', word('settings.accent_', 'accent')),
            text('logo') === 'updated' ? say('settings.logoSaved') : null,
            text('logo') === 'removed' ? say('settings.logoRemoved') : null,
          ],
        ];
      case 'EXPORT_DATA':
        return [
          null,
          [text('format')?.toUpperCase() ?? null, say('audit.jobCount', { count: number('count') ?? 0 })],
        ];

      case 'CREATE_EXPENSE':
      case 'DELETE_EXPENSE':
      case 'RESTORE_EXPENSE':
        return [
          joined(word('expenses.category_', 'category'), text('note')),
          [money('amount'), word('expenses.method_', 'method'), otherDay()],
        ];

      default: {
        // A new action has to say here what the owner is told about it.
        const unhandled: never = action;
        void unhandled;
        return [null, []];
      }
    }
  })();

  return {
    subject,
    customer: text('customer'),
    facts: facts.filter((fact): fact is string => Boolean(fact)),
  };
}
