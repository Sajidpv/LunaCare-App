import { describe, expect, it } from 'vitest';
import { estimate } from '@/lib/cycle/estimate';
import { pregnancyProgress, stopPregnancy } from '@/lib/cycle/pregnancy';
import { addDays } from '@/lib/dates';
import { cycles, period, profile } from './helpers';

const LMP = '2026-03-01';
const base = { date: LMP, startedOn: '2026-04-10' };

describe('pregnancy', () => {
  it('agrees between the LMP and due-date paths', () => {
    const today = '2026-07-15';
    const a = pregnancyProgress({ ...base, basis: 'lmp' }, today);
    const b = pregnancyProgress({ ...base, basis: 'dueDate', date: addDays(LMP, 280) }, today);
    expect(a).toEqual(b);
    expect(a.dueDate).toBe('2026-12-06');
  });

  it('marks day 280, 294 and 301', () => {
    const at = (n: number) => pregnancyProgress({ ...base, basis: 'lmp' }, addDays(LMP, n));
    expect(at(280)).toMatchObject({ week: 40, day: 0, valid: true, contactHospital: false });
    expect(at(294).contactHospital).toBe(false);
    expect(at(295).contactHospital).toBe(true);
    expect(at(301).valid).toBe(true);
    expect(at(302).valid).toBe(false);
    expect(at(-1).valid).toBe(false);
  });

  it('restarts estimates after stopping', () => {
    const before = cycles('2026-01-01', [29, 30]); // the last one starts 2026-03-01
    const p = profile({ stage: 'pregnant', pregnancy: { ...base, basis: 'lmp' } });
    const stopped = stopPregnancy(p, '2026-08-01');
    expect(stopped).toMatchObject({ stage: 'cycling', pastPregnancies: [{ from: LMP, to: '2026-08-01' }] });
    expect(stopped.pregnancy).toBeUndefined();
    expect(estimate(before, stopped).confidence).toBe('none');
    const later = [...before, period('2026-09-10'), period('2026-10-08')];
    expect(estimate(later, stopped).lengths).toEqual([28]);
  });
});
