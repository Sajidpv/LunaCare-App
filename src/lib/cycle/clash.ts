import { fromDay, toDay } from '../dates';
import type { ISODate, Period, Profile } from '../types';
import { drawnEndDay, isCurrentlyBleeding, periodsSinceRestart } from './common';
import { estimate, forecast } from './estimate';

export type ClashResult = 'likely' | 'possible' | 'unlikely' | 'tooFar' | 'noData' | 'invalid';

export interface Clash {
  result: ClashResult;
  /** The expected range (for the start of a period) that the answer refers to. */
  range?: { from: ISODate; to: ISODate; center?: ISODate };
}

export function clash(
  plan: { start: ISODate; end: ISODate },
  periods: Period[],
  profile: Profile,
  today: ISODate,
): Clash {
  if (plan.end < plan.start || plan.end < today) return { result: 'invalid' };
  if (profile.stage === 'pregnant') return { result: 'noData' };

  const start = toDay(plan.start);
  const end = toDay(plan.end);
  const hits = (from: number, to: number) => start <= to && end >= from;

  const est = estimate(periods, profile);
  const windows = forecast(est, today)?.windows ?? [];

  const last = periodsSinceRestart(periods, profile).at(-1);
  if (last && (isCurrentlyBleeding(last, today) || (last.end && last.end >= today))) {
    const from = toDay(last.start);
    const to = Math.max(drawnEndDay(last, est.p, today), toDay(today), from + est.p - 1);
    if (hits(from, to)) return { result: 'likely', range: { from: last.start, to: fromDay(to) } };
  }
  if (!windows.length) return { result: 'noData' };

  const range = (w: (typeof windows)[number]) => ({ from: w.from, to: w.to, center: w.center });
  const core = windows.find((w) => hits(toDay(w.center), toDay(w.center) + est.p - 1));
  if (core) return { result: 'likely', range: range(core) };
  const wide = windows.find((w) => hits(toDay(w.from), toDay(w.to) + est.p - 1));
  if (wide) return { result: 'possible', range: range(wide) };

  const lastWindow = windows[windows.length - 1];
  if (end > toDay(lastWindow.to) + est.p - 1) return { result: 'tooFar', range: range(lastWindow) };
  return { result: 'unlikely', range: range(windows.find((w) => toDay(w.from) > end) ?? windows[0]) };
}
