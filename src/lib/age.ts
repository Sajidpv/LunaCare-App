/* Age from the optional birth month and year. */
import type { ISODate, Profile } from './types';

/** Months since 1 January of year 0. */
export const monthIndex = (ym: string) => Number(ym.slice(0, 4)) * 12 + Number(ym.slice(5, 7)) - 1;
export const indexMonth = (i: number) => `${String(Math.floor(i / 12)).padStart(4, '0')}-${String((i % 12) + 1).padStart(2, '0')}`;

/**
 * Completed months of age, at the youngest the dates allow: the birthday may not have come
 * yet in the birth month, and an unknown month counts as December.
 */
export function ageMonths(profile: Profile, today: ISODate): number | undefined {
  if (profile.birthYear === undefined) return undefined;
  return monthIndex(today) - (profile.birthYear * 12 + (profile.birthMonth ?? 12) - 1) - 1;
}

/** True only when a birth date says so. An unknown age is handled by each feature. */
export function isMinor(profile: Profile, today: ISODate): boolean {
  const months = ageMonths(profile, today);
  return months !== undefined && months < 18 * 12;
}
