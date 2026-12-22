/* The next period in words: one likely day first, then the range it could start in. */
import type { Lang } from '@/i18n';
import { formatDate, formatRange } from './dates';
import type { ISODate } from './types';

export function nextWords(window: { center: ISODate; from: ISODate; to: ISODate }, lang: Lang) {
  const { center, from, to } = window;
  return {
    date: formatDate(center, lang),
    // "6 and 20 January": the month is said once when both ends share it.
    from: from.slice(0, 7) === to.slice(0, 7) ? formatDate(from, lang, { day: 'numeric' }) : formatDate(from, lang),
    to: formatDate(to, lang),
    range: formatRange(from, to, lang),
  };
}
