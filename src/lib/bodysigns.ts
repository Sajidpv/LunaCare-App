/*
 * Body signs: pure logic. It records and counts; it never combines signs into a verdict,
 * a score or a risk. Thresholds for irregular cycles: 2023 international PCOS guideline
 * (Teede et al., doi:10.1210/clinem/dgad463), rule 1.1.1. SPEC §4.7 flags are separate.
 */
import { isMinor } from './age';
import { periodsSinceRestart, touchesPregnancy } from './cycle/common';
import { addDays, diffDays, weekday } from './dates';
import {
  SIGNS, type AppData, type CheckIn, type ISODate, type Period, type Profile, type SignId,
} from './types';

export const SUMMARY_WEEKS = 12;

/** A birth date under 18 decides. Unknown age counts as under 18 once the module has been opened. */
export const isTeen = (profile: Profile, today: ISODate): boolean =>
  profile.stage === 'firstPeriods' || isMinor(profile, today) ||
  (!!profile.bodySigns && profile.bodySigns.adult !== true);

/** The Monday that starts the week of `date`. */
export const weekStartOf = (date: ISODate): ISODate => addDays(date, -((weekday(date) + 6) % 7));

export type Mode = 'off' | 'adult' | 'teen' | 'pregnant';

export interface Content {
  mode: Mode;
  signs: SignId[];
  meals: boolean;
  weight: boolean;
  waist: boolean;
  /** Food and Movement pages (adult content only). */
  plans: boolean;
}

export function visibleContent(profile: Profile, today: ISODate): Content {
  const none = { signs: [] as SignId[], meals: false, weight: false, waist: false, plans: false };
  const b = profile.bodySigns;
  if (!b?.enabled) return { mode: 'off', ...none };
  if (profile.stage === 'pregnant') return { mode: 'pregnant', ...none };
  if (isTeen(profile, today)) return { mode: 'teen', ...none, signs: ['acne', 'hairGrowth'] };
  return {
    mode: 'adult',
    signs: SIGNS.filter((s) => b.track.includes(s)),
    meals: true,
    weight: b.showWeight,
    waist: b.showWaist,
    plans: true,
  };
}

export interface CycleFacts {
  /** Counts are hidden while on hormonal contraception. */
  hormonal: boolean;
  cycles: number; // cycles that ended in the last 12 months
  longest?: number;
  under21: number;
  over35: number;
  sinceLast?: number;
  /** Logs go back 12 months or more, so "fewer than 8 in a year" can be shown. */
  fullYear: boolean;
}

export function cycleFacts(allPeriods: Period[], profile: Profile, today: ISODate): CycleFacts {
  const periods = periodsSinceRestart(
    allPeriods.filter((p) => p.profileId === profile.id), profile,
  ).filter((p) => p.start <= today);
  const yearAgo = addDays(today, -365);
  const lengths: number[] = [];
  for (let i = 0; i + 1 < periods.length; i++) {
    const [a, b] = [periods[i], periods[i + 1]];
    if (b.start <= yearAgo || a.excludeCycle) continue;
    if (touchesPregnancy(a.start, b.start, profile.pastPregnancies)) continue;
    lengths.push(diffDays(b.start, a.start));
  }
  const last = periods.at(-1);
  return {
    hormonal: profile.hormonal,
    cycles: lengths.length,
    longest: lengths.length ? Math.max(...lengths) : undefined,
    under21: lengths.filter((l) => l < 21).length,
    over35: lengths.filter((l) => l > 35).length,
    sinceLast: last ? diffDays(today, last.start) : undefined,
    fullYear: !!periods[0] && periods[0].start <= yearAgo,
  };
}

/** Minutes of exercise ticks in the week that starts on `weekStart`. */
export function tickMinutes(data: AppData, profileId: string, weekStart: ISODate): number {
  const end = addDays(weekStart, 6);
  const exercise = new Set(
    data.routines.filter((r) => r.profileId === profileId && r.kind === 'exercise').map((r) => r.id),
  );
  return data.ticks
    .filter((t) => exercise.has(t.itemId) && t.date >= weekStart && t.date <= end)
    .reduce((sum, t) => sum + (t.minutes ?? 0), 0);
}

export interface Week {
  start: ISODate;
  checkIn?: CheckIn;
  listMinutes: number;
  /** Check-in minutes + daily-list minutes, each counted once. Undefined if neither. */
  movement?: number;
  sleepH?: number; // average of the days logged
  moodDays: number; // days with low, irritable or anxious logged
  weightKg?: number; // latest in the week
}

/** The last 12 weeks, oldest first. Blank weeks stay blank. */
export function summary(data: AppData, profileId: string, today: ISODate): Week[] {
  const current = weekStartOf(today);
  return Array.from({ length: SUMMARY_WEEKS }, (_, i): Week => {
    const start = addDays(current, -7 * (SUMMARY_WEEKS - 1 - i));
    const end = addDays(start, 6);
    const checkIn = data.checkins.find((c) => c.profileId === profileId && c.weekStart === start);
    const logs = data.logs
      .filter((l) => l.profileId === profileId && l.date >= start && l.date <= end)
      .sort((a, b) => a.date.localeCompare(b.date));
    const sleep = logs.flatMap((l) => (l.sleepH === undefined ? [] : [l.sleepH]));
    const listMinutes = tickMinutes(data, profileId, start);
    return {
      start,
      checkIn,
      listMinutes,
      movement:
        checkIn?.otherMin === undefined && !listMinutes ? undefined : (checkIn?.otherMin ?? 0) + listMinutes,
      sleepH: sleep.length
        ? Math.round((sleep.reduce((a, b) => a + b, 0) / sleep.length) * 10) / 10
        : undefined,
      moodDays: logs.filter((l) => l.moods.some((m) => m === 'low' || m === 'irritable' || m === 'anxious'))
        .length,
      weightKg: logs.flatMap((l) => (l.weightKg === undefined ? [] : [l.weightKg])).at(-1),
    };
  });
}
