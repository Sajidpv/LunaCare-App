/*
 * A level of pregnancy chance for each day up to the next likely period (SPEC §4.2).
 * A calendar estimate only: ovulation is taken as 14 days before the next likely start.
 */
import { isMinor } from '../age';
import { addDays, diffDays, toDay } from '../dates';
import type { DayLog, ISODate, Period, Profile } from '../types';
import { drawnEndDay, periodsSinceRestart } from './common';
import { estimate, forecast } from './estimate';
import { engine } from './hook';
import { status } from './status';

export const DAY_LEVELS = ['period', 'low', 'medium', 'high', 'ovulation'] as const;
export type DayLevel = (typeof DAY_LEVELS)[number];

export type NoChance = 'off' | 'young' | 'pregnant' | 'hormonal' | 'peri' | 'noData' | 'lapsed' | 'late' | 'irregular' | NewReason;
/** Reasons whose words come with the contraception strings. */
export const METHOD_REASONS = ['method', 'chhaya', 'lam', 'other', 'ec', 'afterStop', 'methodLate'] as const;
type NewReason = (typeof METHOD_REASONS)[number];

export type Chance =
  | { show: false; reason: NoChance }
  | {
      show: true;
      ovulation: ISODate;
      from: ISODate;
      to: ISODate;
      /** Fewer than 3 full cycles: the length `m` is assumed. */
      rough: boolean;
      m: number;
      /** The levels leave her method out, so they are not named as a chance of pregnancy. */
      cycleOnly: boolean;
      on: (date: ISODate) => DayLevel | undefined;
    };

export function chance(periods: Period[], profile: Profile, today: ISODate, logs: DayLog[] = []): Chance {
  const no = (reason: NoChance): Chance => ({ show: false, reason });
  if (profile.stage === 'pregnant') return no('pregnant');
  if (profile.stage !== 'cycling' || isMinor(profile, today)) return no('young');
  const method = engine.m?.methodState(profile, periods, today);
  if (method?.chance === 'line') return no('method');
  if (method?.chance === 'hidden') {
    if (method.state === 'lapsed' || method.state === 'late') return no('methodLate');
    const id = method.use.method;
    return no(id === 'chhaya' || id === 'lam' ? id : 'other');
  }
  if (!method && profile.hormonal) return no('hormonal');
  if (engine.m?.afterStop(profile, periods)) return no('afterStop');
  if (profile.peri?.on) return no('peri');
  if (!profile.showFertile) return no('off');

  const last = periodsSinceRestart(periods, profile).at(-1);
  if (!last) return no('noData');
  if (logs.some((l) => l.profileId === profile.id && l.ec === 'pill' && l.date >= last.start && l.date <= today)) return no('ec');
  const est = estimate(periods, profile);
  const next = forecast(est, today);
  if (!next) return no('lapsed');
  if (next.late) return no('late');
  if (est.spread > 9) return no('irregular');

  const window = next.windows[0];
  const ovulation = addDays(window.center, -14);
  // Past the likely day but not yet late: go on answering to the end of the range.
  const to = today < window.center ? addDays(window.center, -1) : window.to;
  let periodEnd = drawnEndDay(last, est.p, today);
  if (!last.end) {
    periodEnd = Math.max(periodEnd, toDay(last.start) + est.p - 1);
    if (status(periods, profile, today).kind === 'bleeding') periodEnd = Math.max(periodEnd, toDay(today));
  }

  const on = (date: ISODate): DayLevel | undefined => {
    if (date < today || date > to) return undefined;
    if (toDay(date) <= periodEnd) return 'period';
    const d = diffDays(date, ovulation);
    if (d === 0) return 'ovulation';
    if (d === -1 || d === -2) return 'high';
    if ((d >= -5 && d <= -3) || d === 1) return 'medium';
    return 'low';
  };
  return { show: true, ovulation, from: today, to, rough: est.n < 3, m: est.m, cycleOnly: method?.chance === 'cycleOnly', on };
}
