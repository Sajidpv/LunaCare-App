/* Movement notes may only raise concern, never lower it. */
import { MOVEMENT_DAYS } from './weeks';

export type MovementStage = 'early' | 'counting' | 'unknown';

/** `ageDays` is undefined when the dates are missing or invalid. */
export const movementStage = (ageDays: number | undefined): MovementStage =>
  ageDays === undefined ? 'unknown' : ageDays < MOVEMENT_DAYS ? 'early' : 'counting';

export type Usual = 'yes' | 'no' | 'unsure';
export type MovementStep = 'counter' | 'contact' | 'saved';

export const afterQuestion = (answer: Usual): MovementStep => (answer === 'yes' ? 'counter' : 'contact');
export const afterFinish = (taps: number): MovementStep => (taps === 0 ? 'contact' : 'saved');
