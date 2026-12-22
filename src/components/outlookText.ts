'use client';

import { useI18n } from '@/i18n';
import { formatDate, formatRange } from '@/lib/dates';
import type { Outlook } from '@/lib/firstPeriod';

/** The window in words: months only, never a day. */
export function useOutlookText() {
  const { t, lang } = useI18n();
  const month = { month: 'long', year: 'numeric' } as const;
  return (o: Outlook) => {
    if (o.anyTime) return t('first.anyTime');
    if (!o.from || !o.to) return t('first.general');
    const range = o.from === o.to
      ? formatDate(`${o.from}-01`, lang, month)
      : formatRange(`${o.from}-01`, `${o.to}-01`, lang, month);
    return t('first.window', { range });
  };
}
