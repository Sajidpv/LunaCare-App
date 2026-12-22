import type { ISODate } from './types';

const MS_PER_DAY = 86_400_000;
const PATTERN = /^(\d{4})-(\d{2})-(\d{2})$/;

/** Integer day number (days since 1970-01-01). */
export function toDay(iso: ISODate): number {
  const match = PATTERN.exec(iso);
  if (!match) throw new RangeError('Invalid ISODate');
  return Date.UTC(Number(match[1]), Number(match[2]) - 1, Number(match[3])) / MS_PER_DAY;
}

export function fromDay(day: number): ISODate {
  const d = new Date(day * MS_PER_DAY);
  const y = String(d.getUTCFullYear()).padStart(4, '0');
  const m = String(d.getUTCMonth() + 1).padStart(2, '0');
  return `${y}-${m}-${String(d.getUTCDate()).padStart(2, '0')}`;
}

/** True only for a real calendar date in YYYY-MM-DD form. */
export function isISODate(value: unknown): value is ISODate {
  return typeof value === 'string' && PATTERN.test(value) && fromDay(toDay(value)) === value;
}

export const addDays = (iso: ISODate, n: number): ISODate => fromDay(toDay(iso) + n);
/** a − b in days. */
export const diffDays = (a: ISODate, b: ISODate): number => toDay(a) - toDay(b);
/** The same day `n` months on, or the month's last day. */
export function addMonths(date: ISODate, n: number): ISODate {
  const [y, m, d] = date.split('-').map(Number);
  const first = (month: number) => Date.UTC(y, month, 1) / MS_PER_DAY;
  return fromDay(Math.min(first(m - 1 + n) + d - 1, first(m + n) - 1));
}
/** 0 = Sunday. */
export const weekday = (iso: ISODate): number => (((toDay(iso) + 4) % 7) + 7) % 7;

/** UI only: the calendar day on this device. */
export function todayLocal(now: Date = new Date()): ISODate {
  const y = String(now.getFullYear()).padStart(4, '0');
  const m = String(now.getMonth() + 1).padStart(2, '0');
  return `${y}-${m}-${String(now.getDate()).padStart(2, '0')}`;
}

export function msUntilLocalMidnight(now: Date = new Date()): number {
  const next = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
  return next.getTime() - now.getTime();
}

const LOCALES = { en: 'en-IN-u-nu-latn', ml: 'ml-IN-u-nu-latn' } as const;

function formatter(lang: 'en' | 'ml', options: Intl.DateTimeFormatOptions) {
  return new Intl.DateTimeFormat(LOCALES[lang], { ...options, timeZone: 'UTC' });
}

export function formatDate(
  iso: ISODate,
  lang: 'en' | 'ml',
  options: Intl.DateTimeFormatOptions = { day: 'numeric', month: 'long' },
): string {
  return formatter(lang, options).format(new Date(toDay(iso) * MS_PER_DAY));
}

export function formatRange(
  from: ISODate,
  to: ISODate,
  lang: 'en' | 'ml',
  options: Intl.DateTimeFormatOptions = { day: 'numeric', month: 'long' },
): string {
  // A short span over New Year reads better without the two years.
  if (!options.year && from.slice(0, 4) !== to.slice(0, 4) && diffDays(to, from) < 180) {
    return `${formatDate(from, lang, options)} – ${formatDate(to, lang, options)}`;
  }
  return formatter(lang, options).formatRange(
    new Date(toDay(from) * MS_PER_DAY),
    new Date(toDay(to) * MS_PER_DAY),
  );
}

/** 'HH:MM' in the reader's language, for example "8:15 am". */
export function formatTime(time: string, lang: 'en' | 'ml'): string {
  const [h, m] = time.split(':').map(Number);
  return formatter(lang, { hour: 'numeric', minute: '2-digit', hour12: true }).format(
    new Date(Date.UTC(2000, 0, 1, h, m)),
  );
}

/** UI only: the clock time on this device. */
export const timeLocal = (now: Date = new Date()): string =>
  `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
