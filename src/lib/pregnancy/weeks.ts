/* Which week page applies. No text here. */
export type WeekBand = number | 'w0' | 'w41';

/** Weeks 0–3 share a page, as do 41 and after. */
export const weekBand = (week: number): WeekBand => (week <= 3 ? 'w0' : week >= 41 ? 'w41' : week);

/** Weeks that have an average size. */
export const hasSize = (band: WeekBand): band is number => typeof band === 'number' && band >= 5;

/** From 41 weeks exactly: the "contact your hospital today" line. */
export const PAST_41_DAYS = 287;
/** Before this, tightenings are not to be timed. */
export const TERM_DAYS = 259;
/** Movement counting opens at 24 weeks. */
export const MOVEMENT_DAYS = 168;
