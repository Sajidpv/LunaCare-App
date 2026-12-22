/* The four check-ups as calendar windows from the first day of the last period. */
import { addDays } from '../dates';
import type { ISODate, Plan } from '../types';

export const VISITS = [
  { slot: 'v1', from: 0, to: 84 },
  { slot: 'v2', from: 98, to: 182 },
  { slot: 'v3', from: 196, to: 238 },
  { slot: 'v4', from: 252, to: 280 },
] as const;
export type VisitSlot = (typeof VISITS)[number]['slot'];

export const BIRTH_ITEMS = [
  'place', 'backup', 'transport', 'companion', 'blood', 'money', 'records', 'children', 'phones',
] as const;
export type BirthItem = (typeof BIRTH_ITEMS)[number];

export function checkWindows(lmp: ISODate, plans: Plan[], today: ISODate) {
  return VISITS.map((v) => {
    const from = addDays(lmp, v.from);
    const to = addDays(lmp, v.to);
    // Only one added for this pregnancy: an older one is left out.
    const plan = plans.filter((p) => p.slot === v.slot && p.start >= lmp).sort((a, b) => a.start.localeCompare(b.start)).at(-1);
    return { slot: v.slot, from, to, plan, passed: !plan && today > to };
  });
}
