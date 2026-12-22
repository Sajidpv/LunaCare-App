import { describe, expect, it } from 'vitest';
import { estimate, forecast } from '@/lib/cycle/estimate';
import { addDays } from '@/lib/dates';
import { cycles, period, profile } from './helpers';

const FIRST = '2026-01-01';

describe('estimate', () => {
  it('handles no periods', () => {
    const e = estimate([], profile());
    expect(e.confidence).toBe('none');
    expect(forecast(e, '2026-06-01')).toBeNull();
  });

  it('uses priors with a single period', () => {
    const one = [period(FIRST)];
    expect(estimate(one, profile())).toMatchObject({ m: 28, h: 7, confidence: 'rough' });
    expect(estimate(one, profile({ typicalCycle: 35 }))).toMatchObject({ m: 35, h: 5 });
    expect(estimate(one, profile({ stage: 'firstPeriods' }))).toMatchObject({ m: 32, h: 7 });
  });

  it('blends, then takes the median', () => {
    expect(estimate(cycles(FIRST, [30]), profile())).toMatchObject({ m: 29, h: 4 });
    expect(estimate(cycles(FIRST, [28, 30, 27]), profile())).toMatchObject({
      m: 28, h: 2, confidence: 'steady',
    });
    const varied = cycles(FIRST, [26, 34, 29, 41]);
    expect(estimate(varied, profile())).toMatchObject({ m: 32, h: 8, confidence: 'irregular' });
  });

  it('calls a spread of 9 steady and 10 irregular', () => {
    expect(estimate(cycles(FIRST, [25, 30, 34]), profile()).confidence).toBe('steady');
    expect(estimate(cycles(FIRST, [25, 30, 35]), profile()).confidence).toBe('irregular');
  });

  it('uses only the last 6 usable cycles', () => {
    const e = estimate(cycles(FIRST, [60, 60, 28, 28, 28, 28, 28, 28]), profile());
    expect(e).toMatchObject({ n: 6, m: 28, spread: 0 });
  });

  it('ignores out of range, excluded and pregnancy intervals', () => {
    expect(estimate(cycles(FIRST, [14, 91]), profile()).n).toBe(0);
    expect(estimate(cycles(FIRST, [15, 90]), profile()).lengths).toEqual([15, 90]);

    const periods = cycles(FIRST, [28, 40, 28]);
    periods[1] = { ...periods[1], excludeCycle: true };
    expect(estimate(periods, profile()).lengths).toEqual([28, 28]);

    const list = cycles(FIRST, [28, 30, 29]);
    const after = profile({ pastPregnancies: [{ from: list[1].start, to: list[2].start }] });
    expect(estimate(list, after).lengths).toEqual([29]);
  });

  it('lets "always use my own numbers" win', () => {
    const p = profile({ typicalCycle: 40, alwaysUseTypical: true });
    expect(estimate(cycles(FIRST, [28, 28, 28]), p).m).toBe(40);
  });

  it('takes period length from recorded ends', () => {
    expect(estimate([period(FIRST, null)], profile()).p).toBe(5);
    expect(estimate([period(FIRST, null)], profile({ typicalPeriod: 14 })).p).toBe(10);
    expect(estimate(cycles(FIRST, [28], 3), profile()).p).toBe(3);
  });
});

describe('forecast', () => {
  it('starts today when late and counts later centres from there', () => {
    const e = estimate([period(FIRST)], profile()); // m 28, h 7
    const today = addDays(FIRST, 40);
    const f = forecast(e, today)!;
    expect(f.late).toBe(true);
    expect(f.windows[0]).toMatchObject({ center: today, from: today, to: addDays(today, 7) });
    expect(f.windows[1].center).toBe(addDays(today, 28));
    expect(forecast(e, addDays(FIRST, 35))!.late).toBe(false);
  });

  it('never starts the first window before day 15', () => {
    const e = estimate([period(FIRST)], profile({ typicalCycle: 18 }));
    expect(forecast(e, FIRST)!.windows[0].from).toBe(addDays(FIRST, 15));
  });

  it('widens with distance and limits how far ahead it looks', () => {
    const steady = estimate(cycles(FIRST, [28, 28, 28]), profile());
    expect(steady).toMatchObject({ h: 2, p: 5, m: 28 });
    const f = forecast(steady, steady.lastStart!)!;
    expect(f.windows.map((w) => w.h)).toEqual([2, 3, 4, 4, 5, 5]);

    const wide = estimate([period(FIRST)], profile());
    expect(forecast(wide, FIRST)!.windows).toHaveLength(2);
    expect(forecast({ ...wide, m: 15 }, FIRST)!.windows).toHaveLength(1);
  });

  it('gives nothing after more than 90 days', () => {
    const e = estimate([period(FIRST)], profile());
    expect(forecast(e, addDays(FIRST, 90))).not.toBeNull();
    expect(forecast(e, addDays(FIRST, 91))).toBeNull();
  });
});
