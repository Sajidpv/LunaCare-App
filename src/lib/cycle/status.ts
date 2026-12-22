import { diffDays, toDay } from '../dates';
import type { ISODate, KitItem, Period, Profile } from '../types';
import { isCurrentlyBleeding, periodsSinceRestart } from './common';
import { estimate, forecast, LAPSED_AFTER_DAYS, type Window } from './estimate';
import { engine } from './hook';
import { pregnancyProgress, type PregnancyProgress } from './pregnancy';

export type Status =
  | { kind: 'pregnant'; progress: PregnancyProgress | null }
  | { kind: 'none' }
  /** The method means no date: a bleed is likely now, or nothing can be said. */
  | { kind: 'break' }
  | { kind: 'noDates' }
  | { kind: 'bleeding'; day: number; period: Period }
  | { kind: 'confirmEnd'; period: Period }
  | { kind: 'lapsed'; days: number }
  | { kind: 'late'; days: number; rough: boolean }
  | { kind: 'due'; window: Window; rough: boolean }
  | { kind: 'upcoming'; window: Window; daysUntil: number; rough: boolean };

/** First match wins, in the order of the table in spec §4.4. */
export function status(periods: Period[], profile: Profile, today: ISODate, items: KitItem[] = []): Status {
  if (profile.stage === 'pregnant') {
    return {
      kind: 'pregnant',
      progress: profile.pregnancy ? pregnancyProgress(profile.pregnancy, today) : null,
    };
  }
  const last = periodsSinceRestart(periods, profile).at(-1);
  const est = estimate(periods, profile);
  const method = engine.m?.methodState(profile, periods, today, items);
  const inBreak = !!method?.break && today >= method.break.from && today <= method.break.to;
  const noDate: Status = { kind: inBreak ? 'break' : 'noDates' };
  if (!last) return est.noDates || (method && method.period !== 'cycle') ? noDate : { kind: 'none' };

  if (!last.end && !(est.noDates && !isCurrentlyBleeding(last, today))) {
    return isCurrentlyBleeding(last, today)
      ? { kind: 'bleeding', day: diffDays(today, last.start) + 1, period: last }
      : { kind: 'confirmEnd', period: last };
  }

  // A logged end of today or later: still a period day, so starting again is never offered.
  if (last.end && last.end >= today && last.start <= today) {
    return { kind: 'bleeding', day: diffDays(today, last.start) + 1, period: last };
  }

  if (est.noDates) return noDate;

  const since = diffDays(today, last.start);
  if (since > LAPSED_AFTER_DAYS) return { kind: 'lapsed', days: since };

  const rough = est.n < 3;
  if (since > est.m + est.h) return { kind: 'late', days: since - est.m, rough };

  const window = forecast(est, today)!.windows[0];
  if (toDay(today) >= toDay(window.from) && toDay(today) <= toDay(window.to)) {
    return { kind: 'due', window, rough };
  }
  return { kind: 'upcoming', window, daysUntil: diffDays(window.from, today), rough };
}
