import { toDay } from '../dates';
import type { ISODate, Period, Profile } from '../types';

export const roundHalfUp = (x: number) => Math.floor(x + 0.5);
export const clamp = (x: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, x));

export function median(values: number[]): number {
  const s = [...values].sort((a, b) => a - b);
  const mid = Math.floor(s.length / 2);
  return s.length % 2 ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

export const byStart = (periods: Period[]) =>
  [...periods].sort((a, b) => a.start.localeCompare(b.start));

/** True if the interval between two period starts overlaps a past pregnancy. */
export function touchesPregnancy(
  from: ISODate,
  to: ISODate,
  pregnancies: Profile['pastPregnancies'],
): boolean {
  return pregnancies.some((p) => from < p.to && to > p.from);
}

/** Periods that count for the current estimate: estimates restart after a pregnancy. */
export function periodsSinceRestart(periods: Period[], profile: Profile): Period[] {
  const restart = profile.pastPregnancies.reduce((max, p) => (p.to > max ? p.to : max), '');
  return byStart(periods).filter((p) => p.start >= restart);
}

/**
 * Last day (as a day number) to treat as bleeding. For an open period this is
 * drawn, never stored: max(bleedThrough, min(today, start + p − 1)).
 */
export function drawnEndDay(period: Period, p: number, today: ISODate): number {
  if (period.end) return toDay(period.end);
  const expected = Math.min(toDay(today), toDay(period.start) + p - 1);
  return Math.max(toDay(period.start), expected, period.bleedThrough ? toDay(period.bleedThrough) : 0);
}

/** An open period that is still plausibly going on (§4.4 `bleeding`). */
export function isCurrentlyBleeding(period: Period, today: ISODate): boolean {
  if (period.end) return false;
  const limit = Math.max(
    toDay(period.start) + 9,
    period.bleedThrough ? toDay(period.bleedThrough) + 1 : 0,
  );
  return toDay(today) <= limit;
}
