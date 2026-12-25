/**
 * A job that is not finished yet, kept on the phone it is being typed on.
 *
 * Recording a job takes a minute, and a shop interrupts: a call comes in, the
 * page is refreshed, the signal drops, the login times out after half an hour.
 * All of those used to throw away everything typed. Now the unfinished job is
 * written to this browser's own storage on every change, and is there again
 * when the page is opened.
 *
 * It stays on this device, separately for each account, for a day at most. It
 * is removed as soon as the job is saved. Nothing here is a record: the job
 * does not exist for the shop until the server has saved it.
 *
 * Storage can be missing or full (a private window, a locked-down phone).
 * Then nothing is kept, and everything else works as before.
 */
import { isYmd } from '@/lib/reminders';
import { WIZARD_STEPS, type JobDraft, type WizardStep } from './wizard-types';

const PREFIX = 'autocare:draft:';
const VERSION = 1;
export const KEEP_DRAFT_MS = 24 * 60 * 60 * 1000;

export interface SavedDraft {
  v: typeof VERSION;
  savedAt: number;
  /** The shop's day when it was started: tells "today" from a date picked by hand. */
  startedOn: string;
  /** The id its save will carry (lib/request-id.ts), the same after a refresh. */
  requestId: string;
  step: WizardStep;
  draft: JobDraft;
  /** Changes to an existing job: the version of it they were made on. */
  basedOn?: string;
}

export type DraftStore = Pick<Storage, 'getItem' | 'setItem' | 'removeItem' | 'key' | 'length'>;

function deviceStore(): DraftStore | null {
  try {
    return window.localStorage;
  } catch {
    return null;
  }
}

/** `slot` says which page it belongs to: "new", "customer=…", "from=…", "edit=…". */
export function draftKey(userId: string, slot: string): string {
  return `${PREFIX}${userId}:${slot}`;
}

export function writeDraft(
  key: string,
  value: Omit<SavedDraft, 'v' | 'savedAt'>,
  store: DraftStore | null = deviceStore(),
  now: number = Date.now(),
): void {
  try {
    store?.setItem(key, JSON.stringify({ ...value, v: VERSION, savedAt: now }));
  } catch {
    // Full, or not allowed. The page itself still holds everything.
  }
}

export function clearDraft(key: string, store: DraftStore | null = deviceStore()): void {
  try {
    store?.removeItem(key);
  } catch {
    // Nothing to do: it is out of reach, and it expires by itself.
  }
}

/** The draft kept under `key`, unless there is none, it is too old, or it is damaged. */
export function readDraft(
  key: string,
  store: DraftStore | null = deviceStore(),
  now: number = Date.now(),
): SavedDraft | null {
  let text: string | null = null;
  try {
    text = store?.getItem(key) ?? null;
  } catch {
    return null;
  }
  if (!text) return null;
  try {
    const value: unknown = JSON.parse(text);
    if (isSavedDraft(value) && now - value.savedAt < KEEP_DRAFT_MS) return value;
  } catch {
    // Not something this app wrote. Fall through and clear it.
  }
  clearDraft(key, store);
  return null;
}

/**
 * The new job this person was last working on, whichever way they had started
 * it (from Home, from a customer's page, as a copy). Not changes to old jobs.
 */
export function latestDraft(
  userId: string,
  store: DraftStore | null = deviceStore(),
  now: number = Date.now(),
): { key: string; saved: SavedDraft } | null {
  const mine = draftKey(userId, '');
  const keys: string[] = [];
  try {
    for (let i = 0; i < (store?.length ?? 0); i += 1) {
      const key = store?.key(i);
      if (key?.startsWith(mine) && !key.startsWith(`${mine}edit=`)) keys.push(key);
    }
  } catch {
    return null;
  }
  let latest: { key: string; saved: SavedDraft } | null = null;
  for (const key of keys) {
    const saved = readDraft(key, store, now);
    if (saved && (!latest || saved.savedAt > latest.saved.savedAt)) latest = { key, saved };
  }
  return latest;
}

/**
 * The draft as it should be carried on with today. A job started last night
 * and finished this morning is dated today, like any new job — unless its date
 * had been picked by hand, which is kept.
 */
export function resumeOn(saved: SavedDraft, today: string): JobDraft {
  const { draft, startedOn } = saved;
  return draft.date === startedOn || !isYmd(draft.date) ? { ...draft, date: today } : draft;
}

/** Enough of a check that a damaged or hand-edited entry cannot break the page. */
function isSavedDraft(value: unknown): value is SavedDraft {
  if (typeof value !== 'object' || value === null) return false;
  const v = value as Partial<SavedDraft>;
  return (
    v.v === VERSION &&
    typeof v.savedAt === 'number' &&
    typeof v.startedOn === 'string' &&
    typeof v.requestId === 'string' &&
    WIZARD_STEPS.includes(v.step as WizardStep) &&
    isDraft(v.draft)
  );
}

function isDraft(value: unknown): value is JobDraft {
  if (typeof value !== 'object' || value === null) return false;
  const d = value as Record<string, unknown>;
  const text = (key: string) => typeof d[key] === 'string';
  const textOrNull = (key: string) => d[key] === null || text(key);
  const lines = (key: string, fields: string[]) =>
    Array.isArray(d[key]) &&
    (d[key] as unknown[]).every(
      (line) =>
        typeof line === 'object' &&
        line !== null &&
        fields.every((f) => typeof (line as Record<string, unknown>)[f] === 'string'),
    );
  return (
    ['date', 'laborCharge', 'expenses', 'discount', 'amountPaid', 'paymentMethod', 'notes'].every(text) &&
    ['odometer', 'reminder'].every(text) &&
    ['customerId', 'vehicleId', 'mechanicId'].every(textOrNull) &&
    typeof d.paidInFull === 'boolean' &&
    lines('services', ['key', 'serviceName', 'price']) &&
    lines('parts', ['key', 'partName', 'quantity', 'unitPrice'])
  );
}
