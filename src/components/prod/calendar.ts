/* One timed event, some hours from a change, with a neutral title. */
import { addDays } from '@/lib/dates';
import { download, holdLock } from '@/lib/device';
import { buildIcs } from '@/lib/ics';
import type { ISODate } from '@/lib/types';

export function addReminder(profileId: string, from: { date: ISODate; time: string }, hours: number, title: string) {
  const total = Number(from.time.slice(0, 2)) * 60 + Number(from.time.slice(3)) + hours * 60;
  const two = (n: number) => String(n).padStart(2, '0');
  const time = `${two(Math.floor(total / 60) % 24)}:${two(total % 60)}`;
  holdLock();
  download('lunacare-reminder.ics',
    buildIcs([{ uid: `prod-${profileId}@thinkal`, title, start: addDays(from.date, Math.floor(total / 1440)), time }], new Date()),
    'text/calendar');
}
