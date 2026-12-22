import { describe, expect, it } from 'vitest';
import { enContra } from '@/i18n/en-contra';
import { mlContra } from '@/i18n/ml-contra';
import { createBackup, parseBackup } from '@/lib/backup';
import {
  adultGate, afterSex, contraDates, ecStep, methodLine, missedPill, setMethod, stopMethod, withoutSexNotes, worryApplies,
} from '@/lib/contra';
import { chance } from '@/lib/cycle/chance';
import { clash } from '@/lib/cycle/clash';
import { estimate, forecast, usableLengths } from '@/lib/cycle/estimate';
import { flags } from '@/lib/cycle/flags';
import { currentUse, methodState } from '@/lib/cycle/method';
import { stopPregnancy } from '@/lib/cycle/pregnancy';
import { status } from '@/lib/cycle/status';
import { addDays } from '@/lib/dates';
import { familyCheck } from '@/lib/family';
import { doctorSummary, NO_EXTRAS } from '@/lib/summary';
import { DEFAULT_PREFS, METHODS, type KitItem, type MethodId, type MethodUse, type Profile } from '@/lib/types';
import { cycles, log, period, profile, sample } from './helpers';

const today = '2026-12-22';
const history = cycles('2026-08-01', [28, 28, 28, 28, 28]); // last start 2026-12-19
const earlier = cycles('2026-06-30', [28, 28, 28, 28, 28]); // last start 2026-11-17
const mk = (method: MethodId, start = '2026-01-01', patch: Partial<MethodUse> = {}): MethodUse => ({ id: method, method, start, ...patch });
const using = (u: MethodUse, patch: Partial<Profile> = {}) =>
  profile({ ...patch, contra: { uses: [u], show: true }, hormonal: ['pillCombined', 'pillPop', 'pillUnsure', 'injection', 'implant', 'ius', 'patch', 'ring'].includes(u.method) });
const pack = (type: '21' | '28' | 'continuous', inactive?: 0 | 2 | 4 | 7): KitItem => ({
  id: 'pk', profileId: 'p1', kind: 'medicine', name: 'Pill', times: ['09:00'], when: 'pack', for: 'contraception', start: '2026-12-01', pack: { type, ...(inactive === undefined ? {} : { inactive }) },
});
const why = (p: Profile, periods = history) => {
  const c = chance(periods, p, today);
  return c.show ? (c.cycleOnly ? 'cycleOnly' : 'levels') : c.reason;
};

describe('method table (§2)', () => {
  const table: Record<MethodId, [string, string]> = {
    none: ['cycle', 'levels'], withdrawal: ['cycle', 'levels'], condom: ['cycle', 'levels'],
    pillCombined: ['none', 'line'], pillPop: ['none', 'line'], pillUnsure: ['none', 'line'],
    chhaya: ['cycle', 'hidden'], injection: ['none', 'hidden'], implant: ['none', 'line'], ius: ['none', 'line'],
    copper: ['cycle', 'cycleOnly'], patch: ['break', 'line'], ring: ['break', 'line'],
    sterilF: ['cycle', 'levels'], sterilM: ['cycle', 'levels'], fertilityAware: ['cycle', 'levels'],
    lam: ['cycle', 'levels'], other: ['cycle', 'hidden'],
  };
  it.each(METHODS)('%s', (id) => {
    const now = methodState(using(mk(id, id === 'lam' ? '2026-07-01' : '2026-01-01', id === 'lam' ? { birth: '2026-07-01' } : {})), history, today)!;
    // An injection long past due (start used as the last shot) is hidden; lam has ended at a period.
    expect([now.period, now.chance]).toEqual(table[id]);
  });

  it('no method with no history changes nothing', () => {
    const p = using(mk('none'));
    expect(estimate(history, p)).toEqual(estimate(history, profile()));
    expect(status(history, p, today)).toEqual(status(history, profile(), today));
    const [a, b] = [chance(history, p, today), chance(history, profile(), today)];
    expect({ ...a, on: undefined }).toEqual({ ...b, on: undefined });
  });

  it('gives no date, no late state and no clash date with a method that hides them', () => {
    const p = using(mk('implant'));
    const old = cycles('2025-10-01', [28, 28]);
    expect(forecast(estimate(old, p), today)).toBeNull();
    expect(status(old, p, today).kind).toBe('noDates');
    expect(flags(p, old, [], today)).toEqual([]);
    expect(clash({ start: '2027-01-01', end: '2027-01-02' }, old, p, today).result).toBe('noData');
  });

  it('keeps hormonal: true without a method as before', () => {
    const p = profile({ hormonal: true });
    expect(why(p)).toBe('hormonal');
    expect(forecast(estimate(history, p), today)).not.toBeNull();
  });

  it('confirmed sterilisation leaves the method out of the levels', () => {
    expect(why(using(mk('sterilF', '2026-01-01', { confirmed: '2026-02-01' })))).toBe('cycleOnly');
  });

  it('gives Chhaya a half width of at least 7', () => {
    expect(estimate(history, using(mk('chhaya'))).h).toBe(7);
  });
});

describe('injection (§3)', () => {
  const at = (day: string, kind: 'antara' | null = 'antara') =>
    methodState(using(mk('injection', '2026-01-01', { kind: kind ?? undefined, shots: ['2026-09-01'] })), [], day)!;
  it.each([['2026-11-17', 'on'], ['2026-12-01', 'on'], ['2026-12-29', 'late'], ['2026-12-30', 'lapsed']])('%s is %s', (day, state) => {
    expect(at(day).state).toBe(state);
  });
  it('hides the line once lapsed and gives another brand no grace', () => {
    expect(at('2026-12-29').chance).toBe('line');
    expect(at('2026-12-30').chance).toBe('hidden');
    expect(at('2026-12-02', null).state).toBe('lapsed');
    expect(methodLine(at('2026-12-02').use, 'late')!.key).toBe('contra.shotLate');
  });
  it('clamps three months to the month end', () => {
    expect(contraDates(mk('injection', '2026-11-30', { shots: ['2026-11-30'] }), today)[0].date).toBe('2027-02-28');
  });
  it('asks to be reminded again at each step', () => {
    const u = mk('injection', '2026-09-01', { shots: ['2026-09-01'], kind: 'antara' });
    const signatures = ['2026-11-17', '2026-11-28', '2026-12-01'].map((d) => contraDates(u, d)[0].signature);
    expect(new Set(signatures).size).toBe(3);
  });
});

describe('expiry, breaks, breastfeeding (§3)', () => {
  it('lapses the day after the replace-by date', () => {
    const u = mk('copper', '2020-01-01', { replaceBy: today });
    expect(methodState(using(u), [], today)!.chance).toBe('cycleOnly');
    expect(methodState(using(u), [], addDays(today, 1))!).toMatchObject({ state: 'lapsed', chance: 'hidden' });
  });

  it.each([
    ['21', undefined, { from: '2026-12-22', to: '2026-12-28' }],
    ['28', 7, { from: '2026-12-22', to: '2026-12-28' }],
    ['28', 4, { from: '2026-12-25', to: '2026-12-28' }],
    ['28', 2, { from: '2026-12-27', to: '2026-12-28' }],
    ['28', 0, undefined],
    ['continuous', undefined, undefined],
  ] as const)('pack %s with %s inactive', (type, inactive, window) => {
    const now = methodState(using(mk('pillCombined', '2026-12-01')), [], today, [pack(type, inactive)])!;
    expect(now.break).toEqual(window);
    expect(now.period).toBe(window ? 'break' : 'none');
  });

  it.each(['patch', 'ring'] as const)('%s breaks on days 22 to 28', (id) => {
    const p = using(mk(id, '2026-12-01'));
    expect(methodState(p, [], today)!.break).toEqual({ from: '2026-12-22', to: '2026-12-28' });
    expect(status([], p, today).kind).toBe('break');
    expect(status([], p, '2026-12-21').kind).toBe('noDates');
  });

  it('ends breastfeeding at 6 months, at a period and at an untrue condition', () => {
    const state = (patch: Partial<MethodUse>, periods = [] as ReturnType<typeof period>[], day = today) =>
      methodState(using(mk('lam', '2026-09-01', { birth: '2026-09-01', ...patch })), periods, day)!.state;
    expect(state({})).toBe('on');
    expect(state({}, [], '2027-02-28')).toBe('on');
    expect(state({}, [], '2027-03-01')).toBe('lapsed');
    expect(state({}, [period('2026-12-01')])).toBe('lapsed');
    expect(state({ checked: today })).toBe('lapsed');
  });
});

describe('stopping (§6)', () => {
  it('never uses intervals that touch a hormonal method, to 7 days after it', () => {
    const p = profile({ contra: { uses: [mk('pillPop', '2026-09-10', { end: '2026-10-15' })], show: true } });
    // Starts: 08-29, 09-26, 10-22 (day 7 after), 11-19, 12-17.
    const list = [period('2026-08-01'), period('2026-08-29'), period('2026-09-26'), period('2026-10-22'), period('2026-11-19')];
    expect(usableLengths(list, p)).toEqual([28]);
    const eight = [period('2026-10-23'), period('2026-11-20')];
    expect(usableLengths(eight, p)).toEqual([28]);
  });

  it('gives no dates or levels until a period after day 7', () => {
    const p = profile({ contra: { uses: [mk('implant', '2026-01-01', { end: '2026-12-01' })], show: true } });
    expect(why(p, [period('2026-12-08')])).toBe('afterStop');
    expect(status([period('2026-12-08')], p, today).kind).toBe('noDates');
    expect(why(p, [period('2026-12-09')])).toBe('levels');
  });

  it('keeps one method at a time and writes the hormonal flag', () => {
    const first = setMethod(profile(), mk('implant', '2026-01-01'));
    const next = setMethod(first, mk('condom', '2026-06-01'));
    expect(first.hormonal).toBe(true);
    expect(next.hormonal).toBe(false);
    expect(next.contra!.uses.map((u) => u.end)).toEqual(['2026-06-01', undefined]);
    expect(currentUse(stopMethod(next, today))).toBeUndefined();
  });

  it('ends the method with a pregnancy', () => {
    const p = { ...setMethod(profile(), mk('implant', '2026-01-01')), stage: 'pregnant' as const, pregnancy: { basis: 'lmp' as const, date: '2026-09-01', startedOn: '2026-10-01' } };
    expect(flags(p, [], [], today).map((f) => f.id)).toContain('device');
    const after = stopPregnancy(p, today);
    expect(currentUse(after)).toBeUndefined();
    expect(after.hormonal).toBe(false);
  });
});

describe('after unprotected sex (§5)', () => {
  const data = (logs = [log('2026-12-20', { intimacy: 'unprotected' })], periods = earlier) => ({ ...sample(), periods, logs });

  it.each([[0, 'soon', false], [3, 'soon', true], [4, 'maybe', false], [5, 'maybe', true], [6, 'over', false]] as const)('day %s', (day, step, lastDay) => {
    expect(ecStep(day)).toEqual({ step, lastDay });
  });

  it('is hidden where a method covers it, and when trying', () => {
    const applies = (p: Profile) => worryApplies(p, methodState(p, [], today), today);
    expect(applies(profile())).toBe(true);
    expect(applies(using(mk('condom')))).toBe(true);
    for (const id of ['ius', 'implant', 'copper'] as const) expect(applies(using(mk(id)))).toBe(false);
    expect(applies(using(mk('sterilM', '2026-01-01', { confirmed: '2026-05-01' })))).toBe(false);
    expect(applies(using(mk('injection', '2026-12-01')))).toBe(false);
    expect(applies(using(mk('injection', '2026-01-01')))).toBe(true);
    expect(applies(profile({ contra: { uses: [], show: false, trying: true } }))).toBe(false);
  });

  it('dates the test from the next likely period, else 21 days on', () => {
    // A steady forecast: 2026-11-17 + 28 = 2026-12-15, already past the sex, so 21 days.
    expect(afterSex(data(), profile(), today)!.testFrom).toBe('2027-01-10');
    const before = data([log('2026-12-10', { intimacy: 'unprotected' })]);
    expect(afterSex(before, profile(), today)!.testFrom).toBe('2026-12-16');
    expect(afterSex(data(undefined, []), profile(), today)!.testFrom).toBe('2027-01-10');
    const pill = data([log('2026-12-10', { intimacy: 'unprotected', ec: 'pill' })]);
    expect(afterSex(pill, profile(), today)!.testFrom).toBe('2026-12-31');
  });

  it('is ended by a period, not by spotting', () => {
    const spotted = data([log('2026-12-10', { sex: { broke: true } }), log('2026-12-14', { flow: 'spotting' })]);
    expect(afterSex(spotted, profile(), today)!.spotting).toBe(true);
    expect(afterSex(data([log('2026-12-10', { intimacy: 'unprotected' })], [...earlier, period('2026-12-15')]), profile(), today)).toBeUndefined();
  });

  it('hides levels for the cycle of an emergency pill', () => {
    const c = chance(history, profile(), today, [log('2026-12-20', { ec: 'pill' })]);
    expect(c.show ? '' : c.reason).toBe('ec');
  });

  it('notices a pill not marked or skipped in the last 7 days', () => {
    const p = using(mk('pillPop', '2026-12-01', { itemIds: ['pk'] }));
    const taken = (day: string, skipped?: boolean) => log(day, { doses: [{ itemId: 'pk', time: '09:00', ...(skipped ? { skipped } : {}) }] });
    const week = Array.from({ length: 7 }, (_, i) => taken(addDays(today, -1 - i)));
    const with_ = (logs: ReturnType<typeof log>[]) => missedPill({ ...sample(), items: [pack('28')], logs }, p, today);
    expect(with_(week)).toBeUndefined();
    expect(with_(week.slice(1))).toBe('2026-12-21');
    expect(with_([...week, taken(today, true)])).toBe(today);
  });
});

describe('flags (§4)', () => {
  const ids = (p: Profile, logs: ReturnType<typeof log>[], periods = history) => flags(p, periods, logs, today).map((f) => `${f.id}:${f.level}`);

  it('counts IUD signs within their days', () => {
    const p = using(mk('copper', '2026-01-01'));
    expect(ids(p, [log('2026-10-24', { effects: ['strings'] })])).toEqual(['strings:soon']);
    expect(ids(p, [log('2026-10-23', { effects: ['cameOut'] })])).toEqual([]);
    expect(ids(p, [log('2026-12-16', { effects: ['fever'] })])).toEqual(['coilSigns:now']);
    expect(ids(p, [log('2026-12-15', { effects: ['fever'] })])).toEqual([]);
    expect(ids(p, [log('2026-12-20', { pain: 2 })])).toEqual([]);
    expect(ids(p, [log('2026-12-20', { pain: 3 })])).toEqual(['coilSigns:now']);
  });

  it('warns of a pregnancy outside the womb only with a late period, or her yes', () => {
    const sore = [log('2026-12-20', { pain: 2 })];
    const late = cycles('2026-08-01', [28, 28, 28]); // last start 2026-10-24
    expect(ids(using(mk('copper')), sore, late)).toEqual(['ectopic:now']);
    expect(ids(using(mk('implant')), sore)).toEqual([]);
    expect(ids(using(mk('implant'), { dismissed: { couldPregnant: '2026-12-20' } }), sore)).toEqual(['ectopic:now']);
  });

  it('asks for bleeding after sex to be checked, once logged', () => {
    expect(ids(profile(), [log('2026-12-01', { effects: ['bleedAfterSex'] })])).toEqual(['bleedAfterSex:mention']);
  });

  it('allows spotting while a method settles, and never lowers soaking', () => {
    const spots = ['2026-12-08', '2026-12-10', '2026-12-12'].map((d) => log(d, { flow: 'spotting' as const }));
    const list = [period('2026-11-01'), period('2026-11-29')];
    expect(ids(using(mk('ius', '2026-07-01')), spots, list)).toEqual([]);
    expect(ids(using(mk('ius', '2026-05-01')), spots, list)).toEqual(['spotting:mention']);
    expect(ids(using(mk('implant', '2026-09-01')), spots, list)).toEqual(['spotting:mention']);
    expect(ids(using(mk('implant', '2026-12-01')), [log('2026-12-20', { soaking: true })])).toEqual(['soaking:soon']);
  });

  it('uses the 15-day rule for Chhaya', () => {
    const p = using(mk('chhaya'));
    expect(ids(p, [], [period(addDays(today, -43))])).toEqual([]);
    expect(ids(p, [], [period(addDays(today, -44))])).toEqual(['chhayaLate:soon']);
  });
});

describe('who sees it, and privacy (§9)', () => {
  it('gates by age', () => {
    expect(adultGate(profile({ birthYear: 2012 }), today)).toBe('hidden');
    expect(adultGate(profile({ stage: 'firstPeriods' }), today)).toBe('hidden');
    expect(adultGate(profile(), today)).toBe('ask');
    expect(adultGate(profile({ contra: { uses: [], show: false, adult: true } }), today)).toBe('ok');
    expect(adultGate(profile({ birthYear: 1995 }), today)).toBe('ok');
  });

  const p = using(mk('pillPop'), { showIntimacy: true, birthYear: 1995 });
  const data = { ...sample(), profiles: [p], logs: [log('2026-09-02', { intimacy: 'unprotected', sex: { broke: true }, ec: 'pill', effects: ['fever'] })] };

  it('is left out of the summary unless ticked', () => {
    const off = doctorSummary(data, p, today, NO_EXTRAS);
    expect(off.intimacy).toEqual([]);
    expect(off.contra).toBeUndefined();
    const on = doctorSummary(data, p, today, { ...NO_EXTRAS, intimacy: true, contra: true });
    expect(on.intimacy).toHaveLength(1);
    expect(on.contra!.uses).toHaveLength(1);
    expect(on.contra!.effects).toHaveLength(1);
  });

  it('says nothing of it in the family check', () => {
    expect(JSON.stringify(familyCheck(data, { start: '2027-01-01', end: '2027-01-02' }, today).map((r) => (r.kind === 'clash' ? r.clash : r.kind))))
      .not.toMatch(/method|pill|unprotected/i);
  });

  it('clears only sex notes', () => {
    expect(withoutSexNotes(data.logs[0])).toEqual(log('2026-09-02', { effects: ['fever'] }));
  });
});

describe('backup (§7)', () => {
  const file = async (d = sample()) => createBackup(d, DEFAULT_PREFS, { exportedAt: '2026-12-22T00:00:00Z' });
  const parse = (text: string) => parseBackup(text, { today });

  it('opens an old file, and hormonal: true without a method', async () => {
    const d = { ...sample(), profiles: [profile({ hormonal: true })] };
    const out = await parse(await file(d));
    expect(out.ok && out.data.profiles[0]).toMatchObject({ hormonal: true });
    expect(out.ok && out.data.profiles[0].contra).toBeUndefined();
  });

  it('round trips every new field', async () => {
    const p = using(mk('copper', '2026-01-01', { kind: 'cu380a', replaceBy: '2036-01-01', strings: true }));
    const d = { ...sample(), profiles: [p], logs: [log('2026-09-02', { sex: { by: ['condom', 'method'], broke: true }, ec: 'iud', effects: ['strings'] })] };
    const out = await parse(await file(d));
    expect(out.ok && out.data.profiles).toEqual([p]);
    expect(out.ok && out.data.logs).toEqual(d.logs);
  });

  it.each([
    [mk('copper', '2027-01-01'), 'start'],
    [mk('copper', '2026-01-01', { end: '2025-01-01' }), 'end'],
    [mk('copper', '2026-01-01', { replaceBy: '2050-01-01' }), 'replaceBy'],
    [mk('copper', '2026-01-01', { kind: 'antara' }), 'kind'],
    [mk('injection', '2026-01-01', { shots: ['2026-05-01', '2026-02-01'] }), 'shots'],
  ])('names the bad field', async (bad, field) => {
    const out = await parse(await file({ ...sample(), profiles: [using(bad)] }));
    expect(out).toMatchObject({ ok: false, field: `profiles[0].contra.uses[0].${field}` });
  });

  it('refuses two methods at once', async () => {
    const p = profile({ contra: { uses: [mk('condom'), mk('copper')], show: true } });
    expect((await parse(await file({ ...sample(), profiles: [p] }))).ok).toBe(false);
  });
});

describe('words (§10)', () => {
  it('never calls anything safe, protected or guaranteed, and names no dose', () => {
    for (const value of [...Object.values(enContra), ...Object.values(mlContra)]) {
      expect(value).not.toMatch(/\bsafe|\bprotected\b|guarantee|സുരക്ഷിത|\d\s?(mg|mcg|µg|ml)\b|tablets? (daily|a day)/i);
    }
  });
});
