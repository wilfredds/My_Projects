'use client';

import * as React from 'react';
import { useTranslations } from 'next-intl';
import { toast } from 'sonner';

export interface Failure {
  messageKey?: string;
  fieldErrors?: Record<string, string>;
  values?: Record<string, string>;
}

/**
 * Say why something was not saved, in words the person can act on.
 *
 * The server always knows the reason, but most forms used to show the same
 * "May mali. Pakisubukan ulit." for all of them, and trying again never helped.
 * This picks the most specific message there is: the field that was wrong,
 * then the action's own reason, and only then the general one.
 *
 * Two of the reasons come with the way out as a button: logging in again
 * (and coming back to this same page), and loading the page afresh.
 */
export function useFailure() {
  const t = useTranslations();

  return React.useMemo(() => {
    const known = (key: string | undefined): key is string => Boolean(key) && t.has(key as never);

    const text = (failure: Failure): string => {
      const field = Object.values(failure.fieldErrors ?? {}).find(known);
      const key = field ?? (known(failure.messageKey) ? failure.messageKey : 'common.unknownError');
      return t(key as never, failure.values as never);
    };

    const wayOut = (messageKey: string | undefined) => {
      if (messageKey === 'errors.sessionExpired') {
        return {
          label: t('login.submit'),
          onClick: () => {
            const here = `${window.location.pathname}${window.location.search}`;
            window.location.assign(`/login?next=${encodeURIComponent(here)}`);
          },
        };
      }
      if (messageKey === 'errors.newVersion' || messageKey === 'errors.jobChanged') {
        return { label: t('common.refresh'), onClick: () => window.location.reload() };
      }
      return undefined;
    };

    /** Is there something to press? Then it needs `show`, not just `text`. */
    const hasWayOut = (failure: Failure): boolean => Boolean(wayOut(failure.messageKey));

    /** One message at a time: pressing Save again replaces it, never stacks. */
    const show = (failure: Failure): void => {
      const action = wayOut(failure.messageKey);
      toast.error(text(failure), { id: 'failure', duration: action ? 30_000 : 8_000, action });
    };

    return { text, show, hasWayOut };
  }, [t]);
}
