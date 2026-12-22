import { describe, expect, it } from 'vitest';
import { ageMonths, isMinor } from '@/lib/age';
import { createBackup, parseBackup } from '@/lib/backup';
import { isTeen, visibleContent } from '@/lib/bodysigns';
import { chance } from '@/lib/cycle/chance';
import { familyCheck, isOtherAdult } from '@/lib/family';
import { couldStart, outlook } from '@/lib/firstPeriod';
import { sectionFor } from '@/lib/section';
import { DEFAULT_PREFS, type Profile, type Puberty } from '@/lib/types';
import { cycles, profile, sample } from './helpers';

const today = '2026-12-22';
const girl = (puberty: Puberty, patch: Partial<Profile> = {}) =>
  profile({ id: 'g', stage: 'firstPeriods', birthYear: 2015, birthMonth: 3, puberty, ...patch });

describe('age', () => {
  it('counts the birth month as not yet passed, and an unknown month as December', () => {
    expect(isMinor(profile({ birthYear: 2008, birthMonth: 12 }), today)).toBe(true);
    expect(isMinor(profile({ birthYear: 2008, birthMonth: 11 }), today)).toBe(false);
    expect(isMinor(profile({ birthYear: 2008 }), today)).toBe(true);
    expect(isMinor(profile(), today)).toBe(false);
    expect(ageMonths(profile(), today)).toBeUndefined();
  });

  it('applies the under-18 rules from the birth date, even if "adult" was answered', () => {
    const young = profile({
      birthYear: 2012,
      bodySigns: { enabled: true, adult: true, track: ['skinPatches'], showWeight: true, showWaist: true, hideFood: false, level: 'regular' },
    });
    expect(isTeen(young, today)).toBe(true);
    expect(visibleContent(young, today)).toMatchObject({ mode: 'teen', weight: false, waist: false, meals: false, plans: false });
    expect(chance(cycles('2026-09-01', [28, 28, 28]), young, today)).toMatchObject({ show: false });
  });

  it('reminds about consent for other adults only', () => {
    expect(isOtherAdult(profile({ relation: 'mother' }), today)).toBe(true);
    expect(isOtherAdult(profile({ relation: 'daughter' }), today)).toBe(false);
    expect(isOtherAdult(profile({ relation: 'daughter', birthYear: 2000 }), today)).toBe(true);
    expect(isOtherAdult(profile({ relation: 'sister', birthYear: 2014 }), today)).toBe(false);
    expect(isOtherAdult(profile({ relation: 'me', birthYear: 1990 }), today)).toBe(false);
  });
});

describe('first period outlook', () => {
  it('uses discharge first: 6 to 12 months after it', () => {
    expect(outlook(girl({ discharge: '2026-10', breast: '2025-02' }), today)).toMatchObject({
      basis: 'discharge', from: '2027-04', to: '2027-10', confidence: 'fair', anyTime: false,
    });
  });

  it('is less sure when breast development disagrees', () => {
    expect(outlook(girl({ discharge: '2026-10', breast: '2026-09' }), today)).toMatchObject({ confidence: 'low' });
  });

  it('else uses breast development: 2 to 3 years after it', () => {
    expect(outlook(girl({ breast: '2026-02' }), today)).toMatchObject({
      basis: 'breast', from: '2028-02', to: '2029-02', confidence: 'low',
    });
  });

  it('gives no personal estimate from age alone', () => {
    const o = outlook(girl({ hair: true, motherAge: 13 }), today);
    expect(o).toMatchObject({ basis: 'age', confidence: 'none', anyTime: false });
    expect(o.from).toBeUndefined();
    expect(outlook(profile({ stage: 'firstPeriods' }), today).basis).toBe('unknown');
  });

  it('never puts the window wholly in the past, and never starts it before now', () => {
    const past = outlook(girl({ discharge: '2025-01' }), today);
    expect(past.anyTime).toBe(true);
    expect(past.from).toBeUndefined();
    expect(outlook(girl({ discharge: '2026-03' }), today)).toMatchObject({ from: '2026-12', to: '2027-03' });
  });

  it('advises a doctor at the three limits', () => {
    expect(outlook(girl({ breast: '2022-06' }), today).doctor).toEqual(['earlyBreast', 'threeYears']);
    expect(outlook(girl({}, { birthYear: 2011, birthMonth: 11 }), today).doctor).toEqual(['by15']);
    expect(outlook(girl({}, { birthYear: 2011, birthMonth: 12 }), today).doctor).toEqual([]);
    expect(outlook(girl({ breast: '2023-03' }), today).doctor).toEqual(['threeYears']);
  });

  it('says whether to carry a kit', () => {
    const soon = girl({ discharge: '2026-10' });
    expect(couldStart(soon, '2027-05-01', '2027-05-02', today)).toBe(true);
    expect(couldStart(soon, '2027-01-01', '2027-01-02', today)).toBe(false);
    expect(couldStart(girl({}), '2027-01-01', '2027-01-02', today)).toBe(true);
    expect(couldStart(girl({}, { birthYear: 2019 }), '2027-01-01', '2027-01-02', today)).toBe(false);
  });
});

describe('family check', () => {
  const data = {
    ...sample(),
    profiles: [profile(), girl({ discharge: '2026-05' }), profile({ id: 'preg', stage: 'pregnant' }), profile({ id: 'new' })],
    periods: cycles('2026-09-08', [28, 28, 28]),
  };

  it('answers for every profile', () => {
    const rows = familyCheck(data, { start: '2026-12-29', end: '2027-01-02' }, today);
    expect(rows.map((r) => r.kind)).toEqual(['clash', 'first', 'pregnant', 'clash']);
    expect(rows[0]).toMatchObject({ clash: { result: 'likely' }, pack: 'pads' });
    expect(rows[1]).toMatchObject({ carry: true });
    expect(rows[3]).toMatchObject({ clash: { result: 'noData' }, pack: null });
  });
});

describe('sections', () => {
  it('follows the stage first, then the PMOS pages, and is neutral when discreet', () => {
    expect(sectionFor(profile(), '/', false)).toBeNull();
    expect(sectionFor(profile(), '/food/', false)).toBe('pcos');
    expect(sectionFor(profile({ stage: 'pregnant' }), '/food/', false)).toBe('pregnancy');
    expect(sectionFor(girl({}), '/', false)).toBe('first');
    expect(sectionFor(girl({}), '/', true)).toBeNull();
    expect(sectionFor(undefined, '/food/', false)).toBeNull();
  });
});

describe('backup of the new fields', () => {
  const exportedAt = '2026-12-22T10:00:00.000Z';

  it('keeps them', async () => {
    const data = sample();
    data.profiles = [profile({ relation: 'daughter', birthYear: 2015, birthMonth: 3, puberty: { breast: '2025-02', hair: true, motherAge: 13, ready: ['bag'] } })];
    data.plans[0].family = true;
    expect(await parseBackup(await createBackup(data, DEFAULT_PREFS, { exportedAt }), { today })).toMatchObject({ ok: true, data });
  });

  it('refuses bad values', async () => {
    const data = sample();
    data.profiles = [profile({ puberty: { breast: '2027-05' } })];
    expect(await parseBackup(await createBackup(data, DEFAULT_PREFS, { exportedAt }), { today }))
      .toMatchObject({ ok: false, field: 'profiles[0].puberty.breast' });
  });
});
