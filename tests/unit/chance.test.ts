/* The reported case: one period, 16–21 December, seen on 22 December. */
import { beforeAll, describe, expect, it } from 'vitest';
import { loadStrings, translate } from '@/i18n';
import { chance, DAY_LEVELS } from '@/lib/cycle/chance';
import { clash } from '@/lib/cycle/clash';
import { estimate, forecast } from '@/lib/cycle/estimate';
import { nextWords } from '@/lib/nextText';
import { addDays } from '@/lib/dates';
import { cycles, period, profile } from './helpers';

const today = '2026-12-22';
const hers = [period('2026-12-16', 6)];
const known = () => {
  const c = chance(hers, profile(), today);
  if (!c.show) throw new Error(c.reason);
  return c;
};

describe('her next period', () => {
  beforeAll(() => loadStrings('en', ['core']));

  it('keeps the windows: they are for the first day, not the length', () => {
    const windows = forecast(estimate(hers, profile()), today)!.windows;
    expect(windows.map((w) => [w.center, w.from, w.to])).toEqual([
      ['2027-01-13', '2027-01-06', '2027-01-20'],
      ['2027-02-10', '2027-01-31', '2027-02-20'],
    ]);
  });

  it('says one likely date first, then the range and the length', () => {
    const e = estimate(hers, profile());
    const words = nextWords(forecast(e, today)!.windows[0], 'en');
    expect(translate('en', 'next.around', words)).toBe('Next period around 13 January');
    expect(translate('en', 'next.could', words)).toBe('Could start between 6 and 20 January.');
    expect(translate('en', 'next.lasts', { n: e.p })).toBe('Usually lasts about 6 days.');
  });

  it('gives plans the likely day as well as the range', () => {
    expect(clash({ start: '2027-01-13', end: '2027-01-14' }, hers, profile(), today).range)
      .toEqual({ from: '2027-01-06', to: '2027-01-20', center: '2027-01-13' });
  });
});

describe('daily pregnancy chance', () => {
  it('has a level for every day from today to the next likely period', () => {
    const c = known();
    expect([c.ovulation, c.from, c.to, c.rough, c.m]).toEqual(['2026-12-30', today, '2027-01-12', true, 28]);
    for (let d = c.from; d <= c.to; d = addDays(d, 1)) expect(DAY_LEVELS).toContain(c.on(d));
    expect(c.on(addDays(c.from, -1))).toBeUndefined();
    expect(c.on('2027-01-13')).toBeUndefined();
  });

  it('places the levels around ovulation', () => {
    const on = known().on;
    const days = (from: string, n: number) => Array.from({ length: n }, (_, i) => on(addDays(from, i)));
    expect(days('2026-12-22', 3)).toEqual(['low', 'low', 'low']);
    expect(days('2026-12-25', 7)).toEqual(['medium', 'medium', 'medium', 'high', 'high', 'ovulation', 'medium']);
    expect(days('2027-01-01', 2)).toEqual(['low', 'low']);
  });

  it('shows period days as period', () => {
    const c = chance(hers, profile(), '2026-12-18');
    expect(c.show && [c.on('2026-12-18'), c.on('2026-12-21'), c.on('2026-12-22')]).toEqual(['period', 'period', 'low']);
    const open = chance([period('2026-12-20', null)], profile(), today);
    expect(open.show && [open.on(today), open.on('2026-12-24'), open.on('2026-12-25')]).toEqual(['period', 'period', 'low']);
  });

  it('uses her own cycle length, and is not rough after three cycles', () => {
    const own = chance(hers, profile({ typicalCycle: 32 }), today);
    expect(own.show && [own.ovulation, own.m, own.rough]).toEqual(['2027-01-03', 32, true]);
    const steady = chance(cycles('2026-09-23', [28, 28, 28]), profile(), today);
    expect(steady.show && steady.rough).toBe(false);
  });

  it('is hidden, with the reason, when it cannot be estimated', () => {
    const why = (c: ReturnType<typeof chance>) => (c.show ? 'shown' : c.reason);
    expect(why(chance(hers, profile({ birthYear: 2012, birthMonth: 1 }), today))).toBe('young');
    expect(why(chance(hers, profile({ stage: 'firstPeriods' }), today))).toBe('young');
    expect(why(chance(hers, profile({ stage: 'pregnant' }), today))).toBe('pregnant');
    expect(why(chance(hers, profile({ hormonal: true }), today))).toBe('hormonal');
    expect(why(chance(hers, profile({ peri: { on: true, since: '2026-01-01' } }), today))).toBe('peri');
    expect(why(chance(hers, profile({ showFertile: false }), today))).toBe('off');
    expect(why(chance([], profile(), today))).toBe('noData');
    expect(why(chance(hers, profile(), '2027-01-21'))).toBe('late');
    expect(why(chance(hers, profile(), '2027-04-01'))).toBe('lapsed');
    const irregular = cycles('2026-08-01', [24, 35]);
    expect(why(chance(irregular, profile(), addDays(irregular.at(-1)!.start, 7)))).toBe('irregular');
  });

  it('still answers between the likely day and the end of the range', () => {
    const c = chance(hers, profile(), '2027-01-15');
    expect(c.show && c.on('2027-01-15')).toBe('low');
  });
});
