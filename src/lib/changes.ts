/* The facts of the "Changes" section (SPEC-EXTRA §2): counts only, no verdict on a trend. */
import { byStart, touchesPregnancy } from './cycle/common';
import { bleedingDays } from './cycle/gap';
import { addDays, diffDays } from './dates';
import type { AppData, ISODate, Profile } from './types';

export interface Value { date: string; value: number }

export function periChanges(data: AppData, profile: Profile, today: ISODate) {
  const since = addDays(today, -364);
  const periods = byStart(data.periods.filter((p) => p.profileId === profile.id && p.start <= today));
  const logs = data.logs.filter((l) => l.profileId === profile.id && l.date >= since && l.date <= today);
  // Hormones make the gaps say little, so they are left out.
  const gaps: Value[] = profile.hormonal ? [] : periods.flatMap((p, i) => {
    const next = periods[i + 1];
    return next && next.start >= since && !touchesPregnancy(p.start, next.start, profile.pastPregnancies)
      ? [{ date: next.start, value: diffDays(next.start, p.start) }] : [];
  });
  const bleed: Value[] = periods.filter((p) => p.start >= since).flatMap((p) => {
    const end = p.end ?? p.bleedThrough;
    return end ? [{ date: p.start, value: diffDays(end, p.start) + 1 }] : [];
  });
  const ids = [...new Set<string>(logs.flatMap((l) => [...l.symptoms, ...(l.custom ?? [])]))];
  const months = [...new Set(logs.map((l) => l.date.slice(0, 7)))].sort().slice(-6);
  const symptoms = ids
    .map((id) => {
      const noted = logs.filter((l) => [...l.symptoms, ...(l.custom ?? [])].includes(id as never));
      return { id, total: noted.length, rows: months.map((m) => ({ date: m, value: noted.filter((l) => l.date.startsWith(m)).length })) };
    })
    .sort((a, b) => b.total - a.total);
  const nights = logs.flatMap((l) => (l.sleepH === undefined ? [] : [l.sleepH]));
  return {
    gaps, bleed, symptoms,
    sleep: nights.length ? Math.round((nights.reduce((a, b) => a + b, 0) / nights.length) * 10) / 10 : undefined,
    lastBleed: bleedingDays(profile, data.periods, data.logs).filter((d) => d <= today).at(-1),
  };
}
