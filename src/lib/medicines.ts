/* When her medicines are due. The app records what she types; it never suggests one. */
import { addDays, diffDays, weekday } from './dates';
import type { AppData, Dose, ISODate, KitItem } from './types';

export const SCHEDULES = ['daily', 'weekdays', 'interval', 'period', 'asNeeded', 'pack'] as const;
export type Schedule = (typeof SCHEDULES)[number];
export const PURPOSES = ['pregnancy', 'pcos', 'period', 'other', 'contraception'] as const;
export type Purpose = (typeof PURPOSES)[number];

/** `period` says whether `date` is a period day. "As needed" is never due. */
export function dueOn(item: KitItem, date: ISODate, period: boolean): boolean {
  if ((item.start && date < item.start) || (item.end && date > item.end)) return false;
  switch (item.when) {
    case 'asNeeded': return false;
    case 'pack': return !!item.start && (item.pack?.type !== '21' || packDay(item, date) <= 21);
    case 'period': return period;
    case 'weekdays': return !!item.days?.includes(weekday(date));
    case 'interval': return !item.start || !item.every || diffDays(date, item.start) % item.every === 0;
    default: return true;
  }
}

/** 1–28: where `date` falls in the pack that began on `start`. */
export const packDay = (item: KitItem, date: ISODate) => (((diffDays(date, item.start!) % 28) + 28) % 28) + 1;

/** The day before `today` if a pill was due then and nothing was recorded. */
export function unmarkedPill(data: AppData, item: KitItem, today: ISODate): ISODate | undefined {
  const date = addDays(today, -1);
  if (item.when !== 'pack' || item.archived || !dueOn(item, date, false)) return undefined;
  const doses = data.logs.find((l) => l.profileId === item.profileId && l.date === date)?.doses ?? [];
  return doses.some((d) => d.itemId === item.id) ? undefined : date;
}

/** The first day from `today` on which it is due by the calendar, or undefined if it has ended. */
export function nextDue(item: KitItem, today: ISODate): ISODate | undefined {
  const from = item.start && item.start > today ? item.start : today;
  for (let i = 0; i <= 366; i++) {
    const date = addDays(from, i);
    if (dueOn(item, date, true)) return date;
  }
  return undefined;
}

/** Every dose recorded for one medicine, newest first. */
export const doseHistory = (data: AppData, item: KitItem): (Dose & { date: ISODate })[] =>
  data.logs
    .filter((l) => l.profileId === item.profileId)
    .flatMap((l) => l.doses.filter((d) => d.itemId === item.id).map((d) => ({ ...d, date: l.date })))
    .sort((a, b) => b.date.localeCompare(a.date) || (b.at ?? b.time).localeCompare(a.at ?? a.time));
