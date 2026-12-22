import { describe, expect, it } from 'vitest';
import { planSave, type SaveOptions } from '@/lib/cycle/periods';
import { period } from './helpers';

const options: SaveOptions = { today: '2026-12-22', periodLength: 5 };
const plan = (existing: ReturnType<typeof period>[], candidate: ReturnType<typeof period>, extra = {}) =>
  planSave(existing, candidate, { ...options, ...extra });

describe('saving periods', () => {
  it('saves a plain period', () => {
    expect(plan([], period('2026-03-01'))).toMatchObject({ kind: 'save', closed: [], removeIds: [] });
  });

  it('proposes a merge for overlapping ranges', () => {
    const r = plan([period('2026-03-01')], period('2026-03-04'));
    expect(r).toMatchObject({
      kind: 'merge',
      period: { id: 'per-2026-03-01', start: '2026-03-01', end: '2026-03-08' },
      removeIds: [],
    });
  });

  it('merges with one clear day but not two', () => {
    expect(plan([period('2026-03-01')], period('2026-03-07')).kind).toBe('merge');
    expect(plan([period('2026-03-01')], period('2026-03-08')).kind).toBe('tooClose');
  });

  it('merges on both sides', () => {
    const r = plan([period('2026-03-01', 3), period('2026-03-09', 3)], period('2026-03-05', 3));
    expect(r).toMatchObject({
      kind: 'merge',
      period: { start: '2026-03-01', end: '2026-03-11' },
      removeIds: ['per-2026-03-09'],
    });
  });

  it('asks when starts are under 15 days apart', () => {
    const first = [period('2026-03-01')];
    expect(plan(first, period('2026-03-15')).kind).toBe('tooClose');
    expect(plan(first, period('2026-03-16')).kind).toBe('save');
    expect(plan(first, period('2026-03-12'), { tooClose: 'separate' }).kind).toBe('save');
    expect(plan(first, period('2026-03-12'), { tooClose: 'same' })).toMatchObject({
      kind: 'merge', period: { start: '2026-03-01', end: '2026-03-16' },
    });
  });

  it('does not ask again when only the end of a separate period is edited', () => {
    const list = [period('2026-03-01'), period('2026-03-12')];
    expect(plan(list, { ...list[1], end: '2026-03-13' }).kind).toBe('save');
  });

  it('closes an open period when a later one starts', () => {
    const r = plan([period('2026-03-01', null)], period('2026-03-29', null));
    expect(r).toMatchObject({ kind: 'save', closed: [{ end: '2026-03-05' }] });

    const still = period('2026-03-01', null, { bleedThrough: '2026-03-12' });
    const s = plan([still], period('2026-03-17', null));
    expect(s).toMatchObject({ kind: 'save', closed: [{ end: '2026-03-12' }] });
    expect(s.kind === 'save' && s.closed[0].bleedThrough).toBeUndefined();
  });

  it('keeps the two apart, but never ends before the start', () => {
    const short = plan([period('2026-03-01', null)], period('2026-03-06', null), { tooClose: 'separate' });
    expect(short).toMatchObject({ kind: 'save', closed: [{ end: '2026-03-03' }] });
  });

  it('closes a back-dated open period that has a later one', () => {
    const r = plan([period('2026-03-29')], period('2026-03-01', null));
    expect(r).toMatchObject({ kind: 'save', period: { end: '2026-03-05' } });
  });

  it('rejects future, reversed and over-long periods', () => {
    expect(plan([], period('2026-12-23', null))).toEqual({ kind: 'error', reason: 'future' });
    expect(plan([], period('2026-12-20', 5))).toEqual({ kind: 'error', reason: 'future' });
    expect(plan([], period('2026-03-05', null, { end: '2026-03-04' }))).toEqual({
      kind: 'error', reason: 'endBeforeStart',
    });
    expect(plan([], period('2026-03-01', 30)).kind).toBe('save');
    expect(plan([], period('2026-03-01', 31))).toEqual({ kind: 'error', reason: 'tooLong' });
    expect(plan([period('2026-03-01', 20)], period('2026-03-15', 20))).toEqual({
      kind: 'error', reason: 'tooLong',
    });
  });

  it('ignores other profiles', () => {
    expect(plan([period('2026-03-01', 5, { profileId: 'other' })], period('2026-03-02')).kind).toBe('save');
  });
});

describe('a new start close to the last end', () => {
  it('is proposed as a merge, never stored twice', () => {
    for (const start of ['2026-06-05', '2026-06-06', '2026-06-07']) {
      const plan = planSave([period('2026-06-01', 5)], { id: 'new', profileId: 'p1', start }, { today: start, periodLength: 5 });
      expect(plan.kind, start).toBe('merge');
    }
  });
});
