import { describe, expect, it } from 'vitest';
import { status } from '@/lib/cycle/status';
import { addDays } from '@/lib/dates';
import { cycles, period, profile } from './helpers';

const START = '2026-06-01';
const day = (n: number) => addDays(START, n);
const kind = (periods: ReturnType<typeof period>[], today: string, p = profile()) =>
  status(periods, p, today).kind;

describe('status', () => {
  it('reports pregnancy first', () => {
    const p = profile({ stage: 'pregnant', pregnancy: { basis: 'lmp', date: START, startedOn: day(40) } });
    expect(status([period(START, null)], p, day(101))).toMatchObject({
      kind: 'pregnant', progress: { week: 14, day: 3 },
    });
  });

  it('reports no periods', () => expect(kind([], START)).toBe('none'));

  it('switches from bleeding to confirmEnd after day 10', () => {
    const open = [period(START, null)];
    expect(status(open, profile(), day(9))).toMatchObject({ kind: 'bleeding', day: 10 });
    expect(kind(open, day(10))).toBe('confirmEnd');
  });

  it('extends bleeding after "Still bleeding"', () => {
    const open = [period(START, null, { bleedThrough: day(12) })];
    expect(kind(open, day(13))).toBe('bleeding');
    expect(kind(open, day(14))).toBe('confirmEnd');
  });

  const one = [period(START)]; // m 28, h 7: window days 21–35

  it('moves through upcoming, due and late', () => {
    expect(status(one, profile(), day(20))).toMatchObject({ kind: 'upcoming', daysUntil: 1, rough: true });
    expect(kind(one, day(21))).toBe('due');
    expect(kind(one, day(35))).toBe('due');
    expect(status(one, profile(), day(36))).toMatchObject({ kind: 'late', days: 8, rough: true });
  });

  it('lapses after more than 90 days', () => {
    expect(kind(one, day(90))).toBe('late');
    expect(status(one, profile(), day(91))).toEqual({ kind: 'lapsed', days: 91 });
  });

  it('restarts after a pregnancy', () => {
    const p = profile({ pastPregnancies: [{ from: START, to: day(200) }] });
    expect(kind(one, day(210), p)).toBe('none');
    expect(kind([...one, period(day(220))], day(225), p)).toBe('upcoming');
  });

  it('is not rough with three usable cycles', () => {
    const list = cycles('2026-01-01', [28, 28, 28]);
    expect(status(list, profile(), addDays(list.at(-1)!.start, 10))).toMatchObject({ rough: false });
  });

  // The start button must never show while today is inside a logged period.
  it('stays on the period day when the logged end is today or later', () => {
    const endsToday = [period(START, 5)];
    expect(status(endsToday, profile(), day(4))).toMatchObject({ kind: 'bleeding', day: 5 });
    expect(status([period(START, 8)], profile(), day(3))).toMatchObject({ kind: 'bleeding', day: 4 });
    expect(kind(endsToday, day(5))).toBe('upcoming');
  });
});
