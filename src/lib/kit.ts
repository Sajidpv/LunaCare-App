import { addDays } from './dates';
import type { ISODate, KitItem, Purchase } from './types';

export const isLow = (item: KitItem) =>
  !item.archived && item.stock !== undefined && item.lowAt !== undefined &&
  item.stock <= item.lowAt;

/** 'YYYY-MM' of the month `back` months before the month of `today`. */
export function monthBefore(today: ISODate, back: number): string {
  let month = `${today.slice(0, 7)}-01`;
  for (let i = 0; i < back; i++) month = `${addDays(month, -1).slice(0, 7)}-01`;
  return month.slice(0, 7);
}

/** Totals in paise for the last `count` months, oldest first. */
export const monthTotals = (purchases: Purchase[], today: ISODate, count = 6) =>
  Array.from({ length: count }, (_, i) => {
    const month = monthBefore(today, count - 1 - i);
    return {
      month,
      paise: purchases.filter((p) => p.date.startsWith(month)).reduce((sum, p) => sum + p.paise, 0),
    };
  });

/** Rupees typed by her, as whole paise. Null if it is not an amount. */
export function parseRupees(text: string): number | null {
  const clean = text.replace(/[₹,\s]/g, '');
  if (!/^\d{1,7}(\.\d{1,2})?$/.test(clean)) return null;
  return Math.round(Number(clean) * 100);
}

export const formatRupees = (paise: number) =>
  `₹${new Intl.NumberFormat('en-IN', { maximumFractionDigits: 2 }).format(paise / 100)}`;
