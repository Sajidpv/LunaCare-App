/* Method records, dates, and what follows unprotected sex (SPEC-CONTRA §3, §5, §6). Pure. */
import { isMinor } from './age';
import { currentUse, HORMONAL, packOf, PILLS, shotDue, shotGrace, type MethodNow } from './cycle/method';
import { estimate } from './cycle/estimate';
import { addDays, addMonths, diffDays } from './dates';
import { dueOn, packDay } from './medicines';
import type { AppData, DayLog, EffectId, ISODate, KitItem, MethodId, MethodUse, Profile, SymptomId } from './types';

/** Who may see method pages and sex notes. An unknown age is asked, never assumed. */
export function adultGate(profile: Profile, today: ISODate): 'hidden' | 'ask' | 'ok' {
  if (profile.stage === 'firstPeriods' || isMinor(profile, today)) return 'hidden';
  if (profile.birthYear !== undefined || profile.contra?.adult || profile.products?.adult) return 'ok';
  return profile.contra?.adult === false || profile.products?.adult === false ? 'hidden' : 'ask';
}

const emptyContra = { uses: [], show: false };
export const withContra = (profile: Profile, patch: Partial<NonNullable<Profile['contra']>>): Profile =>
  ({ ...profile, contra: { ...emptyContra, ...profile.contra, ...patch } });

const ended = (uses: MethodUse[], on: ISODate) =>
  uses.map((u) => (u.end ? u : { ...u, end: on > u.start ? on : u.start }));

/** One main method at a time: a new one ends the old one. */
export function setMethod(profile: Profile, use: MethodUse): Profile {
  const uses = [...ended(profile.contra?.uses ?? [], use.start), use].slice(-30);
  return { ...withContra(profile, { uses, show: true }), hormonal: HORMONAL.includes(use.method) };
}

export const stopMethod = (profile: Profile, today: ISODate): Profile =>
  ({ ...withContra(profile, { uses: ended(profile.contra?.uses ?? [], today) }), hormonal: false });

export const updateUse = (profile: Profile, use: MethodUse): Profile =>
  withContra(profile, { uses: (profile.contra?.uses ?? []).map((u) => (u.id === use.id ? use : u)) });

type LineKey = `contra.${'shotLate' | 'shotOver' | 'shotOther' | 'lamEnded' | 'pastReplace' | 'lapsed' | 'starting' | 'line' | 'lineLow' | 'sterLine' | 'condomLine' | 'less' | 'lamLine' | 'chhayaDelay' | 'askProvider'}`;

/** The line about how well it works, or what to do instead of a reassuring one. */
export function methodLine(use: MethodUse, state: MethodNow['state']): { key: LineKey; n?: number } | undefined {
  const is = (...ids: MethodId[]) => ids.includes(use.method);
  if (use.method === 'injection') {
    if (state === 'late') return { key: 'contra.shotLate' as const };
    if (state === 'lapsed') return { key: use.kind === 'antara' ? 'contra.shotOver' as const : 'contra.shotOther' as const };
  }
  if (state === 'lapsed') return { key: use.method === 'lam' ? 'contra.lamEnded' as const : is('implant', 'ius', 'copper') ? 'contra.pastReplace' as const : 'contra.lapsed' as const };
  if (is('none')) return undefined;
  if (state === 'starting') return { key: 'contra.starting' as const };
  if (is(...PILLS, 'patch', 'ring')) return { key: 'contra.line' as const, n: 9 };
  if (is('injection')) return { key: 'contra.line' as const, n: 6 };
  if (is('fertilityAware')) return { key: 'contra.line' as const, n: 24 };
  if (is('implant', 'ius', 'copper')) return { key: 'contra.lineLow' as const };
  if (is('sterilF', 'sterilM')) return { key: 'contra.sterLine' as const };
  if (is('condom')) return { key: 'contra.condomLine' as const };
  if (is('withdrawal')) return { key: 'contra.less' as const };
  if (is('lam')) return { key: 'contra.lamLine' as const };
  if (is('chhaya')) return { key: 'contra.chhayaDelay' as const };
  return { key: 'contra.askProvider' as const };
}

/** What the log sheet offers first; nothing here says the method caused it. */
export function offered(method: MethodId): { symptoms: SymptomId[]; effects: EffectId[] } {
  const give = (symptoms: SymptomId[], effects: EffectId[] = []) => ({ symptoms, effects: [...effects, 'bleedAfterSex' as const] });
  switch (method) {
    case 'copper': return give(['cramps', 'backPain'], ['strings', 'cameOut', 'smellyDischarge', 'fever']);
    case 'ius': return give(['cramps', 'headache', 'acne', 'breastTenderness'], ['strings', 'cameOut', 'smellyDischarge', 'fever']);
    case 'implant': return give(['headache', 'acne'], ['site']);
    case 'injection': return give(['headache'], ['weightUp', 'lowDrive', 'site']);
    case 'pillCombined': case 'patch': case 'ring': return give(['headache', 'nausea', 'breastTenderness']);
    case 'pillPop': case 'pillUnsure': return give(['acne']);
    default: return give([]);
  }
}

export interface ContraDate {
  what: 'shot' | 'replace' | 'check' | 'semen' | 'semenLate' | 'patchChange' | 'patchOff' | 'ringIn' | 'ringOut';
  date: ISODate;
  /** The days on which Today shows it. */
  from: ISODate;
  to: ISODate;
  /** Changes at each reminder, so that a dismissed row comes back. */
  signature: string;
}

export function contraDates(use: MethodUse | undefined, today: ISODate): ContraDate[] {
  if (!use) return [];
  const out: ContraDate[] = [];
  const add = (what: ContraDate['what'], date: ISODate, before: number, after: number, steps: number[] = []) => {
    const left = diffDays(date, today);
    const step = steps.filter((s) => left <= s).at(-1) ?? before;
    out.push({ what, date, from: addDays(date, -before), to: addDays(date, after), signature: `${date}:${step}` });
  };
  if (use.method === 'injection') add('shot', shotDue(use), 14, shotGrace(use), [14, 3, 0]);
  if (use.replaceBy && ['implant', 'ius', 'copper'].includes(use.method)) add('replace', use.replaceBy, 60, 0, [60, 7]);
  if (use.method === 'copper' && !use.checked) add('check', addDays(use.start, 42), 7, 30);
  if (use.method === 'sterilF') {
    add('check', addDays(use.start, 7), 3, 3);
    if (!use.checked) add('check', addDays(use.start, 42), 7, 30);
  }
  if (use.method === 'sterilM' && !use.confirmed) {
    const test = addMonths(use.start, 3);
    add('semen', test, 7, 13);
    add('semenLate', addDays(test, 14), 0, 3650);
  }
  if (use.method === 'patch' || use.method === 'ring') {
    const day = ((diffDays(today, use.start) % 28) + 28) % 28;
    const changes: [number, ContraDate['what']][] = use.method === 'patch'
      ? [[0, 'patchChange'], [7, 'patchChange'], [14, 'patchChange'], [21, 'patchOff'], [28, 'patchChange']]
      : [[0, 'ringIn'], [21, 'ringOut'], [28, 'ringIn']];
    const [on, what] = changes.find(([n]) => n >= day)!;
    add(what, addDays(today, on - day), 0, 0);
  }
  return out;
}

export const atRisk = (log: DayLog) => log.intimacy === 'unprotected' || !!log.sex?.broke;

/** The latest day in the last week with a contraception pill not marked, or skipped. */
export function missedPill(data: AppData, profile: Profile, today: ISODate): ISODate | undefined {
  const use = currentUse(profile);
  if (!use || !(PILLS.includes(use.method) || use.method === 'chhaya')) return undefined;
  const mine = data.items.filter((i) => i.profileId === profile.id && !i.archived);
  const linked = mine.filter((i) => use.itemIds?.includes(i.id));
  const pack = packOf(use, mine);
  const items: KitItem[] = use.method === 'chhaya' ? linked : pack ? [pack] : [];
  for (let n = 0; n <= 7; n++) {
    const date = addDays(today, -n);
    if (date < use.start) break;
    const doses = data.logs.find((l) => l.profileId === profile.id && l.date === date)?.doses ?? [];
    const missed = items.some((item) => {
      // An inactive tablet is not a missed pill.
      if (!dueOn(item, date, false) || (item.pack?.type === '28' && packDay(item, date) > 28 - (item.pack.inactive ?? 0))) return false;
      const mineToday = doses.filter((d) => d.itemId === item.id);
      return mineToday.some((d) => d.skipped) || (n > 0 && !mineToday.length);
    });
    if (missed) return date;
  }
  return undefined;
}

const myLogs = (data: AppData, profile: Profile, today: ISODate) =>
  data.logs.filter((l) => l.profileId === profile.id && l.date <= today && diffDays(today, l.date) <= 60)
    .sort((a, b) => a.date.localeCompare(b.date));

/** False where the row must not show: trying for a baby, or a method that covers it. */
export function worryApplies(profile: Profile, now: MethodNow | undefined, today: ISODate): boolean {
  if (profile.stage !== 'cycling' || isMinor(profile, today) || profile.contra?.trying) return false;
  if (!now || now.state === 'lapsed') return true;
  if (['ius', 'implant', 'copper'].includes(now.use.method)) return false;
  if (now.use.method === 'injection') return now.state === 'late';
  return !(['sterilF', 'sterilM'].includes(now.use.method) && now.use.confirmed);
}

export interface AfterSex {
  /** Her latest unprotected day or emergency contraception. */
  since: ISODate;
  /** The day it was unprotected, for the emergency contraception steps. */
  risk?: ISODate;
  testFrom: ISODate;
  spotting: boolean;
  pill: boolean;
}

/** The pregnancy test date. A period that starts afterwards ends it; spotting does not. */
export function afterSex(data: AppData, profile: Profile, today: ISODate): AfterSex | undefined {
  const logs = myLogs(data, profile, today);
  const risk = logs.filter(atRisk).at(-1)?.date;
  const pill = logs.filter((l) => l.ec === 'pill').at(-1)?.date;
  const usedPill = !!pill && (!risk || pill >= risk);
  const since = usedPill ? pill : risk;
  if (!since) return undefined;
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  if (periods.some((p) => p.start > since)) return undefined;
  const est = estimate(periods, profile);
  const expected = est.lastStart && !est.noDates && est.n >= 3 ? addDays(est.lastStart, est.m) : undefined;
  const testFrom = usedPill ? addDays(since, 21) : expected && expected >= since ? addDays(expected, 1) : addDays(since, 21);
  return { since, risk, testFrom, pill: usedPill, spotting: logs.some((l) => l.date > since && l.flow === 'spotting') };
}

/** What to say `days` after the sex: 'soon' (0–3), 'maybe' (4–5), 'over'. */
export const ecStep = (days: number) => ({
  step: days <= 3 ? 'soon' as const : days <= 5 ? 'maybe' as const : 'over' as const,
  lastDay: days === 3 || days === 5,
});

export const hasSexNotes = (logs: DayLog[]) => logs.some((l) => l.intimacy || l.sex || l.ec);

export function withoutSexNotes(log: DayLog): DayLog {
  const next = { ...log };
  delete next.intimacy;
  delete next.sex;
  delete next.ec;
  return next;
}
