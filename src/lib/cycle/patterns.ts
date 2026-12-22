import { diffDays } from '../dates';
import { SYMPTOMS, type DayLog, type Period, type Profile, type SymptomId } from '../types';
import { byStart, median, roundHalfUp, touchesPregnancy } from './common';

export interface Pattern {
  symptom: SymptomId;
  fromDay: number;
  toDay: number;
  inCycles: number;
  ofCycles: number;
}

/** The densest run of days (gaps of up to 2 allowed); earliest wins a tie. */
function mainRun(days: number[]): [number, number] {
  const runs: number[][] = [];
  for (const day of days) {
    const run = runs.at(-1);
    if (run && day - run[run.length - 1] <= 2) run.push(day);
    else runs.push([day]);
  }
  const best = runs.reduce((a, b) => (b.length > a.length ? b : a));
  return [best[0], best[best.length - 1]];
}

/** Symptoms seen in at least 2 of the last 6 completed cycles, by cycle day. */
export function symptomPatterns(profile: Profile, periods: Period[], logs: DayLog[]): Pattern[] {
  const sorted = byStart(periods.filter((p) => p.profileId === profile.id));
  const cycles: { from: string; before: string }[] = [];
  for (let i = 0; i + 1 < sorted.length; i++) {
    const [from, before] = [sorted[i].start, sorted[i + 1].start];
    if (diffDays(before, from) > 90 || touchesPregnancy(from, before, profile.pastPregnancies)) continue;
    cycles.push({ from, before });
  }
  const recent = cycles.slice(-6);
  const mine = logs
    .filter((l) => l.profileId === profile.id)
    .sort((a, b) => a.date.localeCompare(b.date));

  const patterns: Pattern[] = [];
  for (const symptom of SYMPTOMS) {
    const runs = recent.flatMap((c) => {
      const days = mine
        .filter((l) => l.date >= c.from && l.date < c.before && l.symptoms.includes(symptom))
        .map((l) => diffDays(l.date, c.from) + 1);
      return days.length ? [mainRun(days)] : [];
    });
    if (runs.length < 2) continue;
    patterns.push({
      symptom,
      fromDay: roundHalfUp(median(runs.map((r) => r[0]))),
      toDay: roundHalfUp(median(runs.map((r) => r[1]))),
      inCycles: runs.length,
      ofCycles: recent.length,
    });
  }
  return patterns.sort((a, b) => b.inCycles - a.inCycles);
}
