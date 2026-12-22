/*
 * A summary of the doctor flags (flags.ts) and the pregnancy warnings. It adds no rule of its
 * own and never says that anyone is well: it only knows what was logged.
 */
import { flags, type Flag, type FlagId, type FlagLevel } from './cycle/flags';
import { periodsSinceRestart } from './cycle/common';
import { engine } from './cycle/hook';
import { pregnancyProgress } from './cycle/pregnancy';
import { outlook } from './firstPeriod';
import { PAST_41_DAYS } from './pregnancy/weeks';
import type { AppData, ISODate, Profile } from './types';

export type HealthLevel = 'unknown' | 'clear' | FlagLevel;
export type ReasonId = FlagId | 'past41' | 'past42' | 'tightenings' | 'firstDoctor';

export interface Reason {
  id: ReasonId;
  level: FlagLevel;
  /** The entries behind it. */
  dates: ISODate[];
  /** Shortest and longest cycle, for the variation rule. */
  range?: [number, number];
}

const RANK: HealthLevel[] = ['unknown', 'clear', 'mention', 'soon', 'now'];
const dates = (f: Flag) => f.signature.split(',').filter((x) => /^\d{4}-\d{2}-\d{2}$/.test(x));

/** The rules that apply to this person. */
export function checkedRules(profile: Profile): ReasonId[] {
  if (profile.stage === 'pregnant') {
    return ['pregnancyBleeding', 'tightenings', 'past41', 'longBleeding', 'soaking', 'severePain'];
  }
  const peri = !!profile.peri?.on && profile.stage === 'cycling';
  const regular: ReasonId[] = profile.hormonal
    ? []
    : peri ? ['noPeriod'] : ['cycleLength', ...(profile.stage === 'cycling' ? (['variation'] as const) : []), 'noPeriod'];
  const list: ReasonId[] = [...(peri ? (['afterTwelve'] as const) : []), ...regular, 'longBleeding', 'soaking', 'severePain', 'spotting'];
  return engine.m?.methodRules(profile, list) ?? list;
}

export function health(data: AppData, profile: Profile, today: ISODate) {
  const reasons: Reason[] = flags(profile, data.periods, data.logs, today)
    .map((f) => ({
      id: f.id, level: f.level, dates: dates(f),
      ...(f.id === 'variation' ? { range: f.signature.split('-').map(Number) as [number, number] } : {}),
    }));
  const mine = data.periods.filter((p) => p.profileId === profile.id);
  const logs = data.logs.filter((l) => l.profileId === profile.id);

  if (profile.stage === 'pregnant') {
    const progress = profile.pregnancy ? pregnancyProgress(profile.pregnancy, today) : null;
    if (progress?.contactHospital) reasons.push({ id: 'past42', level: 'now', dates: [] });
    else if (progress?.valid && progress.ageDays >= PAST_41_DAYS) reasons.push({ id: 'past41', level: 'soon', dates: [] });
    if (data.tightenings.some((x) => x.profileId === profile.id && x.date === today && x.alert)) {
      reasons.push({ id: 'tightenings', level: 'now', dates: [today] });
    }
  }
  if (profile.stage === 'firstPeriods' && !periodsSinceRestart(mine, profile).length && outlook(profile, today).doctor.length) {
    reasons.push({ id: 'firstDoctor', level: 'mention', dates: [] });
  }

  const enough = profile.stage === 'pregnant' ? logs.length > 0 : periodsSinceRestart(mine, profile).length >= 2;
  const level = reasons.reduce<HealthLevel>(
    (worst, r) => (RANK.indexOf(r.level) > RANK.indexOf(worst) ? r.level : worst),
    enough ? 'clear' : 'unknown',
  );
  return { level, reasons };
}
