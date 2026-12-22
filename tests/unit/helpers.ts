import { addDays } from '@/lib/dates';
import { emptyData, type AppData, type DayLog, type Period, type Profile } from '@/lib/types';

export const profile = (patch: Partial<Profile> = {}): Profile => ({
  id: 'p1',
  name: 'Anju',
  createdAt: '2026-01-01T00:00:00.000Z',
  stage: 'cycling',
  alwaysUseTypical: false,
  hormonal: false,
  showFertile: true,
  showIntimacy: false,
  pastPregnancies: [],
  dismissed: {},
  ...patch,
});

export const period = (start: string, days: number | null = 5, patch: Partial<Period> = {}): Period => ({
  id: `per-${start}`,
  profileId: 'p1',
  start,
  ...(days === null ? {} : { end: addDays(start, days - 1) }),
  ...patch,
});

/** Periods from a first start followed by the given cycle lengths. */
export function cycles(first: string, lengths: number[], days = 5): Period[] {
  let start = first;
  const out = [period(start, days)];
  for (const length of lengths) {
    start = addDays(start, length);
    out.push(period(start, days));
  }
  return out;
}

export const log = (date: string, patch: Partial<DayLog> = {}): DayLog => ({
  id: `log-${date}`,
  profileId: 'p1',
  date,
  symptoms: [],
  moods: [],
  doses: [],
  ...patch,
});

export const sample = (): AppData => ({
  ...emptyData(),
  profiles: [profile()],
  periods: cycles('2026-09-01', [28, 29]),
  logs: [log('2026-09-02', { note: 'secret note അഞ്ജു', symptoms: ['cramps'], pain: 2 })],
  items: [{ id: 'i1', profileId: 'p1', kind: 'medicine', name: 'Iron tablet', times: ['09:00'], when: 'daily' }],
  purchases: [{ id: 'b1', profileId: 'p1', date: '2026-10-01', label: 'Pads', paise: 24000 }],
  plans: [{ id: 'pl1', profileId: 'p1', title: 'Kochi trip', start: '2027-01-07', end: '2027-01-09', kind: 'plan' }],
});
