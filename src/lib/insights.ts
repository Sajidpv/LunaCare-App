/* Counts and averages of what was logged. Nothing is related to anything else. */
import { byStart, periodsSinceRestart, touchesPregnancy } from './cycle/common';
import { addDays, diffDays } from './dates';
import { MOODS, SYMPTOMS, type AppData, type DayLog, type ISODate, type Profile } from './types';

const FLOW_LEVEL = { none: 0, spotting: 1, light: 2, medium: 3, heavy: 4 } as const;
export const average = (values: number[]) =>
  values.length ? Math.round((values.reduce((a, b) => a + b, 0) / values.length) * 10) / 10 : undefined;

const logsOf = (data: AppData, profileId: string, today: ISODate) =>
  data.logs.filter((l) => l.profileId === profileId && l.date <= today);

/** The last 12 completed cycles and recorded period lengths, oldest first. */
export function lengths(data: AppData, profile: Profile) {
  const periods = periodsSinceRestart(data.periods.filter((p) => p.profileId === profile.id), profile);
  const cycle = periods.flatMap((p, i) => {
    const next = periods[i + 1];
    if (!next || p.excludeCycle || touchesPregnancy(p.start, next.start, profile.pastPregnancies)) return [];
    const value = diffDays(next.start, p.start);
    return value >= 15 && value <= 90 ? [{ date: p.start, value }] : [];
  });
  const period = periods.flatMap((p) => (p.end ? [{ date: p.start, value: diffDays(p.end, p.start) + 1 }] : []));
  return { cycle: cycle.slice(-12), period: period.slice(-12) };
}

/** Average noted pain (0–3) or flow (0–4) on each of the first `days` days of a cycle. */
export function byCycleDay(data: AppData, profile: Profile, today: ISODate, read: 'pain' | 'flow', days = 8) {
  const periods = byStart(data.periods.filter((p) => p.profileId === profile.id));
  const logs = logsOf(data, profile.id, today);
  return Array.from({ length: days }, (_, i) => {
    const values = periods.flatMap((p, n) => {
      const date = addDays(p.start, i);
      const next = periods[n + 1];
      if (next && date >= next.start) return [];
      const log = logs.find((l) => l.date === date);
      const value = read === 'pain' ? log?.pain : log?.flow && FLOW_LEVEL[log.flow];
      return value === undefined ? [] : [value];
    });
    return { day: i + 1, value: average(values), count: values.length };
  });
}

/** How many of the last 90 days each mood or symptom was noted on, most first. */
export function frequency(data: AppData, profile: Profile, today: ISODate, read: 'moods' | 'symptoms') {
  const since = addDays(today, -89);
  const logs = logsOf(data, profile.id, today).filter((l) => l.date >= since);
  const ids: readonly string[] = read === 'moods' ? MOODS : SYMPTOMS;
  const noted = (l: DayLog): string[] => (read === 'symptoms' ? [...l.symptoms, ...(l.custom ?? [])] : l.moods);
  const all = [...new Set([...ids, ...logs.flatMap(noted)])];
  return all
    .map((id) => ({ id, value: logs.filter((l) => noted(l).includes(id)).length }))
    .filter((x) => x.value > 0)
    .sort((a, b) => b.value - a.value);
}

const lastDays = (today: ISODate, n: number) => Array.from({ length: n }, (_, i) => addDays(today, i + 1 - n));

export function sleep(data: AppData, profile: Profile, today: ISODate) {
  const logs = logsOf(data, profile.id, today);
  return lastDays(today, 14).map((date) => ({ date, value: logs.find((l) => l.date === date)?.sleepH }));
}

/** Doses marked taken or skipped, and list entries, on each of the last 14 days. */
export function habits(data: AppData, profile: Profile, today: ISODate) {
  const logs = logsOf(data, profile.id, today);
  return lastDays(today, 14).map((date) => {
    const doses: DayLog['doses'] = logs.find((l) => l.date === date)?.doses ?? [];
    return {
      date,
      taken: doses.filter((d) => !d.skipped).length,
      skipped: doses.filter((d) => d.skipped).length,
      list: data.ticks.filter((x) => x.profileId === profile.id && x.date === date).length,
    };
  });
}

export function energy(data: AppData, profile: Profile, today: ISODate) {
  const since = addDays(today, -89);
  const logs = logsOf(data, profile.id, today).filter((l) => l.date >= since);
  return ([1, 2, 3] as const)
    .map((level) => ({ id: String(level), value: logs.filter((l) => l.energy === level).length }))
    .filter((x) => x.value > 0)
    .sort((a, b) => b.value - a.value);
}
