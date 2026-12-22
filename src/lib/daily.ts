/*
 * The daily list: pure logic. Every change is returned as a list of store operations,
 * so a whole action (tick + stock) is saved, and undone, together.
 */
import { dueOn } from './medicines';
import { drawnEndDay, periodsSinceRestart } from './cycle/common';
import { periodLength } from './cycle/estimate';
import { toDay, weekday } from './dates';
import type { Op } from './store';
import type {
  AppData, DayLog, ISODate, KitItem, Profile, RoutineItem, RoutineKind, RoutineTick,
} from './types';

export const MAX_CUSTOM_ITEMS = 15;

const BUILT_IN: { kind: RoutineKind; repeat: boolean; show: 'daily' | 'period' }[] = [
  { kind: 'water', repeat: true, show: 'daily' },
  { kind: 'meal', repeat: true, show: 'daily' },
  { kind: 'change', repeat: true, show: 'period' },
  { kind: 'rest', repeat: true, show: 'daily' },
  { kind: 'exercise', repeat: true, show: 'daily' },
  { kind: 'sleep', repeat: false, show: 'daily' },
  { kind: 'care', repeat: false, show: 'daily' },
];

export const defaultItems = (profileId: string, newId: () => string): RoutineItem[] =>
  BUILT_IN.map((b, order) => ({ id: newId(), profileId, order, ...b }));

export function isPeriodDay(data: AppData, profile: Profile, date: ISODate, today: ISODate): boolean {
  if (profile.stage === 'pregnant') return false;
  const mine = data.periods.filter((p) => p.profileId === profile.id);
  const p = periodLength(mine, profile);
  const day = toDay(date);
  return periodsSinceRestart(mine, profile).some(
    (x) => day >= toDay(x.start) && day <= drawnEndDay(x, p, today),
  );
}

export const activeItems = (data: AppData, profileId: string) =>
  data.routines
    .filter((r) => r.profileId === profileId && !r.archived)
    .sort((a, b) => a.order - b.order);

export type Row =
  | { type: 'item'; item: RoutineItem; ticks: RoutineTick[] }
  | { type: 'dose'; medicine: KitItem; time: string; at?: string; taken: boolean; skipped: boolean };

const byTime = <T extends { time: string }>(list: T[]) =>
  [...list].sort((a, b) => a.time.localeCompare(b.time));

/** The rows of the list on `date`: routine items in her order, then medicine doses. */
export function itemsFor(data: AppData, profile: Profile, date: ISODate, today: ISODate): Row[] {
  const period = isPeriodDay(data, profile, date, today);
  const pregnant = profile.stage === 'pregnant';
  const items: Row[] = activeItems(data, profile.id)
    .filter((item) => {
      if (pregnant && (item.kind === 'change' || item.show === 'period')) return false;
      if (Array.isArray(item.show)) return item.show.includes(weekday(date));
      return item.show === 'daily' || period;
    })
    .map((item) => ({
      type: 'item',
      item,
      ticks: byTime(data.ticks.filter((t) => t.itemId === item.id && t.date === date)),
    }));
  const doses = data.logs.find((l) => l.profileId === profile.id && l.date === date)?.doses ?? [];
  const medicines: Row[] = data.items
    .filter(
      (m) =>
        m.profileId === profile.id && m.kind === 'medicine' && !m.archived &&
        // "As needed" has no times of its own; a dose she recorded still shows.
        (m.when === 'asNeeded' || dueOn(m, date, period)),
    )
    .flatMap((medicine) => {
      const times = medicine.when === 'asNeeded'
        ? doses.filter((d) => d.itemId === medicine.id).map((d) => d.time).sort()
        : medicine.times;
      return times.map((time): Row => {
        const dose = doses.find((d) => d.itemId === medicine.id && d.time === time);
        return { type: 'dose', medicine, time, at: dose?.at, taken: !!dose && !dose.skipped, skipped: !!dose?.skipped };
      });
    });
  return [...items, ...medicines];
}

export type Entry =
  | { type: 'tick'; time: string; tick: RoutineTick; item?: RoutineItem }
  | { type: 'dose'; time: string; scheduled: string; medicine?: KitItem; skipped?: boolean };

export interface Timeline {
  entries: Entry[];
  /** Shown without a time. */
  log?: DayLog;
}

export function timeline(data: AppData, profileId: string, date: ISODate): Timeline {
  const log = data.logs.find((l) => l.profileId === profileId && l.date === date);
  const ticks: Entry[] = data.ticks
    .filter((t) => t.profileId === profileId && t.date === date)
    .map((tick) => ({
      type: 'tick', time: tick.time, tick, item: data.routines.find((r) => r.id === tick.itemId),
    }));
  const doses: Entry[] = (log?.doses ?? []).map((d) => ({
    type: 'dose', time: d.at ?? d.time, scheduled: d.time,
    medicine: data.items.find((m) => m.id === d.itemId), skipped: d.skipped,
  }));
  return { entries: byTime([...ticks, ...doses]), log };
}

/** The middle half of the times, widened to whole hours. Needs at least 5 ticks. */
export function usualTime(times: string[]): { from: number; to: number } | null {
  if (times.length < 5) return null;
  const minutes = times
    .map((t) => Number(t.slice(0, 2)) * 60 + Number(t.slice(3)))
    .sort((a, b) => a - b);
  const at = (q: number) => minutes[Math.round(q * (minutes.length - 1))];
  const from = Math.floor(at(0.25) / 60);
  const to = Math.ceil(at(0.75) / 60);
  return { from, to: to === from ? from + 1 : to };
}

/** Takes one from a supply (delta −1) or gives it back (+1). */
function stockOp(data: AppData, itemId: string | undefined, delta: 1 | -1): Op[] {
  const item = data.items.find((i) => i.id === itemId);
  if (!item || item.stock === undefined || item.stock + delta < 0) return [];
  return [{ put: { kind: 'items', value: { ...item, stock: item.stock + delta } } }];
}

export function addTick(data: AppData, item: RoutineItem, tick: RoutineTick): Op[] {
  const products = data.profiles.find((p) => p.id === tick.profileId)?.products;
  const { product } = tick;
  // Cup, cloth and period underwear never reduce stock, and neither does taking something out.
  const supply = tick.out ? undefined
    : product === undefined ? item.supplyId
    : product === 'pad' ? (products?.supply?.pad ?? item.supplyId)
    : product === 'tampon' ? products?.supply?.tampon
    : undefined;
  const stock = stockOp(data, supply, -1);
  const value = stock.length ? { ...tick, used: true, supplyId: supply } : tick;
  return [{ put: { kind: 'ticks', value } }, ...stock];
}

export function removeTicks(data: AppData, ticks: RoutineTick[]): Op[] {
  const ops: Op[] = ticks.map((t) => ({ remove: { kind: 'ticks', id: t.id } }));
  const returned = new Map<string, number>();
  for (const t of ticks) {
    const supply = t.supplyId ?? data.routines.find((r) => r.id === t.itemId)?.supplyId;
    if (t.used && supply) returned.set(supply, (returned.get(supply) ?? 0) + 1);
  }
  for (const [id, count] of returned) {
    const item = data.items.find((i) => i.id === id);
    if (item?.stock !== undefined) {
      ops.push({ put: { kind: 'items', value: { ...item, stock: item.stock + count } } });
    }
  }
  return ops;
}

export function emptyLog(id: string, profileId: string, date: ISODate): DayLog {
  return { id, profileId, date, symptoms: [], moods: [], doses: [] };
}

/** True if the log records nothing at all, so it need not be kept. */
export const isEmptyLog = (log: DayLog) =>
  Object.entries(log).every(
    ([k, v]) =>
      ['id', 'profileId', 'date'].includes(k) || v === undefined || v === false ||
      (Array.isArray(v) && v.length === 0),
  );

/** Records a scheduled dose as taken (or skipped) at `at`; clears it when `at` is undefined. */
export function setDose(
  data: AppData,
  medicine: KitItem,
  date: ISODate,
  time: string,
  at: string | undefined,
  newId: () => string,
  skipped = false,
): Op[] {
  const existing = data.logs.find((l) => l.profileId === medicine.profileId && l.date === date);
  const log = existing ?? emptyLog(newId(), medicine.profileId, date);
  const old = log.doses.find((d) => d.itemId === medicine.id && d.time === time);
  const others = log.doses.filter((d) => d !== old);
  let stock: Op[] = [];
  const takes = at !== undefined && !skipped;
  if (takes && (!old || old.skipped)) stock = stockOp(data, medicine.id, -1);
  if (!takes && old?.used) stock = stockOp(data, medicine.id, 1);
  const used = takes && (old && !old.skipped ? old.used : stock.length > 0);
  const doses = at === undefined
    ? others
    : [...others, { itemId: medicine.id, time, at, ...(used ? { used } : {}), ...(skipped ? { skipped } : {}) }];
  const next = { ...log, doses };
  const op: Op[] = isEmptyLog(next)
    ? existing ? [{ remove: { kind: 'logs', id: log.id } }] : []
    : [{ put: { kind: 'logs', value: next } }];
  return [...op, ...stock];
}

/** The operations that put everything `ops` changes back as it is now. */
export function invert(data: AppData, ops: Op[]): Op[] {
  return ops.map((op): Op => {
    const kind = 'put' in op ? op.put.kind : op.remove.kind;
    const id = 'put' in op ? op.put.value.id : op.remove.id;
    const before = (data[kind] as { id: string }[]).find((x) => x.id === id);
    return before ? ({ put: { kind, value: before } } as Op) : { remove: { kind, id } };
  });
}
