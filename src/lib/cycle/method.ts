/*
 * What the contraception method does to estimates (SPEC-CONTRA §2, §3, §6). Pure.
 * Loaded only for people with a method record (see hook.ts).
 */
import { addDays, addMonths, diffDays } from '../dates';
import type { ReasonId } from '../health';
import type { DayLog, ISODate, KitItem, MethodId, MethodUse, Period, Profile } from '../types';
import type { FlagId, FlagLevel } from './flags';
import { engine } from './hook';
import * as self from './method';
import { status } from './status';

export type MethodPhase = 'starting' | 'on' | 'late' | 'lapsed' | 'unconfirmed';
export type PeriodKind = 'cycle' | 'break' | 'none';
export type ChanceKind = 'levels' | 'cycleOnly' | 'line' | 'hidden';

export const HORMONAL: readonly MethodId[] = ['pillCombined', 'pillPop', 'pillUnsure', 'injection', 'implant', 'ius', 'patch', 'ring'];
export const PILLS: readonly MethodId[] = ['pillCombined', 'pillPop', 'pillUnsure'];
export const IUDS: readonly MethodId[] = ['ius', 'copper'];
/** Cycles that touch these say nothing about her own cycle. */
const CHANGES_CYCLE: readonly MethodId[] = [...HORMONAL, 'lam', 'chhaya'];

/** Methods from before the last pregnancy are over, whether or not she said so. */
const restart = (profile: Profile) => profile.pastPregnancies.reduce((max, p) => (p.to > max ? p.to : max), '');

export const currentUse = (profile: Profile): MethodUse | undefined =>
  profile.contra?.uses.find((u) => !u.end && u.start >= restart(profile));

const changing = (profile: Profile) => profile.contra?.uses.filter((u) => CHANGES_CYCLE.includes(u.method)) ?? [];

/** True if the cycle from `from` to `to` overlaps such a method, or its first week off it. */
export const touchesMethod = (profile: Profile, from: ISODate, to: ISODate) =>
  changing(profile).some((u) => to > u.start && (!u.end || from <= addDays(u.end, 7)));

/** A bleed while on a hormonal method, or breastfeeding, is not a period of her own cycle. */
export const isMethodBleed = (profile: Profile, date: ISODate) =>
  profile.contra?.uses.some(
    (u) => HORMONAL.includes(u.method) && date >= u.start && (!u.end || date <= addDays(u.end, 7)),
  ) ?? false;

/** Stopped such a method and no period of her own since: no dates and no levels yet. */
export function afterStop(profile: Profile, periods: Period[]): boolean {
  const now = currentUse(profile)?.method;
  if (now && HORMONAL.includes(now)) return false;
  const from = restart(profile);
  const stopped = changing(profile).filter((u) => u.end && u.end >= from).map((u) => u.end!).sort().at(-1);
  return !!stopped && !periods.some((p) => p.start > addDays(stopped, 7));
}

/** The pack she linked, or else her only contraception pack. */
export function packOf(use: MethodUse, items: KitItem[]) {
  const packs = items.filter((i) => i.when === 'pack' && !i.archived);
  return packs.find((i) => use.itemIds?.includes(i.id)) ?? (packs.length === 1 ? packs[0] : undefined);
}

/** Days of each 28 with a bleed expected, and the day the count starts. */
function breakDays(use: MethodUse, items: KitItem[]) {
  if (use.method === 'patch' || use.method === 'ring') return { start: use.start, days: 7 };
  const item = packOf(use, items);
  const days = item?.pack?.type === '21' ? 7 : item?.pack?.type === '28' ? (item.pack.inactive ?? 0) : 0;
  return days && item?.start ? { start: item.start, days } : undefined;
}

export function periodKind(use: MethodUse | undefined, periods: Period[], items: KitItem[] = []): PeriodKind {
  switch (use?.method) {
    case 'patch':
    case 'ring':
      return 'break';
    case 'pillCombined':
      return breakDays(use, items) ? 'break' : 'none';
    case 'lam':
      return periods.some((p) => p.start >= use.start) ? 'cycle' : 'none';
    default:
      return use && HORMONAL.includes(use.method) ? 'none' : 'cycle';
  }
}

export const shotDue = (use: MethodUse) => use.due ?? addMonths(use.shots?.at(-1) ?? use.start, 3);
/** Days after the due date on which the injection may still be given. */
export const shotGrace = (use: MethodUse) => (use.kind === 'antara' ? 28 : 0);

function phase(use: MethodUse, periods: Period[], today: ISODate): MethodPhase {
  switch (use.method) {
    case 'injection': {
      const late = diffDays(today, shotDue(use));
      if (late > shotGrace(use)) return 'lapsed';
      if (late > 0) return 'late';
      break;
    }
    case 'implant':
    case 'ius':
    case 'copper':
      if (use.replaceBy && today > use.replaceBy) return 'lapsed';
      break;
    case 'lam':
      if (use.checked || periodKind(use, periods) === 'cycle' || (use.birth && today >= addMonths(use.birth, 6))) return 'lapsed';
      if (!use.birth) return 'unconfirmed';
      break;
    case 'sterilF':
    case 'sterilM':
      return use.confirmed ? 'on' : 'unconfirmed';
    case 'none':
    case 'other':
      return 'on';
  }
  return diffDays(today, use.start) < 7 ? 'starting' : 'on';
}

function chanceKind(use: MethodUse, state: MethodPhase, period: PeriodKind): ChanceKind {
  switch (use.method) {
    case 'none':
    case 'withdrawal':
    case 'condom':
    case 'fertilityAware':
      return 'levels';
    case 'chhaya':
    case 'other':
      return 'hidden';
    case 'lam':
      return period === 'cycle' ? 'levels' : 'hidden';
    case 'sterilF':
    case 'sterilM':
      return state === 'unconfirmed' ? 'levels' : 'cycleOnly';
    case 'copper':
      return state === 'lapsed' ? 'hidden' : 'cycleOnly';
    default:
      return state === 'lapsed' ? 'hidden' : 'line';
  }
}

export interface MethodNow {
  use: MethodUse;
  state: MethodPhase;
  period: PeriodKind;
  chance: ChanceKind;
  /** The break going on, or the next one. */
  break?: { from: ISODate; to: ISODate };
}

export function methodState(profile: Profile, periods: Period[], today: ISODate, items: KitItem[] = []): MethodNow | undefined {
  const use = currentUse(profile);
  if (!use) return undefined;
  const period = periodKind(use, periods, items);
  const state = phase(use, periods, today);
  const found = period === 'break' ? breakDays(use, items) : undefined;
  let window: MethodNow['break'];
  if (found) {
    const day = ((diffDays(today, found.start) % 28) + 28) % 28; // 0-based
    const from = addDays(today, 28 - found.days - day);
    window = { from, to: addDays(from, found.days - 1) };
  }
  return { use, state, period, chance: chanceKind(use, state, period), break: window };
}

/** Spotting is usual while a new method settles (product choice). */
export const settling = (profile: Profile, date: ISODate) =>
  profile.contra?.uses.some(
    (u) => date >= u.start && (IUDS.includes(u.method) || HORMONAL.includes(u.method)) &&
      date < addMonths(u.start, IUDS.includes(u.method) ? 6 : 3),
  ) ?? false;

/** The flags that only a method brings. `logs` are hers, oldest first, up to today. */
export function methodFlags(
  profile: Profile, periods: Period[], logs: DayLog[], today: ISODate,
  add: (id: FlagId, level: FlagLevel, signature: string) => void,
) {
  const pregnant = profile.stage === 'pregnant';
  const method = pregnant ? undefined : methodState(profile, periods, today);
  const last = periods.map((p) => p.start).sort().at(-1);
  if (method?.use.method === 'chhaya' && last && diffDays(today, last) > (profile.typicalCycle ?? 28) + 15) add('chhayaLate', 'soon', last);

  const use = currentUse(profile);
  const within = (days: number) => logs.filter((l) => diffDays(today, l.date) < days);
  const latest = (list: DayLog[]) => list[list.length - 1]?.date;
  const sex = latest(within(90).filter((l) => l.effects?.includes('bleedAfterSex')));
  if (sex) add('bleedAfterSex', 'mention', sex);

  const device = (m?: string) => !!m && (IUDS as readonly string[]).concat('implant', 'sterilF', 'sterilM').includes(m);
  // Pregnancy ends the pause on reminders, not the need to tell the doctor.
  const before = profile.contra?.uses.at(-1);
  if (pregnant && before && device(before.method)) add('device', 'now', before.id);

  if (!pregnant && use && IUDS.includes(use.method)) {
    const string = latest(within(60).filter((l) => l.date >= use.start && l.effects?.some((e) => e === 'strings' || e === 'cameOut')));
    if (string) add('strings', 'soon', string);
    const signs = latest(within(7).filter((l) => l.pain === 3 || l.effects?.some((e) => e === 'fever' || e === 'smellyDischarge')));
    if (signs) add('coilSigns', 'now', signs);
  }
  if (!pregnant && use && device(use.method)) {
    const sign = latest(within(7).filter((l) => (l.pain ?? 0) >= 2 || l.symptoms.includes('pelvicPain') || l.flow === 'spotting'));
    const asked = profile.dismissed.couldPregnant;
    const late = method?.period === 'none'
      // With no dates to be late for, only her own "yes" counts.
      ? !!asked && diffDays(today, asked) < 14
      : ['late', 'lapsed'].includes(status(periods, profile, today).kind);
    if (sign && late) add('ectopic', 'now', sign);
  }

}

/** The rules the health card lists as checked. */
export function methodRules(profile: Profile, list: ReasonId[]): ReasonId[] {
  const use = currentUse(profile);
  if (!use) return list;
  let out = list;
  if (use.method === 'chhaya' || use.method === 'lam') out = out.filter((r) => !['cycleLength', 'variation', 'noPeriod'].includes(r));
  if (use.method === 'chhaya') out.push('chhayaLate');
  if (periodKind(use, []) !== 'cycle') out = out.filter((r) => r !== 'noPeriod');
  if (IUDS.includes(use.method)) out = [...out, 'strings', 'coilSigns'];
  if ([...IUDS, 'implant', 'sterilF', 'sterilM'].includes(use.method)) out = [...out, 'ectopic', 'bleedAfterSex'];
  return out;
}

engine.m = self;
