/* Tightening times and the alerts drawn from them. An alert only ever raises concern. */
import type { TighteningRow } from '../types';
import { TERM_DAYS } from './weeks';

export const MAX_ROWS = 200;

/** In order of priority. */
export const ALERTS = ['preterm', 'long', 'six', 'five'] as const;
export type Alert = (typeof ALERTS)[number];

export const isPreterm = (ageDays: number | undefined) => ageDays === undefined || ageDays < TERM_DAYS;

/** What the times themselves show, first match. */
export function rowsAlert(rows: TighteningRow[], now: number): Alert | null {
  // Only the open last row is still running; an older one without an end says nothing about length.
  if (rows.some((r, i) => (r.e ?? (i === rows.length - 1 ? now : r.s)) - r.s > 120_000)) return 'long';
  if (rows.some((r, i) => i >= 5 && r.s - rows[i - 5].s <= 600_000)) return 'six';
  const n = rows.length;
  if (n >= 3 && rows[n - 1].s - rows[n - 2].s <= 300_000 && rows[n - 2].s - rows[n - 3].s <= 300_000) return 'five';
  return null;
}

/** The higher of two, so that one once shown is never replaced by a milder one. */
export function higherAlert(a: Alert | null | undefined, b: Alert | null | undefined): Alert | null {
  if (!a || !b) return a ?? b ?? null;
  return ALERTS.indexOf(a) <= ALERTS.indexOf(b) ? a : b;
}

export const contractionAlert = (
  rows: TighteningRow[], now: number, ageDays: number | undefined, seen?: Alert,
): Alert | null => (isPreterm(ageDays) ? 'preterm' : higherAlert(seen, rowsAlert(rows, now)));

export const startRow = (rows: TighteningRow[], now: number): TighteningRow[] =>
  rows.length >= MAX_ROWS ? rows : [...rows, { s: Math.max(now, rows.at(-1)?.s ?? 0) }];

export const stopRow = (rows: TighteningRow[], now: number): TighteningRow[] =>
  rows.map((r, i) => (i === rows.length - 1 && r.e === undefined ? { s: r.s, e: Math.max(now, r.s) } : r));

/** Takes back the last tap. */
export function undoTap(rows: TighteningRow[]): TighteningRow[] {
  const last = rows.at(-1);
  if (!last) return rows;
  return last.e === undefined ? rows.slice(0, -1) : [...rows.slice(0, -1), { s: last.s }];
}

export const running = (rows: TighteningRow[]) => !!rows.length && rows[rows.length - 1].e === undefined;

/** Whole seconds as m:ss. */
export function span(ms: number): string {
  const s = Math.round(ms / 1000);
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
}
