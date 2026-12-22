/* iCalendar (RFC 5545) export. */
import { addDays, diffDays } from './dates';
import { nextDue, packDay } from './medicines';
import type { ISODate, KitItem, Plan } from './types';

export interface IcsEvent {
  uid: string;
  title: string;
  start: ISODate;
  /** Last day, inclusive. All-day events only. */
  end?: ISODate;
  /** 'HH:MM' floating local time; omit for an all-day event. */
  time?: string;
  daily?: boolean;
  /** A repeat rule; takes the place of `daily`. */
  rrule?: string;
  alarmDaysBefore?: number;
  note?: string;
}

export const escapeText = (text: string) =>
  text
    .replace(/\\/g, '\\\\')
    .replace(/;/g, '\\;')
    .replace(/,/g, '\\,')
    .replace(/\r\n|\r|\n/g, '\\n')
    .replace(/[\u0000-\u0008\u000b-\u001f\u007f]/g, '');

const encoder = new TextEncoder();

/** Folds at 75 octets without splitting a UTF-8 character. */
export function foldLine(line: string): string {
  const parts: string[] = [];
  let part = '';
  let size = 0;
  for (const char of line) {
    const bytes = encoder.encode(char).length;
    const limit = parts.length ? 74 : 75; // continuation lines start with a space
    if (size + bytes > limit) {
      parts.push(part);
      part = '';
      size = 0;
    }
    part += char;
    size += bytes;
  }
  parts.push(part);
  return parts.join('\r\n ');
}

const compactDate = (iso: ISODate) => iso.replace(/-/g, '');
const stamp = (now: Date) => now.toISOString().replace(/[-:]/g, '').replace(/\.\d{3}/, '');
/** Rises with every export without storing a counter. */
const sequence = (now: Date) => Math.max(0, Math.floor((now.getTime() - Date.UTC(2025, 0, 1)) / 1000));

export function buildIcs(events: IcsEvent[], now: Date): string {
  // The UIDs below keep the old "@thinkal" suffix, so a re-export updates events already in her calendar.
  const lines = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//LunaCare//LunaCare//EN', 'CALSCALE:GREGORIAN'];
  for (const e of events) {
    lines.push('BEGIN:VEVENT', `UID:${e.uid}`, `DTSTAMP:${stamp(now)}`, `SEQUENCE:${sequence(now)}`);
    if (e.time) {
      lines.push(`DTSTART:${compactDate(e.start)}T${e.time.replace(':', '')}00`, 'DURATION:PT15M');
    } else {
      lines.push(
        `DTSTART;VALUE=DATE:${compactDate(e.start)}`,
        `DTEND;VALUE=DATE:${compactDate(addDays(e.end ?? e.start, 1))}`, // exclusive
      );
    }
    if (e.rrule) lines.push(`RRULE:${e.rrule}`);
    else if (e.daily) lines.push('RRULE:FREQ=DAILY');
    lines.push(`SUMMARY:${escapeText(e.title)}`);
    if (e.note) lines.push(`DESCRIPTION:${escapeText(e.note)}`);
    const trigger = e.alarmDaysBefore ? `-P${e.alarmDaysBefore}D` : e.time ? 'PT0S' : null;
    if (trigger) {
      lines.push(
        'BEGIN:VALARM', 'ACTION:DISPLAY', `DESCRIPTION:${escapeText(e.title)}`,
        `TRIGGER:${trigger}`, 'END:VALARM',
      );
    }
    lines.push('END:VEVENT');
  }
  lines.push('END:VCALENDAR');
  return lines.map(foldLine).join('\r\n') + '\r\n';
}

export const expectedPeriodEvent = (
  profileId: string,
  window: { from: ISODate; to: ISODate },
  title: string,
  note?: string,
): IcsEvent => ({
  note,
  uid: `expected-${profileId}@thinkal`,
  title,
  start: window.from,
  end: window.to,
  alarmDaysBefore: 2,
});

const BYDAY = ['SU', 'MO', 'TU', 'WE', 'TH', 'FR', 'SA'];

/** Repeating reminders for a medicine's schedule. "As needed" and ended ones have none. */
export function medicineEvents(item: KitItem, today: ISODate, title: string): IcsEvent[] {
  if (item.when === 'asNeeded') return [];
  const start = nextDue(item, today);
  if (!start) return [];
  if (item.when === 'pack' && item.pack?.type === '21') {
    // One event for each of six packs; the first has only the days left in it.
    const first = addDays(today, 1 - packDay(item, today));
    const number = Math.floor(diffDays(first, item.start!) / 28);
    const from = first < item.start! ? item.start! : first;
    return Array.from({ length: 6 }, (_, k) => {
      const pack = addDays(from, k * 28);
      const begin = k === 0 && today > pack ? today : pack;
      const count = 21 - diffDays(begin, pack);
      return count < 1 ? [] : item.times.map((time): IcsEvent => ({
        uid: `med-${item.id}-${time.replace(':', '')}-${Math.max(0, number) + k + 1}@thinkal`,
        title, start: begin, time, rrule: `FREQ=DAILY;COUNT=${count}`,
      }));
    }).flat();
  }
  const rule =
    item.when === 'weekdays' ? `FREQ=WEEKLY;BYDAY=${(item.days ?? []).map((d) => BYDAY[d]).join(',')}`
    : item.when === 'interval' && item.every ? `FREQ=DAILY;INTERVAL=${item.every}`
    : 'FREQ=DAILY';
  const until = item.end ? `;UNTIL=${compactDate(item.end)}T235959` : '';
  return item.times.map((time) => ({
    uid: `med-${item.id}-${time.replace(':', '')}@thinkal`,
    title,
    start,
    time,
    daily: true,
    rrule: rule + until,
  }));
}

export const planEvent = (plan: Plan, title: string): IcsEvent => ({
  uid: `plan-${plan.id}@thinkal`,
  title,
  start: plan.start,
  end: plan.end,
});

/** A daily-list item at a time she chooses. */
export const listItemEvent = (itemId: string, time: string, today: ISODate, title: string): IcsEvent => ({
  uid: `item-${itemId}@thinkal`,
  title,
  start: today,
  time,
  daily: true,
});
