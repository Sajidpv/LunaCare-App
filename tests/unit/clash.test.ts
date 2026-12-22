import { describe, expect, it } from 'vitest';
import { clash } from '@/lib/cycle/clash';
import { addDays } from '@/lib/dates';
import { cycles, period, profile } from './helpers';

const list = cycles('2026-01-01', [28, 28, 28]); // m 28, h 2, p 5
const last = list.at(-1)!.start;
const day = (n: number) => addDays(last, n);
const today = day(10);
const ask = (from: number, to: number, periods = list, now = today) =>
  clash({ start: day(from), end: day(to) }, periods, profile(), now).result;

describe('clash check', () => {
  it('grades overlap', () => {
    expect(ask(28, 28)).toBe('likely'); // single day on the centre
    expect(ask(26, 27)).toBe('possible');
    expect(ask(33, 34)).toBe('possible');
    expect(ask(15, 20)).toBe('unlikely');
    expect(ask(40, 45)).toBe('unlikely');
  });

  it('admits when it is too far to estimate', () => {
    expect(ask(300, 302)).toBe('tooFar');
  });

  it('has no answer without data', () => {
    expect(ask(20, 22, [])).toBe('noData');
  });

  it('counts an open period', () => {
    const open = [...list.slice(0, -1), period(last, null)];
    expect(ask(2, 3, open, day(1))).toBe('likely');
  });

  it('follows the shifted window when late', () => {
    const now = day(40);
    expect(ask(40, 40, list, now)).toBe('likely');
    expect(ask(68, 68, list, now)).toBe('likely');
  });

  it('rejects reversed or past plans', () => {
    expect(ask(30, 29)).toBe('invalid');
    expect(ask(5, 9)).toBe('invalid');
  });
});
