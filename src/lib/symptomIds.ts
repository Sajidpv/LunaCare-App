import { SYMPTOMS, type DayLog, type SymptomId } from './types';

/** The first fifteen are named in the core strings; the rest come in their own group. */
export const needsSym = (logs: DayLog[]) => logs.some((l) => l.symptoms.some((s: SymptomId) => SYMPTOMS.indexOf(s) >= 15));
