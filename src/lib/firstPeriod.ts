/*
 * A rough outlook for a first period: a window of months, never a date.
 * Sources:
 *  - Lacroix AE et al., "Physiology, Menarche", StatPearls, NCBI Bookshelf NBK470216.
 *    Not opened while writing this (the site showed a browser check).
 *  - American Academy of Pediatrics, healthychildren.org, "Physical Development in Girls:
 *    What to Expect During Puberty" (read 22 Dec 2026): discharge starts about 6 to 12
 *    months before the first period; the first period comes within 2 to 3 years of breast buds.
 *  - University of Chicago Medicine, "Getting your period: what is a normal menstrual cycle
 *    for teens and preteens?" (read 22 Dec 2026): most start between 10 and 15; see a doctor
 *    for no period by 15 or breast development before about 8.
 * The "3 years after breast development with no period" rule was not confirmed in the two
 * pages read; check it against NBK470216.
 * A gynaecologist or paediatrician should review this before public release.
 */
import { ageMonths, indexMonth, monthIndex } from './age';
import type { ISODate, Profile } from './types';

export type Basis = 'discharge' | 'breast' | 'age' | 'unknown';
export type Reason = 'discharge' | 'breast' | 'agree' | 'differ' | 'hair' | 'spurt' | 'motherAge';
export type Doctor = 'earlyBreast' | 'by15' | 'threeYears';

export interface Outlook {
  basis: Basis;
  /** 'YYYY-MM'. Absent when there is no personal estimate. */
  from?: string;
  to?: string;
  /** The signs point to a time that has passed: it could start at any time. */
  anyTime: boolean;
  confidence: 'fair' | 'low' | 'none';
  reasons: Reason[];
  doctor: Doctor[];
}

export function outlook(profile: Profile, today: ISODate): Outlook {
  const s = profile.puberty ?? {};
  const now = monthIndex(today);
  const discharge = s.discharge === undefined ? undefined : monthIndex(s.discharge);
  const breast = s.breast === undefined ? undefined : monthIndex(s.breast);
  const age = ageMonths(profile, today);

  const reasons: Reason[] = [];
  let basis: Basis = age === undefined ? 'unknown' : 'age';
  let confidence: Outlook['confidence'] = 'none';
  let range: [number, number] | undefined;
  if (discharge !== undefined) {
    basis = 'discharge';
    confidence = 'fair';
    range = [discharge + 6, discharge + 12];
    reasons.push('discharge');
    if (breast !== undefined) {
      const agrees = breast + 24 <= range[1] && breast + 36 >= range[0];
      reasons.push(agrees ? 'agree' : 'differ');
      if (!agrees) confidence = 'low';
    }
  } else if (breast !== undefined) {
    basis = 'breast';
    confidence = 'low';
    range = [breast + 24, breast + 36];
    reasons.push('breast');
  }
  if (s.hair) reasons.push('hair');
  if (s.spurt) reasons.push('spurt');
  if (s.motherAge !== undefined) reasons.push('motherAge');

  const doctor: Doctor[] = [];
  // An unknown birth month counts as January here, so the flag is only raised when certain.
  if (breast !== undefined && profile.birthYear !== undefined &&
      breast - (profile.birthYear * 12 + (profile.birthMonth ?? 1) - 1) < 8 * 12) doctor.push('earlyBreast');
  if (age !== undefined && age >= 15 * 12) doctor.push('by15');
  if (breast !== undefined && now - breast >= 36) doctor.push('threeYears');

  const anyTime = !!range && range[1] < now;
  return {
    basis,
    ...(range && !anyTime ? { from: indexMonth(Math.max(range[0], now)), to: indexMonth(range[1]) } : {}),
    anyTime,
    confidence,
    reasons,
    doctor,
  };
}

/** Whether to carry a kit between two days. Without an estimate, from age 10 it cannot be ruled out. */
export function couldStart(profile: Profile, start: ISODate, end: ISODate, today: ISODate): boolean {
  const o = outlook(profile, today);
  if (o.anyTime) return true;
  if (o.from && o.to) return monthIndex(start) <= monthIndex(o.to) && monthIndex(end) >= monthIndex(o.from);
  const age = ageMonths(profile, end);
  return age === undefined || age >= 10 * 12;
}
