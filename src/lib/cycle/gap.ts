/* Twelve months without bleeding. Empty logs are not proof, so she is asked (SPEC-EXTRA §2). */
import { addDays } from '../dates';
import type { DayLog, ISODate, Period, Profile } from '../types';
import { touchesPregnancy } from './common';

/** The same day of the month a year on; 29 February becomes 28 February. */
export function yearAfter(date: ISODate): ISODate {
  const next = `${Number(date.slice(0, 4)) + 1}${date.slice(4)}`;
  return next.endsWith('-02-29') ? `${next.slice(0, 8)}28` : next;
}

/** Every day she logged bleeding, a period's first and confirmed last day included, oldest first. */
export function bleedingDays(profile: Profile, periods: Period[], logs: DayLog[]): ISODate[] {
  return [
    ...periods.filter((p) => p.profileId === profile.id).flatMap((p) => [p.start, p.end ?? p.bleedThrough ?? p.start]),
    ...logs.filter((l) => l.profileId === profile.id && l.flow && l.flow !== 'none').map((l) => l.date),
  ].sort();
}

/** The latest bleeding that came 12 months or more after the one before it. */
export function longGap(profile: Profile, periods: Period[], logs: DayLog[], today: ISODate) {
  const days = bleedingDays(profile, periods, logs).filter((d) => d <= today);
  for (let i = days.length - 1; i > 0; i--) {
    const [before, to] = [days[i - 1], days[i]];
    if (to >= yearAfter(before) && !touchesPregnancy(before, to, profile.pastPregnancies)) {
      return { from: addDays(before, 1), to };
    }
  }
  return undefined;
}

/** True when nothing has been logged for 12 months since the last bleeding. */
export function yearWithout(profile: Profile, periods: Period[], logs: DayLog[], today: ISODate): boolean {
  const last = bleedingDays(profile, periods, logs).filter((d) => d <= today).at(-1);
  return !!last && today >= yearAfter(last);
}
