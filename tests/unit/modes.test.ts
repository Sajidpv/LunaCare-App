import { describe, expect, it } from 'vitest';
import { enMode } from '@/i18n/en-mode';
import { mlMode } from '@/i18n/ml-mode';
import { en } from '@/i18n/en';
import { ml } from '@/i18n/ml';
import { enSym } from '@/i18n/en-sym';
import { mlSym } from '@/i18n/ml-sym';
import { parseBackup, createBackup } from '@/lib/backup';
import { clash } from '@/lib/cycle/clash';
import { chance } from '@/lib/cycle/chance';
import { estimate } from '@/lib/cycle/estimate';
import { flags } from '@/lib/cycle/flags';
import { longGap, yearAfter, yearWithout } from '@/lib/cycle/gap';
import { status } from '@/lib/cycle/status';
import { removeTicks, setDose } from '@/lib/daily';
import { periGate } from '@/lib/gates';
import { checkedRules } from '@/lib/health';
import { medicineEvents } from '@/lib/ics';
import { dueOn, nextDue, packDay, unmarkedPill } from '@/lib/medicines';
import { search, shortList, SYMPTOM_GROUPS } from '@/lib/symptoms';
import { DEFAULT_PREFS, emptyData, SYMPTOMS, type KitItem, type Profile } from '@/lib/types';
import { validateKitItem } from '@/lib/validate';
import { cycles, log, period, profile, sample } from './helpers';

const peri = (patch: Partial<Profile> = {}) => profile({ birthYear: 1978, peri: { on: true, since: '2025-01-01' }, ...patch });
const ids = (p: Profile, periods = cycles('2026-01-01', [40, 20, 45, 22, 60]), logs = [log('2026-01-02')], today = '2026-07-20') =>
  flags(p, periods, logs, today).map((f) => `${f.id}:${f.level}`);

describe('perimenopause notes', () => {
  it('are for adults who have periods, and an unknown age is asked', () => {
    const gate = (p: Partial<Profile>) => periGate(profile(p), '2026-12-22');
    expect([gate({ birthYear: 2012 }), gate({ stage: 'firstPeriods' }), gate({ stage: 'pregnant', birthYear: 1980 }), gate({}), gate({ birthYear: 1980 })])
      .toEqual(['hidden', 'hidden', 'hidden', 'ask', 'ok']);
  });

  it('change the rules only while on', () => {
    expect(ids(peri({ peri: { on: false, since: '2025-01-01' } }))).toContain('variation:mention');
    expect(ids(peri()).filter((x) => /variation|cycleLength/.test(x))).toEqual([]);
    expect(ids(peri(), [period('2026-01-01')])).toContain('noPeriod:mention');
    expect(checkedRules(peri())).not.toContain('variation');
    expect(checkedRules(profile())).not.toContain('afterTwelve');
    expect(chance(cycles('2026-01-01', [28, 28, 28]), peri(), '2026-04-01')).toEqual({ show: false, reason: 'peri' });
  });
});

describe('bleeding after 12 months without', () => {
  const after = (date: string, p = peri({ peri: { on: true, since: '2025-01-01', confirmedGap: date } })) =>
    ids(p, [period('2025-03-01', 5)], [log(date, { flow: 'spotting' })], date).filter((x) => x.startsWith('afterTwelve'));

  it('counts calendar months from the last bleeding day', () => {
    expect(after('2026-03-04')).toEqual([]);
    expect(after('2026-03-05')).toEqual(['afterTwelve:soon']);
    expect(yearAfter('2028-02-29')).toBe('2029-02-28');
  });

  it('waits for her answer, is milder on hormones and stops at a pregnancy', () => {
    expect(after('2026-03-05', peri())).toEqual([]);
    expect(after('2026-03-05', peri({ hormonal: true, peri: { on: true, since: '2025-01-01', confirmedGap: '2026-03-05' } }))).toEqual(['afterTwelve:mention']);
    const logs = [log('2026-04-01', { flow: 'light' })];
    expect(longGap(peri(), [period('2025-03-01')], logs, '2026-04-01')).toEqual({ from: '2025-03-06', to: '2026-04-01' });
    expect(longGap(peri({ pastPregnancies: [{ from: '2025-05-01', to: '2026-01-01' }] }), [period('2025-03-01')], logs, '2026-04-01')).toBeUndefined();
    expect(yearWithout(peri(), [period('2025-03-01')], [], '2026-03-05')).toBe(true);
  });
});

const pack = (patch: Partial<KitItem> = {}): KitItem => ({
  id: 'm1', profileId: 'p1', kind: 'medicine', name: 'Pill', times: ['09:00'], when: 'pack', for: 'contraception', start: '2026-12-01', pack: { type: '21' }, stock: 21, ...patch,
});

describe('pill packs', () => {
  it('is due on days 1 to 21 of 28', () => {
    const days = ['2026-12-01', '2026-12-21', '2026-12-22', '2026-12-28', '2026-12-29'];
    expect(days.map((d) => packDay(pack(), d))).toEqual([1, 21, 22, 28, 1]);
    expect(days.map((d) => dueOn(pack(), d, false))).toEqual([true, true, false, false, true]);
    expect(dueOn(pack(), '2026-11-30', false)).toBe(false);
    expect(dueOn(pack({ pack: { type: '28', inactive: 7 } }), '2026-12-25', false)).toBe(true);
    expect(nextDue(pack(), '2026-12-23')).toBe('2026-12-29');
    expect(dueOn(pack({ start: '2026-12-25' }), '2026-12-25', false)).toBe(true);
  });

  it('asks about yesterday only when due and unmarked, and undo restores stock', () => {
    const data = { ...emptyData(), items: [pack()] };
    expect(unmarkedPill(data, pack(), '2026-12-10')).toBe('2026-12-09');
    expect(unmarkedPill(data, pack(), '2026-12-24')).toBeUndefined();
    const ops = setDose(data, pack(), '2026-12-09', '09:00', '09:00', () => 'l1');
    expect(ops).toContainEqual({ put: { kind: 'items', value: pack({ stock: 20 }) } });
    expect(removeTicks(data, [])).toEqual([]);
  });

  it('exports one event per pack for 21 days, six packs, with stable ids', () => {
    const events = medicineEvents(pack(), '2026-12-10', 'Reminder');
    expect(events).toHaveLength(6);
    expect(events[0]).toMatchObject({ start: '2026-12-10', rrule: 'FREQ=DAILY;COUNT=12' });
    expect(events[1]).toMatchObject({ start: '2026-12-29', rrule: 'FREQ=DAILY;COUNT=21' });
    expect(events.map((e) => e.uid.match(/-(\d+)@/)![1])).toEqual(['1', '2', '3', '4', '5', '6']);
    expect(medicineEvents(pack(), '2026-12-29', 'x')[0].uid).toBe(events[1].uid);
    expect(medicineEvents(pack({ pack: { type: 'continuous' } }), '2026-12-10', 'x')[0].rrule).toBe('FREQ=DAILY');
  });

  it('is refused without its pack or start date', () => {
    expect(validateKitItem(pack({ pack: undefined }), '2026-12-22')).toEqual({ ok: false, field: 'pack' });
    expect(validateKitItem(pack({ start: undefined }), '2026-12-22')).toEqual({ ok: false, field: 'start' });
  });

  it('gives no number in the missed-pill advice', () => {
    expect(enMode['pack.missed']).not.toMatch(/\d/);
    expect(mlMode['pack.missed']).not.toMatch(/\d/);
  });
});

describe('body notes', () => {
  it('change no estimate, fertile day, status, overlap or flag', () => {
    const periods = cycles('2026-06-01', [28, 28, 28, 28]);
    const plain = [log('2026-09-25', { symptoms: [] })];
    const noted = [log('2026-09-25', { mucus: 'stretchy', basal: true, tempC: 36.95 })];
    const run = (logs: typeof plain, p: Profile) => [
      estimate(periods, p), JSON.stringify(chance(periods, p, '2026-09-30')), status(periods, p, '2026-09-30'),
      clash({ start: '2026-10-19', end: '2026-10-20' }, periods, p, '2026-09-30'),
      flags(p, periods, logs, '2026-09-30'),
    ];
    expect(run(noted, profile({ bodyNotes: { mucus: true, basal: true } }))).toEqual(run(plain, profile()));
  });
});

describe('the longer symptom list', () => {
  const grouped = Object.values(SYMPTOM_GROUPS).flat();
  const words = { ...en, ...enSym, ...enMode } as Record<string, string>;
  const malayalam = { ...ml, ...mlSym, ...mlMode } as Record<string, string>;

  it('puts every symptom in exactly one group, named in both languages', () => {
    expect([...grouped].sort()).toEqual([...SYMPTOMS].sort());
    for (const id of SYMPTOMS) for (const d of [words, malayalam]) expect(d[`symptom.${id}`], id).toBeTruthy();
  });

  it('finds by other words in both languages', () => {
    const find = (text: string, d: Record<string, string>) => search(text, SYMPTOMS, (s) => [d[`symptom.${s}`], d[`symptom.alias.${s}`] ?? '']);
    expect(find(' Hot Flash', words)).toEqual(['hotFlush']);
    expect(find('thalavedana', malayalam)).toEqual(['headache']);
  });

  it('keeps a short list of 8, the most used first', () => {
    const logs = [log('2026-12-20', { symptoms: ['itching'] })];
    expect(shortList(logs, '2026-12-22', false, false)).toEqual(['itching', ...SYMPTOMS.slice(0, 7)]);
    expect(shortList([], '2026-12-22', true, false).slice(0, 4)).toEqual(['hotFlush', 'nightSweats', 'poorSleep', 'jointPain']);
  });

  it('keeps a backup with the new fields readable', async () => {
    const file = await createBackup({ ...sample(), items: [pack({ start: '2026-10-01' })] }, DEFAULT_PREFS, { exportedAt: '2026-12-20T10:00:00.000Z' });
    expect(await parseBackup(file, { today: '2026-12-22' })).toMatchObject({ ok: true, data: { items: [{ pack: { type: '21' } }] } });
  });
});
