/* One event, checked against every profile. */
import { isMinor } from './age';
import { clash, type Clash } from './cycle/clash';
import { periodsSinceRestart } from './cycle/common';
import { couldStart, outlook, type Outlook } from './firstPeriod';
import type { AppData, ISODate, Profile } from './types';

export type FamilyRow = { profile: Profile } & (
  | { kind: 'pregnant' }
  | { kind: 'first'; outlook: Outlook; carry: boolean }
  | { kind: 'clash'; clash: Clash; pack: 'pads' | 'few' | null }
);

/** True for a girl who has no period logged yet. */
export const awaitingFirst = (data: AppData, profile: Profile): boolean =>
  profile.stage === 'firstPeriods' &&
  !periodsSinceRestart(data.periods.filter((p) => p.profileId === profile.id), profile).length;

export function familyCheck(
  data: AppData,
  event: { start: ISODate; end: ISODate },
  today: ISODate,
): FamilyRow[] {
  return data.profiles.map((profile): FamilyRow => {
    if (profile.stage === 'pregnant') return { profile, kind: 'pregnant' };
    if (awaitingFirst(data, profile)) {
      return { profile, kind: 'first', outlook: outlook(profile, today), carry: couldStart(profile, event.start, event.end, today) };
    }
    const result = clash(event, data.periods.filter((p) => p.profileId === profile.id), profile, today);
    const pack = result.result === 'likely' ? 'pads' : result.result === 'possible' ? 'few' : null;
    return { profile, kind: 'clash', clash: result, pack };
  });
}

/** Whether to remind that an adult's data is added only with their knowledge. */
export function isOtherAdult(profile: Pick<Profile, 'relation' | 'birthYear' | 'birthMonth' | 'stage'>, today: ISODate): boolean {
  const { relation, birthYear } = profile;
  if (relation === 'me' || isMinor(profile as Profile, today)) return false;
  if (birthYear !== undefined) return true;
  return relation === 'wife' || relation === 'mother' || relation === 'sister' || relation === 'other';
}
