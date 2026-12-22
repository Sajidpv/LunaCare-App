/* Weekly plans, Monday first. Written for this app, not taken from the guideline. */
export const LEVELS = ['beginner', 'regular'] as const;
export type PlanLevel = (typeof LEVELS)[number];

export type PlanId =
  | 'walk10' | 'walk30' | 'strength1' | 'strength3' | 'cycle40' | 'restStretch'
  | 'walkDance15' | 'badminton50' | 'rest' | 'restYoga';

export interface PlanDay {
  id: PlanId;
  minutes: number; // 0 = rest day
  strength: boolean;
}

const day = (id: PlanId, minutes: number, strength = false): PlanDay => ({ id, minutes, strength });

export const PLANS: Record<PlanLevel, PlanDay[]> = {
  beginner: [
    day('walk10', 10), day('strength1', 10, true), day('walk10', 10), day('restStretch', 0),
    day('strength1', 10, true), day('walkDance15', 15), day('rest', 0),
  ],
  regular: [
    day('walk30', 30), day('strength3', 20, true), day('cycle40', 40), day('walk30', 30),
    day('strength3', 20, true), day('badminton50', 50), day('restYoga', 0),
  ],
};

export const aerobicMinutes = (level: PlanLevel) =>
  PLANS[level].reduce((sum, d) => sum + (d.strength ? 0 : d.minutes), 0);
