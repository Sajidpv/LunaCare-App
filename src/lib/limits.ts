/* Lengths and ranges the screens and the file checks share. */
import type { ISODate } from './types';

export const MIN_DATE: ISODate = '1950-01-01';
export const LIMITS = {
  name: 40,
  note: 1000,
  tempC: [34, 43],
  weightKg: [20, 300],
  sleepH: [0, 24],
  tickNote: 200,
  tickMinutes: [0, 1440],
  otherMin: [0, 3000],
  waistCm: [40, 200],
  reason: 200,
  place: 80,
  taps: [0, 999],
  rows: 200,
  tests: 30,
} as const;

/** Whole hours a reminder may be set to, and its starting value. */
export const REMIND: Record<import('./types').ProductId, { min: number; max: number; start?: number }> = {
  pad: { min: 2, max: 8, start: 6 }, tampon: { min: 2, max: 8, start: 6 }, cup: { min: 2, max: 12, start: 8 },
  cloth: { min: 2, max: 8 }, underwear: { min: 2, max: 8, start: 6 },
};
