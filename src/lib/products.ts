/* What she uses on period days (SPEC-CUP). Pure logic. */
import { isMinor } from './age';
import { byStart } from './cycle/common';
import { flags, visibleFlags } from './cycle/flags';
import { addDays, diffDays } from './dates';
import type { AppData, ISODate, Profile, ProductId, RoutineTick } from './types';

export type CupMode = 'neutral' | 'off' | 'full';

/** First match wins. A birth date always beats the 18+ answer. */
export function cupMode(profile: Profile, today: ISODate): CupMode {
  const said = profile.products?.adult;
  if (profile.stage === 'firstPeriods' || isMinor(profile, today) || (profile.birthYear === undefined && said === false)) return 'neutral';
  if (profile.stage === 'pregnant') return 'off';
  return profile.birthYear === undefined && said !== true ? 'neutral' : 'full';
}

/** All conditions of the "Thinking of trying a cup?" card. */
export function cupCard(data: AppData, profile: Profile, today: ISODate): boolean {
  const using = profile.products?.using ?? [];
  if (cupMode(profile, today) !== 'full' || !using.includes('pad') || using.includes('cup')) return false;
  const periods = byStart(data.periods.filter((p) => p.profileId === profile.id));
  const end = periods.at(-1)?.end;
  if (periods.length < 2 || !end) return false;
  const since = diffDays(today, end);
  if (since < 1 || since > 7) return false;
  if (profile.pastPregnancies.some((p) => diffDays(today, p.to) < 42)) return false;
  if (visibleFlags(flags(profile, data.periods, data.logs, today), profile.dismissed).length) return false;
  const dismissed = profile.dismissed.cupCard;
  if (dismissed === 'never') return false;
  return !dismissed || diffDays(today, dismissed.slice(6)) >= 180;
}

/** "Not now": 180 days the first time, for good the second. */
export const cupLater = (profile: Profile, today: ISODate): Profile => ({
  ...profile,
  dismissed: { ...profile.dismissed, cupCard: profile.dismissed.cupCard ? 'never' : `later:${today}` },
});

/** The change entries of one profile, newest first. */
export function changes(data: AppData, profileId: string): RoutineTick[] {
  const items = new Set(data.routines.filter((r) => r.profileId === profileId && r.kind === 'change').map((r) => r.id));
  return data.ticks
    .filter((t) => t.profileId === profileId && items.has(t.itemId))
    .sort((a, b) => b.date.localeCompare(a.date) || b.time.localeCompare(a.time));
}

const minutes = (time: string) => Number(time.slice(0, 2)) * 60 + Number(time.slice(3));

/** Minutes from a local date and time to now, across midnight. */
export const minutesSince = (tick: { date: ISODate; time: string }, today: ISODate, now: string) =>
  diffDays(today, tick.date) * 1440 + minutes(now) - minutes(tick.time);

export const LIMIT_H = { tampon: 8, cup: 12 } as const;

/** The cup or tampon last logged as in, or undefined. Older than 48 h is not followed. */
export function inside(data: AppData, profile: Profile, today: ISODate, now: string) {
  if (profile.stage === 'pregnant') return undefined;
  const mine = changes(data, profile.id);
  // The newest entry of each decides for that one, so a later pad does not hide a cup still in.
  const open = (['cup', 'tampon'] as const).flatMap((product) => {
    const tick = mine.find((t) => t.product === product);
    if (!tick || tick.out) return [];
    const m = minutesSince(tick, today, now);
    return m >= 0 && m < 48 * 60 ? [{ tick, product, minutes: m, over: m >= LIMIT_H[product] * 60 }] : [];
  });
  return open.sort((a, b) => Number(b.over) - Number(a.over) || a.minutes - b.minutes)[0];
}

/** From the day a period ends until it is marked done or the next one starts. */
export function boilDue(data: AppData, profile: Profile, today: ISODate): boolean {
  if (!profile.products?.using.includes('cup')) return false;
  const last = byStart(data.periods.filter((p) => p.profileId === profile.id && p.start <= today)).at(-1);
  if (!last?.end || last.end > today) return false;
  const boiled = profile.products.cup?.boiledOn;
  return !boiled || boiled < last.end;
}

/** Shown from 30 days before the date she entered. */
export const replaceSoon = (date: ISODate | undefined, today: ISODate) => !!date && today >= addDays(date, -30);

/** The order of the buttons when there are several: last used first. */
export function lastUsedFirst(data: AppData, profile: Profile): ProductId[] {
  const using = profile.products?.using ?? [];
  const used = changes(data, profile.id).flatMap((t) => (t.product && using.includes(t.product) ? [t.product] : []));
  return [...new Set([...used, ...using])];
}
