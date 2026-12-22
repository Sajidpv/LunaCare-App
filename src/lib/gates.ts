/* Who is offered perimenopause notes and body notes. */
import { isMinor } from './age';
import type { ISODate, Profile } from './types';

/** Adults only; an unknown age is asked, never assumed. */
export function periGate(profile: Profile, today: ISODate): 'hidden' | 'ask' | 'ok' {
  if (profile.stage !== 'cycling' || isMinor(profile, today)) return 'hidden';
  if (profile.birthYear !== undefined || profile.products?.adult) return 'ok';
  return profile.products?.adult === false ? 'hidden' : 'ask';
}

/** The same gate as intimacy. */
export const bodyGate = (profile: Profile, today: ISODate) => profile.stage === 'cycling' && !isMinor(profile, today);
