/* Doctor visits, contacts and their linked appointments. Records only. */
import { addDays, diffDays } from './dates';
import type { Op } from './store';
import type { AppData, AskItem, ISODate, Plan, Visit } from './types';

/** `tel:` with everything but digits and a leading plus removed, so nothing else can be dialled. */
export function telHref(phone: string): string {
  const digits = phone.replace(/\D/g, '');
  return `tel:${phone.trim().startsWith('+') ? '+' : ''}${digits}`;
}

export const isPhone = (phone: string) => /^[+0-9 ()-]{3,20}$/.test(phone) && /\d/.test(phone);

export const newestFirst = <T extends { date: ISODate }>(rows: T[]) =>
  [...rows].sort((a, b) => b.date.localeCompare(a.date));

export const openTests = (visit: Visit) => visit.tests.filter((t) => !t.done);

export function searchVisits(visits: Visit[], text: string, openOnly: boolean): Visit[] {
  const q = text.trim().toLocaleLowerCase();
  return newestFirst(visits).filter(
    (v) =>
      (!openOnly || openTests(v).length > 0) &&
      (!q || [v.doctor, v.place, v.reason, v.said, ...v.tests.flatMap((t) => [t.name, t.note])]
        .some((x) => x?.toLocaleLowerCase().includes(q))),
  );
}

/**
 * The one appointment linked to a record: made, moved or removed with its next date.
 * Returns the id to keep on the record.
 */
export function linkedPlan(
  plans: Plan[], planId: string | undefined,
  next: { date: ISODate; title: string; profileId: string } | null, newId: () => string,
): { planId?: string; ops: Op[] } {
  const old = plans.find((p) => p.id === planId);
  if (!next) return { ops: old ? [{ remove: { kind: 'plans', id: old.id } }] : [] };
  const value: Plan = {
    ...(old ?? { id: newId(), profileId: next.profileId, title: next.title, kind: 'appointment' as const }),
    start: next.date,
    end: next.date,
  };
  return { planId: value.id, ops: [{ put: { kind: 'plans', value } }] };
}

/** The next visit date of a profile: the earliest linked appointment from today on. */
export function nextVisit(data: AppData, profileId: string, today: ISODate): Plan | undefined {
  const ids = new Set(data.visits.filter((v) => v.profileId === profileId).map((v) => v.planId));
  return data.plans.filter((p) => ids.has(p.id) && p.start >= today).sort((a, b) => a.start.localeCompare(b.start))[0];
}

/** Today's neutral notice: a visit within 3 days, or tests still open the day before one. */
export function visitNotice(data: AppData, profileId: string, today: ISODate) {
  const next = nextVisit(data, profileId, today);
  if (!next) return null;
  const days = diffDays(next.start, today);
  const tests = next.start === addDays(today, 1) &&
    data.visits.some((v) => v.profileId === profileId && openTests(v).length > 0);
  return days <= 3 ? { date: next.start, tests } : null;
}

export const asksFor = (data: AppData, profileId: string, list: AskItem['list']) =>
  data.asks.filter((a) => a.profileId === profileId && a.list === list).sort((a, b) => a.order - b.order);
