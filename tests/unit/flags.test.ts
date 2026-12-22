import { describe, expect, it } from 'vitest';
import { flags, visibleFlags, type FlagId } from '@/lib/cycle/flags';
import { symptomPatterns } from '@/lib/cycle/patterns';
import { addDays } from '@/lib/dates';
import type { DayLog, Period, Profile } from '@/lib/types';
import { cycles, log, period, profile } from './helpers';

const FIRST = '2026-01-01';

function run(periods: Period[], logs: DayLog[] = [], p: Profile = profile(), today?: string) {
  return flags(p, periods, logs, today ?? addDays(periods.at(-1)?.start ?? FIRST, 6));
}
const level = (list: ReturnType<typeof run>, id: FlagId) => list.find((f) => f.id === id)?.level;

describe('doctor flags', () => {
  it('1: needs two of six intervals outside the range', () => {
    expect(level(run(cycles(FIRST, [23, 28])), 'cycleLength')).toBeUndefined();
    expect(level(run(cycles(FIRST, [23, 39])), 'cycleLength')).toBe('mention');
    expect(level(run(cycles(FIRST, [24, 38])), 'cycleLength')).toBeUndefined();
    const teen = profile({ stage: 'firstPeriods' });
    expect(level(run(cycles(FIRST, [21, 45]), [], teen), 'cycleLength')).toBeUndefined();
    expect(level(run(cycles(FIRST, [20, 46]), [], teen), 'cycleLength')).toBe('mention');
  });

  it('2: needs a spread over 9 across 4 intervals', () => {
    expect(level(run(cycles(FIRST, [25, 35, 30])), 'variation')).toBeUndefined();
    expect(level(run(cycles(FIRST, [25, 34, 30, 30])), 'variation')).toBeUndefined();
    expect(level(run(cycles(FIRST, [25, 35, 30, 30])), 'variation')).toBe('mention');
  });

  it('3: more than 90 days without a period', () => {
    const one = [period(FIRST)];
    expect(level(run(one, [], profile(), addDays(FIRST, 90)), 'noPeriod')).toBeUndefined();
    expect(level(run(one, [], profile(), addDays(FIRST, 91)), 'noPeriod')).toBe('soon');
  });

  it('skips 1–3 with hormonal contraception', () => {
    const p = profile({ hormonal: true });
    const list = cycles(FIRST, [20, 45, 20, 45]);
    expect(run(list, [], p, addDays(list.at(-1)!.start, 120))).toEqual([]);
  });

  it('4: long bleeding', () => {
    expect(level(run([period(FIRST, 8)]), 'longBleeding')).toBeUndefined();
    expect(level(run([period(FIRST, 9)]), 'longBleeding')).toBe('mention');
    expect(level(run([period(FIRST, 9), period('2026-01-29', 9)]), 'longBleeding')).toBe('soon');
    const teen = profile({ stage: 'firstPeriods' });
    expect(level(run([period(FIRST, 8)], [], teen), 'longBleeding')).toBe('mention');
    const open = period(FIRST, null, { bleedThrough: addDays(FIRST, 8) });
    expect(level(run([open]), 'longBleeding')).toBe('mention');
  });

  it('5: soaking in the last two cycles', () => {
    const list = cycles(FIRST, [28, 28]);
    expect(level(run(list, [log(list[1].start, { soaking: true })]), 'soaking')).toBe('soon');
    expect(level(run(list, [log(list[0].start, { soaking: true })]), 'soaking')).toBeUndefined();
  });

  it('6: severe pain in two of the last three cycles', () => {
    const list = cycles(FIRST, [28, 28, 28]);
    const pain = (i: number) => log(list[i].start, { pain: 3 });
    expect(level(run(list, [pain(3)]), 'severePain')).toBeUndefined();
    expect(level(run(list, [pain(0), pain(3)]), 'severePain')).toBeUndefined();
    expect(level(run(list, [pain(1), pain(3)]), 'severePain')).toBe('mention');
  });

  it('7: spotting outside periods on three days', () => {
    const list = [period(FIRST)];
    const spot = (n: number) => log(addDays(FIRST, n), { flow: 'spotting' });
    const today = addDays(FIRST, 30);
    expect(level(run(list, [spot(10), spot(11)], profile(), today), 'spotting')).toBeUndefined();
    expect(level(run(list, [spot(1), spot(10), spot(11)], profile(), today), 'spotting')).toBeUndefined();
    expect(level(run(list, [spot(10), spot(11), spot(12)], profile(), today), 'spotting')).toBe('mention');
    expect(level(run(list, [spot(10), spot(11), spot(12)], profile(), addDays(FIRST, 75)), 'spotting'))
      .toBeUndefined();
  });

  it('8: any bleeding during pregnancy', () => {
    const p = profile({ stage: 'pregnant', pregnancy: { basis: 'lmp', date: FIRST, startedOn: '2026-02-01' } });
    expect(level(run([], [log('2026-03-01', { flow: 'spotting' })], p, '2026-03-02'), 'pregnancyBleeding'))
      .toBe('now');
    expect(run([], [log('2026-01-15', { flow: 'medium' })], p, '2026-03-02')).toEqual([]);
    expect(run([period(FIRST)], [], p, '2026-08-01')).toEqual([]);
  });

  it('brings a dismissed flag back only when its data changes', () => {
    const found = run([period(FIRST, 9)]);
    const dismissed = { 'flag:longBleeding': found[0].signature };
    expect(visibleFlags(found, dismissed)).toEqual([]);
    expect(visibleFlags(run([period(FIRST, 9), period('2026-01-29', 9)]), dismissed)).toHaveLength(1);
  });
});

describe('symptom patterns', () => {
  it('reports a symptom seen in at least two cycles, by cycle day', () => {
    const list = cycles(FIRST, [28, 28, 28]);
    const cramps = (i: number, n: number) => log(addDays(list[i].start, n), { symptoms: ['cramps'] });
    const logs = [cramps(0, 0), cramps(0, 1), cramps(0, 27), cramps(1, 0), cramps(1, 1)];
    expect(symptomPatterns(profile(), list, logs)).toEqual([
      { symptom: 'cramps', fromDay: 1, toDay: 2, inCycles: 2, ofCycles: 3 },
    ]);
    expect(symptomPatterns(profile(), list, logs.slice(0, 2))).toEqual([]);
  });
});
