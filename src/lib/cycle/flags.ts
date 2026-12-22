/*
 * Sources. Adult ranges are from FIGO 2018 (Munro, Critchley, Fraser, Int J Gynaecol
 * Obstet 143:393–408, doi:10.1002/ijgo.12666): frequency 24–38 days, duration ≤ 8 days,
 * shortest-to-longest variation ≤ 7–9 days. Adolescent ranges are from ACOG Committee
 * Opinion 651 (2015): 21–45 days, ≤ 7 days, evaluate at 90 days without a period, a pad
 * or tampon every 1–2 hours, no menarche by 15. The "≥ 2 of 6" counts, flags 6–7 and the
 * pain rule are product choices to avoid alarm, not clinical criteria.
 *
 * A gynaecologist should review these rules before public release.
 */
import { addDays, diffDays, toDay } from '../dates';
import type { DayLog, ISODate, Period, Profile } from '../types';
import { byStart, drawnEndDay, periodsSinceRestart, touchesPregnancy } from './common';
import { engine } from './hook';
import { periodLength } from './estimate';
import { longGap } from './gap';

export type FlagId =
  | 'cycleLength' | 'variation' | 'noPeriod' | 'longBleeding'
  | 'soaking' | 'severePain' | 'spotting' | 'pregnancyBleeding' | 'afterTwelve' | MethodFlag;
/** Their words come with the contraception strings. */
export const METHOD_FLAGS = ['strings', 'coilSigns', 'ectopic', 'bleedAfterSex', 'chhayaLate', 'device'] as const;
type MethodFlag = (typeof METHOD_FLAGS)[number];

/** mention: "Worth mentioning to a doctor". soon: "See a doctor soon". now: contact now. */
export type FlagLevel = 'mention' | 'soon' | 'now';

export interface Flag {
  id: FlagId;
  level: FlagLevel;
  /** Changes only when the underlying data changes, so a dismissed flag can return. */
  signature: string;
}

export function flags(
  profile: Profile,
  allPeriods: Period[],
  allLogs: DayLog[],
  today: ISODate,
): Flag[] {
  const periods = byStart(allPeriods.filter((p) => p.profileId === profile.id));
  const logs = allLogs
    .filter((l) => l.profileId === profile.id && l.date <= today)
    .sort((a, b) => a.date.localeCompare(b.date));
  const out: Flag[] = [];
  const add = (id: FlagId, level: FlagLevel, signature: string) =>
    out.push({ id, level, signature });

  const intervals: { start: ISODate; length: number }[] = [];
  for (let i = 0; i + 1 < periods.length; i++) {
    const [a, b] = [periods[i], periods[i + 1]];
    if (a.excludeCycle || touchesPregnancy(a.start, b.start, profile.pastPregnancies)) continue;
    if (engine.m?.touchesMethod(profile, a.start, b.start)) continue;
    intervals.push({ start: a.start, length: diffDays(b.start, a.start) });
  }
  const recent = intervals.slice(-6);
  const pregnant = profile.stage === 'pregnant';

  // In perimenopause change is expected, so the two cycle-length rules are off.
  const peri = !!profile.peri?.on && profile.stage === 'cycling';
  const gap = peri ? longGap(profile, allPeriods, logs, today) : undefined;
  if (gap && profile.peri!.confirmedGap === gap.to) add('afterTwelve', profile.hormonal ? 'mention' : 'soon', gap.to);

  const method = pregnant ? undefined : engine.m?.methodState(profile, periods, today);
  const id = method?.use.method;
  // Chhaya and breastfeeding move dates on their own, so the length rules say nothing.
  const own = id !== 'chhaya' && id !== 'lam';
  if (!profile.hormonal && !pregnant) {
    const [lo, hi] = profile.stage === 'firstPeriods' ? [21, 45] : [24, 38];
    const outside = recent.filter((i) => i.length < lo || i.length > hi);
    if (own && !peri && outside.length >= 2) add('cycleLength', 'mention', outside.map((i) => i.start).join());

    if (own && !peri && profile.stage === 'cycling' && recent.length >= 4) {
      const lengths = recent.map((i) => i.length);
      const [min, max] = [Math.min(...lengths), Math.max(...lengths)];
      if (max - min > 9) add('variation', 'mention', `${min}-${max}`);
    }

    const last = periodsSinceRestart(periods, profile).at(-1);
    const dated = !method || method.period === 'cycle';
    if (own && dated && last && diffDays(today, last.start) > 90) add('noPeriod', peri ? 'mention' : 'soon', last.start);
  }

  const limit = profile.stage === 'firstPeriods' ? 7 : 8;
  const long = periods.slice(-6).filter((p) => {
    const confirmed = p.end ?? p.bleedThrough;
    return confirmed !== undefined && diffDays(confirmed, p.start) + 1 > limit;
  });
  if (long.length) {
    add('longBleeding', long.length >= 2 ? 'soon' : 'mention', long.map((p) => p.start).join());
  }

  const soakingSince = periods.length >= 2 ? periods[periods.length - 2].start : addDays(today, -90);
  const soaking = logs.filter((l) => l.soaking && l.date >= soakingSince);
  if (soaking.length) add('soaking', 'soon', soaking[soaking.length - 1].date);

  const cycles = periods.slice(-3).map((p, i, list) => ({ from: p.start, before: list[i + 1]?.start }));
  const painful = cycles.filter((c) =>
    logs.some((l) => l.pain === 3 && l.date >= c.from && (!c.before || l.date < c.before)),
  );
  if (painful.length >= 2) add('severePain', 'mention', painful.map((c) => c.from).join());

  const p = periodLength(periods, profile);
  const spotting = logs.filter(
    (l) =>
      l.flow === 'spotting' &&
      diffDays(today, l.date) < 60 &&
      !engine.m?.settling(profile, l.date) &&
      !periods.some((x) => l.date >= x.start && toDay(l.date) <= drawnEndDay(x, p, today)),
  );
  if (!pregnant && spotting.length >= 3) {
    add('spotting', 'mention', spotting[spotting.length - 1].date);
  }

  if (pregnant) {
    const since = profile.pregnancy?.startedOn ?? addDays(profile.createdAt.slice(0, 10), -1);
    const bleeding = logs.filter((l) => l.date >= since && l.flow && l.flow !== 'none');
    const started = periods.filter((x) => x.start >= since);
    const dates = [...bleeding.map((l) => l.date), ...started.map((x) => x.start)].sort();
    if (dates.length) add('pregnancyBleeding', 'now', dates[dates.length - 1]);
  }

  engine.m?.methodFlags(profile, allPeriods.filter((p) => p.profileId === profile.id), logs, today, add);

  return out;
}

export const visibleFlags = (list: Flag[], dismissed: Profile['dismissed']) =>
  list.filter((f) => dismissed[`flag:${f.id}`] !== f.signature);
