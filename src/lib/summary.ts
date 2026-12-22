/* Facts for the doctor summary. Records only: nothing here judges or diagnoses. */
import { isMinor } from './age';
import { cycleFacts, isTeen, summary, visibleContent } from './bodysigns';
import { periChanges } from './changes';
import { byStart, drawnEndDay, touchesPregnancy } from './cycle/common';
import { periodLength } from './cycle/estimate';
import { flags, type Flag } from './cycle/flags';
import { addDays, diffDays, fromDay, toDay } from './dates';
import {
  FLOWS, SYMPTOMS, type AppData, type DayLog, type Flow, type ISODate, type Level, type Profile,
  type SignId,
} from './types';

export interface SummaryOptions {
  measures: boolean;
  notes: boolean;
  intimacy: boolean;
  list: boolean;
  signs: boolean;
  signWeight: boolean;
  signWaist: boolean;
  /** The pill pack is left out unless she ticks it. */
  pill?: boolean;
  peri?: boolean;
  cup?: boolean;
  contra?: boolean;
}

export const NO_EXTRAS: SummaryOptions = {
  measures: false, notes: false, intimacy: false, list: false, signs: false, signWeight: false,
  signWaist: false,
};

export interface CycleRow {
  start: ISODate;
  length?: number;
  bleeding?: number;
  flow?: Flow;
  pain?: 0 | 1 | 2 | 3;
}

export function doctorSummary(
  data: AppData,
  profile: Profile,
  today: ISODate,
  options: SummaryOptions,
) {
  const periods = byStart(data.periods.filter((p) => p.profileId === profile.id && p.start <= today));
  const logs = data.logs
    .filter((l) => l.profileId === profile.id && l.date <= today)
    .sort((a, b) => a.date.localeCompare(b.date));
  const p = periodLength(periods, profile);
  const recent = periods.slice(-6);

  const rows: CycleRow[] = recent.map((period) => {
    const next = periods[periods.indexOf(period) + 1];
    const inCycle = logs.filter((l) => l.date >= period.start && (!next || l.date < next.start));
    const flows = inCycle.flatMap((l) => (l.flow && l.flow !== 'none' ? [FLOWS.indexOf(l.flow)] : []));
    const pains = inCycle.flatMap((l) => (l.pain === undefined ? [] : [l.pain]));
    const end = period.end ?? period.bleedThrough;
    const gap = next && !touchesPregnancy(period.start, next.start, profile.pastPregnancies);
    return {
      start: period.start,
      length: gap ? diffDays(next.start, period.start) : undefined,
      bleeding: end
        ? diffDays(end, period.start) + 1
        : next ? undefined : diffDays(fromDay(drawnEndDay(period, p, today)), period.start) + 1,
      flow: flows.length ? FLOWS[Math.max(...flows)] : undefined,
      pain: pains.length ? (Math.max(...pains) as 0 | 1 | 2 | 3) : undefined,
    };
  });

  const since = recent[0]?.start ?? addDays(today, -180);
  const covered = logs.filter((l) => l.date >= since);
  const lengths = rows.flatMap((r) => (r.length ? [r.length] : []));
  const collect = <T>(read: (l: DayLog) => T | undefined) =>
    covered.flatMap((l) => {
      const value = read(l);
      return value === undefined ? [] : [{ date: l.date, value }];
    });
  const noWeight = isTeen(profile, today) || profile.stage === 'pregnant';

  let listed: { exercise: number; medicines: { name: string; times: string[] }[] } | undefined;
  if (options.list) {
    const from = addDays(today, -89);
    const exercise = new Set(
      data.routines.filter((r) => r.profileId === profile.id && r.kind === 'exercise').map((r) => r.id),
    );
    listed = {
      exercise: data.ticks
        .filter((t) => exercise.has(t.itemId) && t.date >= from && t.date <= today)
        .reduce((sum, t) => sum + (t.minutes ?? 0), 0),
      medicines: data.items
        .filter((m) => m.profileId === profile.id && m.kind === 'medicine' && (options.pill || m.when !== 'pack'))
        .map((m) => ({
          name: m.name,
          times: logs
            .filter((l) => l.date >= from)
            .flatMap((l) => l.doses.filter((d) => d.itemId === m.id && !d.skipped).map((d) => d.at ?? d.time)),
        }))
        .filter((m) => m.times.length),
    };
  }

  const content = visibleContent(profile, today);
  let signs;
  if (options.signs && (content.mode === 'adult' || content.mode === 'teen')) {
    const facts = cycleFacts(data.periods, profile, today);
    const mine = data.checkins
      .filter((c) => c.profileId === profile.id && c.weekStart <= today)
      .sort((a, b) => a.weekStart.localeCompare(b.weekStart));
    const levels = content.signs.flatMap((sign: SignId) => {
      const seen = mine.flatMap((c) =>
        c.signs[sign] === undefined ? [] : [{ week: c.weekStart, level: c.signs[sign] as Level }],
      );
      if (!seen.length) return [];
      return [{
        sign,
        latest: seen[seen.length - 1].level,
        highest: Math.max(...seen.map((s) => s.level)) as Level,
        first: seen.find((s) => s.level > 0)?.week,
      }];
    });
    const weeks = summary(data, profile.id, today);
    const average = (values: number[]) =>
      values.length
        ? Math.round((values.reduce((a, b) => a + b, 0) / values.length) * 10) / 10
        : undefined;
    signs = {
      teen: content.mode === 'teen',
      facts,
      levels,
      sleep: average(weeks.flatMap((w) => (w.sleepH === undefined ? [] : [w.sleepH]))),
      movement: average(weeks.flatMap((w) => (w.movement === undefined ? [] : [w.movement]))),
      weight:
        content.weight && options.signWeight
          ? weeks.flatMap((w) => (w.weightKg === undefined ? [] : [{ date: w.start, value: w.weightKg }]))
          : [],
      waist:
        content.waist && options.signWaist
          ? mine.flatMap((c) => (c.waistCm === undefined ? [] : [{ date: c.weekStart, value: c.waistCm }])).slice(-12)
          : [],
      told: profile.bodySigns?.told,
    };
  }

  return {
    lastStart: periods.at(-1)?.start,
    rows,
    range: lengths.length ? { min: Math.min(...lengths), max: Math.max(...lengths) } : undefined,
    symptoms: [...new Set<string>([...SYMPTOMS, ...covered.flatMap((l) => l.custom ?? [])])].map((symptom) => ({
      symptom,
      days: covered.filter((l) => [...l.symptoms, ...(l.custom ?? [])].includes(symptom)).length,
    }))
      .filter((s) => s.days)
      .sort((a, b) => b.days - a.days),
    medicines: data.items.filter(
      (m) => m.profileId === profile.id && m.kind === 'medicine' && !m.archived && (options.pill || m.when !== 'pack'),
    ),
    mucus: options.measures && profile.bodyNotes?.mucus ? collect((l) => l.mucus) : [],
    basal: options.measures && !!profile.bodyNotes?.basal && covered.some((l) => l.basal),
    cupTotals: options.cup
      ? [...data.ticks.filter((t) => t.profileId === profile.id && t.amountMl !== undefined && t.date >= since && t.date <= today)
          .reduce((m, t) => m.set(t.date, (m.get(t.date) ?? 0) + t.amountMl!), new Map<string, number>())]
          .sort(([a], [b]) => a.localeCompare(b)).map(([date, value]) => ({ date, value }))
      : [],
    peri: options.peri && profile.peri?.on ? periChanges(data, profile, today) : undefined,
    temps: options.measures ? collect((l) => l.tempC) : [],
    weights: options.measures && !noWeight ? collect((l) => l.weightKg) : [],
    notes: options.notes ? collect((l) => l.note) : [],
    intimacy:
      options.intimacy && profile.showIntimacy && profile.stage !== 'firstPeriods' && !isMinor(profile, today)
        ? covered.filter((l) => l.intimacy || l.sex?.broke || l.ec).map((l) => ({ date: l.date, value: { intimacy: l.intimacy, broke: l.sex?.broke, ec: l.ec } }))
        : [],
    // Its own tick, off each time; the method's effects go with it.
    contra: options.contra && profile.stage !== 'firstPeriods' && !isMinor(profile, today)
      ? { uses: profile.contra?.uses ?? [], effects: covered.filter((l) => l.effects?.length).map((l) => ({ date: l.date, value: l.effects! })) }
      : undefined,
    flags: flags(profile, data.periods, data.logs, today) as Flag[],
    listed,
    signs,
    /** Days covered, for headings. */
    since: fromDay(toDay(since)),
  };
}
