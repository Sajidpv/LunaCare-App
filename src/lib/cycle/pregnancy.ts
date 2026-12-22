import { addDays, diffDays } from '../dates';
import type { ISODate, Profile } from '../types';

export interface PregnancyProgress {
  lmp: ISODate;
  dueDate: ISODate;
  ageDays: number;
  week: number; // completed weeks
  day: number; // 0–6
  valid: boolean; // age 0–301 days
  contactHospital: boolean; // past 294 days
}

export function pregnancyProgress(
  pregnancy: NonNullable<Profile['pregnancy']>,
  today: ISODate,
): PregnancyProgress {
  const lmp = pregnancy.basis === 'lmp' ? pregnancy.date : addDays(pregnancy.date, -280);
  const ageDays = diffDays(today, lmp);
  return {
    lmp,
    dueDate: addDays(lmp, 280),
    ageDays,
    week: Math.floor(ageDays / 7),
    day: ((ageDays % 7) + 7) % 7,
    valid: ageDays >= 0 && ageDays <= 301,
    contactHospital: ageDays > 294,
  };
}

/** "Stop pregnancy mode": records the span so cycle calculations restart after it. */
export function stopPregnancy(profile: Profile, today: ISODate): Profile {
  const { pregnancy, ...rest } = profile;
  const from = pregnancy ? pregnancyProgress(pregnancy, today).lmp : today;
  // Whatever she used before is over; she is asked once which method she uses now.
  const contra = rest.contra && {
    ...rest.contra,
    uses: rest.contra.uses.map((u) => (u.end ? u : { ...u, end: from > u.start ? from : u.start })),
  };
  return {
    ...rest,
    ...(contra ? { contra, hormonal: false } : {}),
    stage: 'cycling',
    pastPregnancies: [...profile.pastPregnancies, { from: from > today ? today : from, to: today }],
  };
}
