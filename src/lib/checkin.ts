/* What is still unfilled today: flow, pain, mood and each row of today's list. */
import { itemsFor } from './daily';
import type { AppData, ISODate, Profile } from './types';

export function checkIn(data: AppData, profile: Profile, today: ISODate) {
  const log = data.logs.find((l) => l.profileId === profile.id && l.date === today);
  const rows = profile.daily?.hidden ? [] : itemsFor(data, profile, today, today);
  const done = [
    log?.flow !== undefined,
    log?.pain !== undefined,
    !!log?.moods.length,
    ...rows.map((r) => (r.type === 'dose' ? r.taken || !!r.skipped : r.ticks.length > 0)),
  ];
  return {
    total: done.length,
    left: done.filter((x) => !x).length,
    /** Anything at all noted for today. */
    started: !!log || data.ticks.some((x) => x.profileId === profile.id && x.date === today),
  };
}
