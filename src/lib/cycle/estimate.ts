import { diffDays, fromDay, toDay } from '../dates';
import type { ISODate, Period, Profile } from '../types';
import { engine } from './hook';
import { byStart, clamp, median, periodsSinceRestart, roundHalfUp, touchesPregnancy } from './common';

export type Confidence = 'none' | 'rough' | 'irregular' | 'steady';

export interface Estimate {
  n: number; // usable cycles, at most 6
  lengths: number[]; // the lengths used, oldest first
  m: number; // expected cycle length
  h: number; // half width of the first window
  p: number; // expected period length
  spread: number;
  confidence: Confidence;
  lastStart?: ISODate;
  /** The method, or a recent stop, means no date can be given. */
  noDates?: boolean;
}

export function usableLengths(periods: Period[], profile: Profile): number[] {
  const sorted = periodsSinceRestart(periods, profile);
  const lengths: number[] = [];
  for (let i = 0; i + 1 < sorted.length; i++) {
    const length = diffDays(sorted[i + 1].start, sorted[i].start);
    if (length < 15 || length > 90 || sorted[i].excludeCycle) continue;
    if (touchesPregnancy(sorted[i].start, sorted[i + 1].start, profile.pastPregnancies)) continue;
    if (engine.m?.touchesMethod(profile, sorted[i].start, sorted[i + 1].start)) continue;
    lengths.push(length);
  }
  return lengths;
}

export function periodLength(periods: Period[], profile: Profile): number {
  const recorded = byStart(periods)
    // A bleed on a hormonal method is not her period.
    .flatMap((p) => (p.end && !engine.m?.isMethodBleed(profile, p.start) ? [diffDays(p.end, p.start) + 1] : []))
    .filter((len) => len >= 1 && len <= 14)
    .slice(-6);
  const value = recorded.length ? roundHalfUp(median(recorded)) : (profile.typicalPeriod ?? 5);
  return clamp(value, 2, 10);
}

export function estimate(periods: Period[], profile: Profile): Estimate {
  const current = periodsSinceRestart(periods, profile);
  const lengths = usableLengths(periods, profile).slice(-6);
  const n = lengths.length;
  const typical = profile.typicalCycle;
  const prior = typical ?? (profile.stage === 'firstPeriods' ? 32 : 28);

  let m: number;
  if (profile.alwaysUseTypical && typical) m = typical;
  else if (n === 0) m = prior;
  else if (n <= 2) m = roundHalfUp((lengths.reduce((a, b) => a + b, 0) + prior * (3 - n)) / 3);
  else m = roundHalfUp(median(lengths));

  let h: number;
  if (n >= 3) {
    const meanDeviation = lengths.reduce((a, l) => a + Math.abs(l - m), 0) / n;
    h = clamp(Math.ceil(1.5 * meanDeviation), 2, 10);
  } else if (n >= 1) h = 4;
  else h = typical ? 5 : 7;
  if (profile.stage === 'firstPeriods') h = Math.max(h, 5);

  const use = engine.m?.currentUse(profile);
  if (use?.method === 'chhaya') h = Math.max(h, 7);

  const spread = n ? Math.max(...lengths) - Math.min(...lengths) : 0;
  const confidence: Confidence =
    current.length === 0 ? 'none' : n < 3 ? 'rough' : spread > 9 ? 'irregular' : 'steady';

  return {
    n,
    lengths,
    m,
    h,
    p: periodLength(periods, profile),
    spread,
    confidence,
    lastStart: current.at(-1)?.start,
    ...(engine.m && (engine.m.periodKind(use, periods) !== 'cycle' || engine.m.afterStop(profile, periods)) ? { noDates: true } : {}),
  };
}

/** A window for the first day of a future period. */
export interface Window {
  k: number;
  center: ISODate;
  h: number;
  from: ISODate;
  to: ISODate;
}

export interface Forecast {
  late: boolean;
  windows: Window[];
}

export const LAPSED_AFTER_DAYS = 90;

const halfWidth = (h: number, k: number) => Math.min(14, Math.ceil(h * Math.sqrt(k)));

export function forecast(est: Estimate, today: ISODate): Forecast | null {
  if (!est.lastStart || est.noDates) return null;
  const last = toDay(est.lastStart);
  const now = toDay(today);
  if (now - last > LAPSED_AFTER_DAYS) return null;

  const { m, h, p } = est;
  const late = now > last + m + h;
  const center1 = late ? now : last + m;

  let count = 1;
  for (let k = 2; k <= 6; k++) if (2 * halfWidth(h, k) + p < m) count = k;

  const windows: Window[] = [];
  for (let k = 1; k <= count; k++) {
    const center = center1 + (k - 1) * m;
    const hk = halfWidth(h, k);
    let from = center - hk;
    if (k === 1) from = late ? now : Math.max(from, last + 15);
    windows.push({ k, center: fromDay(center), h: hk, from: fromDay(from), to: fromDay(center + hk) });
  }
  return { late, windows };
}
