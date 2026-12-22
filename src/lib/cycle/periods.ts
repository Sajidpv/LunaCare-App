import { fromDay, toDay } from '../dates';
import type { ISODate, Period } from '../types';
import { byStart } from './common';

export const MAX_PERIOD_DAYS = 30;
export const CLOSE_STARTS_DAYS = 15;

export type SaveError = 'future' | 'endBeforeStart' | 'tooLong';

export type SavePlan =
  | { kind: 'error'; reason: SaveError }
  /** Starts are close but the ranges do not touch: ask "same / separate / only spotting". */
  | { kind: 'tooClose'; other: Period }
  /**
   * `save` stores directly. `merge` must be proposed to the user first.
   * Write `period` and `closed`, delete `removeIds`.
   */
  | { kind: 'save' | 'merge'; period: Period; closed: Period[]; removeIds: string[] };

export interface SaveOptions {
  today: ISODate;
  /** Expected period length, used when closing an open period. */
  periodLength: number;
  /** Answer to the `tooClose` question. */
  tooClose?: 'same' | 'separate';
}

/** Last day known to be part of the period. */
const knownEnd = (p: Period) =>
  p.end ? toDay(p.end) : Math.max(toDay(p.start), p.bleedThrough ? toDay(p.bleedThrough) : 0);

/** Overlapping, or at most one clear day apart. */
const touches = (a: Period, b: Period) =>
  toDay(a.start) <= knownEnd(b) + 2 && toDay(b.start) <= knownEnd(a) + 2;

function union(a: Period, b: Period): Period {
  const [first, second] = a.start <= b.start ? [a, b] : [b, a];
  const members = [first, second];
  const ends = members.flatMap((m) => (m.end ? [toDay(m.end)] : []));
  const maxEnd = ends.length ? Math.max(...ends) : undefined;
  const bleeds = members.flatMap((m) => (m.bleedThrough ? [m.bleedThrough] : [])).sort();
  const open =
    maxEnd === undefined || members.some((m) => !m.end && knownEnd(m) > maxEnd);

  const result: Period = { id: first.id, profileId: first.profileId, start: first.start };
  if (!open) result.end = fromDay(maxEnd!);
  else if (bleeds.length) result.bleedThrough = bleeds[bleeds.length - 1];
  if (first.excludeCycle) result.excludeCycle = true;
  return result;
}

/** End given to an open period when a later one starts. */
function closeBefore(open: Period, nextStart: ISODate, periodLength: number): Period {
  const wanted = Math.max(
    open.bleedThrough ? toDay(open.bleedThrough) : 0,
    toDay(open.start) + periodLength - 1,
  );
  const end = Math.max(toDay(open.start), Math.min(wanted, toDay(nextStart) - 3));
  const closed: Period = { ...open, end: fromDay(end) };
  delete closed.bleedThrough;
  return closed;
}

export function planSave(existing: Period[], candidate: Period, options: SaveOptions): SavePlan {
  const { today, periodLength } = options;
  if (candidate.start > today || (candidate.end && candidate.end > today)) {
    return { kind: 'error', reason: 'future' };
  }
  if (candidate.end && candidate.end < candidate.start) {
    return { kind: 'error', reason: 'endBeforeStart' };
  }
  if (candidate.end && toDay(candidate.end) - toDay(candidate.start) + 1 > MAX_PERIOD_DAYS) {
    return { kind: 'error', reason: 'tooLong' };
  }

  const previousVersion = existing.find((p) => p.id === candidate.id);
  let others = byStart(
    existing.filter((p) => p.profileId === candidate.profileId && p.id !== candidate.id),
  );
  let period = candidate;
  const absorbed: string[] = [];
  let merged = false;

  const absorb = (other: Period) => {
    period = union(period, other);
    absorbed.push(other.id);
    others = others.filter((o) => o.id !== other.id);
    merged = true;
  };

  const absorbTouching = () => {
    for (;;) {
      const hit = others.find((o) => touches(o, period));
      if (!hit) return;
      absorb(hit);
    }
  };
  absorbTouching();

  // Editing only the end of an already separate period must not ask again.
  if (!previousVersion || previousVersion.start !== candidate.start) {
    const near = others.find(
      (o) => Math.abs(toDay(o.start) - toDay(period.start)) < CLOSE_STARTS_DAYS,
    );
    if (near && options.tooClose === undefined) return { kind: 'tooClose', other: near };
    if (near && options.tooClose === 'same') {
      absorb(near);
      absorbTouching();
    }
  }

  if (merged) {
    const last = period.end ? toDay(period.end) : knownEnd(period);
    if (last - toDay(period.start) + 1 > MAX_PERIOD_DAYS) return { kind: 'error', reason: 'tooLong' };
  }

  const next = others.find((o) => o.start > period.start);
  if (!period.end && next) period = closeBefore(period, next.start, periodLength);

  const closed = others
    .filter((o) => !o.end && o.start < period.start)
    .map((o) => closeBefore(o, period.start, periodLength));

  const removeIds = [candidate.id, ...absorbed].filter(
    (id) => id !== period.id && (id !== candidate.id || previousVersion !== undefined),
  );
  return { kind: merged ? 'merge' : 'save', period, closed, removeIds };
}
