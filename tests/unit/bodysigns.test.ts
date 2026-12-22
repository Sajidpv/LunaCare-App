import { describe, expect, it } from 'vitest';
import { cycleFacts, isTeen, summary, visibleContent, weekStartOf } from '@/lib/bodysigns';
import { emptyData, type Profile } from '@/lib/types';
import { validateCheckIn, validateProfile } from '@/lib/validate';
import { cycles, profile } from './helpers';

const signs = (patch: Partial<NonNullable<Profile['bodySigns']>> = {}) => ({
  enabled: true, track: ['acne', 'skinPatches'] as const, showWeight: true, showWaist: true,
  hideFood: false, level: 'beginner' as const, ...patch,
});
const withSigns = (patch = {}, stage: Profile['stage'] = 'cycling') =>
  profile({ stage, bodySigns: { ...signs(patch), track: ['acne', 'skinPatches'] } });
const today = '2026-12-22';

describe('body signs', () => {
  it('treats unknown age as teen', () => {
    expect(isTeen(withSigns(), '2026-12-22')).toBe(true);
    expect(isTeen(withSigns({ adult: false }), '2026-12-22')).toBe(true);
    expect(isTeen(withSigns({ adult: true }), '2026-12-22')).toBe(false);
  });

  it('lets first periods override adult', () => {
    expect(isTeen(withSigns({ adult: true }, 'firstPeriods'), '2026-12-22')).toBe(true);
  });

  it('gates content by age and stage', () => {
    expect(visibleContent(profile(), '2026-12-22')).toMatchObject({ mode: 'off' });
    expect(visibleContent(withSigns(), '2026-12-22')).toEqual({
      mode: 'teen', signs: ['acne', 'hairGrowth'], meals: false, weight: false, waist: false, plans: false,
    });
    expect(visibleContent(withSigns({ adult: true }, 'pregnant'), '2026-12-22')).toMatchObject({
      mode: 'pregnant', weight: false, plans: false, signs: [],
    });
    expect(visibleContent(withSigns({ adult: true }), '2026-12-22')).toMatchObject({
      mode: 'adult', signs: ['acne', 'skinPatches'], weight: true, plans: true,
    });
  });

  it('counts cycles at 20, 21, 35 and 36 days', () => {
    const facts = cycleFacts(cycles('2026-08-01', [20, 21, 35, 36]), profile(), today);
    expect(facts).toMatchObject({ cycles: 4, under21: 1, over35: 1, longest: 36, fullYear: false });
  });

  it('knows when logs go back 12 months', () => {
    expect(cycleFacts(cycles('2025-12-22', [30]), profile(), today).fullYear).toBe(true);
    expect(cycleFacts(cycles('2025-12-23', [30]), profile(), today).fullYear).toBe(false);
  });

  it('keys weeks by Monday across a year boundary', () => {
    expect(weekStartOf('2027-01-03')).toBe('2026-12-28'); // Sunday
    expect(weekStartOf('2027-01-04')).toBe('2027-01-04'); // Monday
    const base = { id: 'c', profileId: 'p1', signs: {}, meals: [] };
    expect(validateCheckIn({ ...base, weekStart: '2026-12-21' }, today).ok).toBe(true);
    expect(validateCheckIn({ ...base, weekStart: '2026-12-22' }, today)).toMatchObject({ field: 'weekStart' });
  });

  it('counts movement minutes once', () => {
    const data = emptyData();
    data.routines = [{ id: 'e', profileId: 'p1', kind: 'exercise', repeat: true, show: 'daily', order: 0 }];
    data.ticks = [{ id: 't', profileId: 'p1', itemId: 'e', date: today, time: '17:30', minutes: 20 }];
    data.checkins = [
      { id: 'c', profileId: 'p1', weekStart: '2026-12-21', signs: {}, meals: [], otherMin: 30 },
    ];
    const weeks = summary(data, 'p1', today);
    expect(weeks).toHaveLength(12);
    expect(weeks[11]).toMatchObject({ listMinutes: 20, movement: 50 });
    expect(weeks[10].movement).toBeUndefined();
  });

  it('validates the profile fields and accepts their absence', () => {
    expect(validateProfile(profile(), today).ok).toBe(true);
    expect(validateProfile(withSigns({ adult: true }), today).ok).toBe(true);
    expect(validateProfile({ ...profile(), daily: { hidden: 1 } }, today)).toMatchObject({
      field: 'daily.hidden',
    });
  });
});
