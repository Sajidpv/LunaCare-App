/* How the symptoms are grouped, ordered and found. Choosing one never says anything back. */
import { addDays } from './dates';
import { SYMPTOMS, type DayLog, type ISODate, type SymptomId } from './types';

export const SYMPTOM_GROUPS = {
  pain: ['cramps', 'headache', 'backPain', 'legPain', 'breastTenderness', 'pelvicPain', 'jointPain', 'muscleAches'],
  stomach: ['bloating', 'nausea', 'diarrhoea', 'constipation', 'cravings', 'appetiteChange'],
  energy: ['tiredness', 'poorSleep', 'dizziness', 'brainFog'],
  heat: ['hotFlush', 'nightSweats', 'palpitations'],
  skin: ['acne', 'greasyHair', 'drySkin', 'hairThinning'],
  urine: ['dischargeChange', 'vaginalDryness', 'itching', 'painPeeing', 'peeOften', 'urineLeak', 'painfulSex'],
} as const satisfies Record<string, readonly SymptomId[]>;
export type SymGroup = keyof typeof SYMPTOM_GROUPS;

/** Asked first while perimenopause notes are on. */
export const PERI_FIRST: SymptomId[] = ['hotFlush', 'nightSweats', 'poorSleep', 'jointPain'];

/** Painful sex is offered only where intimacy is. */
export const offered = (intimacy: boolean) => SYMPTOMS.filter((s) => intimacy || s !== 'painfulSex');

/** Up to 8 she used most in 90 days, filled from the first of the list. */
export function shortList(logs: DayLog[], today: ISODate, peri: boolean, intimacy: boolean): SymptomId[] {
  const since = addDays(today, -89);
  const recent = logs.filter((l) => l.date >= since && l.date <= today);
  const all = offered(intimacy);
  const used = all.map((id) => [id, recent.filter((l) => l.symptoms.includes(id)).length] as const)
    .filter(([, n]) => n > 0)
    .sort((a, b) => b[1] - a[1])
    .map(([id]) => id);
  const fill = peri ? [...PERI_FIRST, ...all] : all;
  return [...new Set([...(peri ? PERI_FIRST : []), ...used, ...fill])].slice(0, 8);
}

export const fold = (text: string) => text.normalize('NFC').toLowerCase().trim();

/** `words` are the label and the other words people use for it. */
export const search = (text: string, list: readonly SymptomId[], words: (id: SymptomId) => string[]) =>
  list.filter((id) => words(id).some((w) => fold(w).includes(fold(text))));
