/*
 * Colour scopes. A scope changes only the ground and action colours (globals.css,
 * `data-section`); bleeding, fertile and warning colours are the same everywhere.
 * A new screen gets its scope from the profile's stage, or from its path in PCOS_PATHS.
 */
import type { Profile } from './types';

export type Section = 'pcos' | 'pregnancy' | 'first';

export const PCOS_PATHS = ['/signs/', '/food/', '/movement/'];

/** Page background per scope, for the browser's theme-color. */
export const SECTION_BG: Record<Section, { light: string; dark: string }> = {
  pcos: { light: '#F5F0FF', dark: '#1C1230' },
  pregnancy: { light: '#FFF3EA', dark: '#281408' },
  first: { light: '#EDF9F8', dark: '#0B2122' },
};

/** The stage colours the whole app; discreet mode stays neutral. */
export function sectionFor(profile: Profile | undefined, path: string, discreet: boolean): Section | null {
  if (!profile || discreet) return null;
  if (profile.stage === 'pregnant') return 'pregnancy';
  if (profile.stage === 'firstPeriods') return 'first';
  return PCOS_PATHS.includes(path) ? 'pcos' : null;
}
