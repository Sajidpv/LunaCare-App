import { describe, expect, it } from 'vitest';
import { enCup, } from '@/i18n/en-cup';
import { enProd } from '@/i18n/en-prod';
import { addAsNewProfiles, createBackup, parseBackup } from '@/lib/backup';
import { addTick, removeTicks } from '@/lib/daily';
import { boilDue, cupCard, cupLater, cupMode, inside, replaceSoon } from '@/lib/products';
import { DEFAULT_PREFS, emptyData, upgradeProfile, type AppData, type Profile, type RoutineTick } from '@/lib/types';
import { validateProfile, validateRoutineTick } from '@/lib/validate';
import { period, profile, sample } from './helpers';

const today = '2026-10-10';
const adult = (patch: Partial<Profile> = {}) => profile({ birthYear: 1995, birthMonth: 1, products: { using: ['pad'] }, ...patch });
const periods = [period('2026-09-05'), period('2026-10-03')]; // the last ends 7 October
const data = (p = adult()): AppData => ({ ...emptyData(), profiles: [p], periods });

describe('who sees the cup content', () => {
  it('is decided by the birth date first', () => {
    expect(cupMode(profile({ birthYear: 2008, birthMonth: 11, products: { using: [], adult: true } }), today)).toBe('neutral');
    expect(cupMode(profile({ birthYear: 2008, birthMonth: 9 }), today)).toBe('full');
    expect(cupMode(profile(), today)).toBe('neutral');
    expect(cupMode(profile({ products: { using: [], adult: true } }), today)).toBe('full');
    expect(cupMode(profile({ products: { using: [], adult: false } }), today)).toBe('neutral');
    expect(cupMode(adult({ stage: 'firstPeriods' }), today)).toBe('neutral');
    expect(cupMode(adult({ stage: 'pregnant' }), today)).toBe('off');
  });
});

describe('the cup card', () => {
  const shown = (p: Profile, day = today, d = data(p)) => cupCard(d, p, day);

  it('needs every condition', () => {
    expect(shown(adult())).toBe(true);
    expect(shown(adult({ products: { using: ['pad', 'cup'] } }))).toBe(false);
    expect(shown(adult({ products: { using: ['cloth'] } }))).toBe(false);
    expect(shown(adult({ birthYear: 2012 }))).toBe(false);
    expect(shown(adult(), today, { ...data(), periods: [periods[1]] })).toBe(false);
    expect(shown(adult({ pastPregnancies: [{ from: '2026-01-01', to: '2026-09-20' }] }))).toBe(false);
    expect(shown(adult(), today, { ...data(), logs: [{ id: 'l', profileId: 'p1', date: today, soaking: true, symptoms: [], moods: [], doses: [] }] })).toBe(false);
    expect(shown(adult({ dismissed: { cupCard: 'never' } }))).toBe(false);
  });

  it('shows from 1 to 7 days after the last period ended', () => {
    expect([ '2026-10-07', '2026-10-08', '2026-10-14', '2026-10-15'].map((d) => shown(adult(), d))).toEqual([false, true, true, false]);
  });

  it('comes back 180 days after the first "Not now" and never after the second', () => {
    const once = cupLater(adult(), today);
    expect(once.dismissed.cupCard).toBe(`later:${today}`);
    const later = [period('2027-03-01'), period('2027-04-01')]; // ends 5 April
    expect(cupCard({ ...data(once), periods: later }, once, '2027-04-07')).toBe(false); // 179 days
    expect(cupCard({ ...data(once), periods: later }, once, '2027-04-08')).toBe(true); // 180 days
    expect(cupLater(once, today).dismissed.cupCard).toBe('never');
  });
});

const tick = (patch: Partial<RoutineTick>): RoutineTick => ({ id: 't1', profileId: 'p1', itemId: 'r1', date: today, time: '23:00', ...patch });
const tracked = (t: RoutineTick): AppData => ({ ...data(), routines: [{ id: 'r1', profileId: 'p1', kind: 'change', repeat: true, show: 'period', order: 0 }], ticks: [t] });

describe('the timer', () => {
  it('counts across midnight to 8 h for a tampon and 12 h for a cup', () => {
    const at = (product: 'cup' | 'tampon', time: string) => inside(tracked(tick({ product })), adult(), '2026-10-11', time)?.over;
    expect([at('tampon', '06:59'), at('tampon', '07:00'), at('cup', '10:59'), at('cup', '11:00')]).toEqual([false, true, false, true]);
  });

  it('stops when taken out and is not followed after 48 hours', () => {
    expect(inside(tracked(tick({ product: 'cup', out: true })), adult(), '2026-10-11', '12:00')).toBeUndefined();
    expect(inside(tracked(tick({ product: 'cup' })), adult(), '2026-10-12', '23:00')).toBeUndefined();
    expect(inside(tracked(tick({ product: 'cup' })), adult(), '2026-10-12', '22:59')?.over).toBe(true);
  });
});

describe('stock', () => {
  const supply = (id: string) => ({ id, profileId: 'p1', kind: 'supply' as const, name: id, times: [], stock: 10 });
  const base = (): AppData => ({ ...tracked(tick({})), ticks: [], items: [supply('pads'), supply('tampons')], profiles: [adult({ products: { using: ['pad', 'tampon', 'cup'], supply: { pad: 'pads', tampon: 'tampons' } } })] });
  const item = base().routines[0];
  const stockAfter = (t: Partial<RoutineTick>) => addTick(base(), item, tick(t)).flatMap((o) => ('put' in o && o.put.kind === 'items' ? [`${o.put.value.id}:${o.put.value.stock}`] : []));

  it('takes from the product used, and nothing for a cup or for taking out', () => {
    expect(stockAfter({ product: 'pad' })).toEqual(['pads:9']);
    expect(stockAfter({ product: 'tampon' })).toEqual(['tampons:9']);
    expect(stockAfter({ product: 'cup' })).toEqual([]);
    expect(stockAfter({ product: 'tampon', out: true })).toEqual([]);
  });

  it('gives back to the original item even after the link changed, and to the row\'s item for old ticks', () => {
    const changed = { ...base(), routines: [{ ...item, supplyId: 'pads' }] };
    const back = (t: Partial<RoutineTick>) => removeTicks(changed, [tick(t)]).flatMap((o) => ('put' in o && o.put.kind === 'items' ? [o.put.value.id] : []));
    expect(back({ used: true, supplyId: 'tampons' })).toEqual(['tampons']);
    expect(back({ used: true })).toEqual(['pads']);
  });
});

describe('boil and replacement', () => {
  it('asks after a period until done, and again after the next one', () => {
    const p = adult({ products: { using: ['cup'] } });
    expect(boilDue(data(p), p, '2026-10-06')).toBe(false);
    expect(boilDue(data(p), p, '2026-10-07')).toBe(true);
    const done = adult({ products: { using: ['cup'], cup: { boiledOn: '2026-10-08' } } });
    expect(boilDue(data(done), done, today)).toBe(false);
    expect(boilDue({ ...data(done), periods: [...periods, period('2026-11-01')] }, done, '2026-11-08')).toBe(true);
  });

  it('gives notice from 30 days before the date entered', () => {
    expect([replaceSoon('2026-11-10', today), replaceSoon('2026-11-09', today)]).toEqual([false, true]);
  });
});

describe('older data and backups', () => {
  it('turns the single product into a list without guessing "other"', () => {
    const old = (product: string) => upgradeProfile({ ...profile(), product } as Profile).products?.using;
    expect([old('pad'), old('cup'), old('both'), old('other')]).toEqual([['pad'], ['cup'], ['pad', 'cup'], []]);
    const parsed = validateProfile({ ...profile(), product: 'both', dismissed: { cup: '1' } }, today);
    expect(parsed).toMatchObject({ ok: true, value: { products: { using: ['pad', 'cup'] }, dismissed: { cupCard: 'never' } } });
    expect(parsed.ok && 'product' in parsed.value).toBe(false);
  });

  it('refuses values outside the limits, naming the field', () => {
    const field = (r: { ok: boolean; field?: string }) => r.field;
    expect(field(validateProfile(adult({ products: { using: ['cup'], remindH: { cup: 13 } } }), today))).toBe('products.remindH.cup');
    expect(field(validateProfile(adult({ products: { using: ['tampon'], remindH: { tampon: 9 } } }), today))).toBe('products.remindH.tampon');
    expect(field(validateProfile(adult({ products: { using: ['pad', 'pad'] } }), today))).toBe('products.using');
    expect(field(validateRoutineTick(tick({ amountMl: 101 }), today))).toBe('amountMl');
  });

  it('keeps the new fields and remaps the links when added as new profiles', async () => {
    const d = sample();
    d.profiles = [adult({ products: { using: ['pad'], supply: { pad: 'i2', tampon: 'gone' } }, peri: { on: true, since: '2026-01-01' }, bodyNotes: { mucus: true, basal: true } })];
    d.periods = periods;
    d.items.push({ id: 'i2', profileId: 'p1', kind: 'supply', name: 'Pads', times: [], stock: 3 });
    d.ticks = [tick({ product: 'pad', used: true, supplyId: 'i2' })];
    d.routines = [{ id: 'r1', profileId: 'p1', kind: 'change', repeat: true, show: 'period', order: 0 }];
    d.logs = [{ ...d.logs[0], mucus: 'wet', basal: true, tempC: 36.55, symptoms: ['hotFlush'] }];
    const parsed = await parseBackup(await createBackup(d, DEFAULT_PREFS, { exportedAt: '2026-10-10T00:00:00.000Z' }), { today });
    expect(parsed.ok || parsed.field).toBe(true);
    expect(parsed).toMatchObject({ ok: true, data: { profiles: d.profiles, logs: d.logs, ticks: d.ticks } });
    const merged = addAsNewProfiles(emptyData(), d)!;
    const stock = merged.items.find((i) => i.name === 'Pads')!.id;
    expect(stock).not.toBe('i2');
    expect(merged.profiles[0].products?.supply).toEqual({ pad: stock });
    expect(merged.ticks[0].supplyId).toBe(stock);
  });
});

describe('wording', () => {
  it('never calls another product dirty or harmful', () => {
    for (const text of [...Object.values(enCup), ...Object.values(enProd)]) expect(text).not.toMatch(/dirty|hygiene problem|harmful/i);
  });
});
