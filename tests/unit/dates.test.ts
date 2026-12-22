import { describe, expect, it } from 'vitest';
import {
  addDays, diffDays, formatRange, fromDay, isISODate, msUntilLocalMidnight, todayLocal, toDay, weekday,
} from '@/lib/dates';

describe('dates', () => {
  it('handles leap days and year boundaries', () => {
    expect(addDays('2028-02-28', 1)).toBe('2028-02-29');
    expect(addDays('2027-02-28', 1)).toBe('2027-03-01');
    expect(addDays('2026-12-31', 1)).toBe('2027-01-01');
    expect(diffDays('2027-01-01', '2026-01-01')).toBe(365);
  });

  it('is unaffected by DST weeks', () => {
    for (const start of ['2026-03-07', '2026-03-28', '2026-10-24', '2026-10-31']) {
      expect(diffDays(addDays(start, 7), start)).toBe(7);
      expect(addDays(addDays(start, 1), 1)).toBe(addDays(start, 2));
    }
  });

  it('round trips 10,000 days', () => {
    const first = toDay('2000-01-01');
    let previous = '';
    for (let d = first; d < first + 10_000; d++) {
      const iso = fromDay(d);
      expect(toDay(iso)).toBe(d);
      expect(iso > previous).toBe(true);
      previous = iso;
    }
  });

  it('rejects impossible dates', () => {
    for (const bad of ['2026-02-29', '2026-13-01', '2026-1-1', '', 20260101]) {
      expect(isISODate(bad)).toBe(false);
    }
  });

  it('uses the local calendar day', () => {
    expect(todayLocal(new Date(2026, 11, 31, 23, 59))).toBe('2026-12-31');
    expect(todayLocal(new Date(2027, 0, 1, 0, 0))).toBe('2027-01-01');
    expect(msUntilLocalMidnight(new Date(2026, 5, 1, 23, 0))).toBe(3_600_000);
  });

  it('knows weekdays and formats without shifting the day', () => {
    expect(weekday('2026-12-22')).toBe(2);
    expect(formatRange('2027-01-06', '2027-01-10', 'en')).toMatch(/^6\s*–\s*10 January$/);
    expect(formatRange('2027-01-06', '2027-01-10', 'ml')).toMatch(/6.*10/);
  });
});
