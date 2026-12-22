import { describe, expect, it } from 'vitest';
import { enCare } from '@/i18n/en-care';
import { enPreg } from '@/i18n/en-preg';
import { enWeeks } from '@/i18n/en-weeks';
import { mlCare } from '@/i18n/ml-care';
import { mlPreg } from '@/i18n/ml-preg';
import { mlWeeks } from '@/i18n/ml-weeks';
import { addAsNewProfiles, createBackup, parseBackup } from '@/lib/backup';
import { careSummary, NO_CARE } from '@/lib/careSummary';
import { pregnancyProgress, stopPregnancy } from '@/lib/cycle/pregnancy';
import { itemsFor, setDose } from '@/lib/daily';
import { addDays } from '@/lib/dates';
import { buildIcs, medicineEvents } from '@/lib/ics';
import { isLow } from '@/lib/kit';
import { doseHistory, dueOn, nextDue } from '@/lib/medicines';
import { checkWindows } from '@/lib/pregnancy/checks';
import { afterFinish, afterQuestion, movementStage } from '@/lib/pregnancy/movements';
import { contractionAlert, MAX_ROWS, rowsAlert, startRow, stopRow, undoTap } from '@/lib/pregnancy/tightenings';
import { hasSize, PAST_41_DAYS, weekBand } from '@/lib/pregnancy/weeks';
import { DEFAULT_PREFS, emptyData, type AppData, type KitItem, type TighteningRow } from '@/lib/types';
import { validateContact, validateTightening, validateVisit } from '@/lib/validate';
import { isPhone, linkedPlan, searchVisits, telHref, visitNotice } from '@/lib/visits';
import { profile, sample } from './helpers';

const today = '2026-12-22';
const at = (...seconds: number[]): TighteningRow[] => seconds.map((s) => ({ s: s * 1000, e: (s + 30) * 1000 }));

describe('weeks', () => {
  it('gives every week 0–43 exactly one page, with text in both languages', () => {
    for (let week = 0; week <= 43; week++) {
      const band = weekBand(week);
      expect([enWeeks, mlWeeks].every((d) => `wk.${band}.baby` in d), `week ${week}`).toBe(true);
      if (band !== 'w41') expect(`wk.${band}.you` in mlWeeks).toBe(true);
      expect(`wk.${band}.size` in enWeeks).toBe(hasSize(band));
    }
    expect([weekBand(3), weekBand(4), weekBand(40), weekBand(41)]).toEqual(['w0', 4, 40, 'w41']);
  });

  it('starts the 41-week line on day 287', () => {
    const age = (days: number) => pregnancyProgress({ basis: 'lmp', date: addDays(today, -days), startedOn: today }, today).ageDays;
    expect(age(286) >= PAST_41_DAYS).toBe(false);
    expect(age(287) >= PAST_41_DAYS).toBe(true);
  });
});

describe('tightening alerts', () => {
  const term = 270;
  it('warns at 121 seconds, not 120, also while running', () => {
    expect(contractionAlert([{ s: 0, e: 120_000 }], 0, term)).toBeNull();
    expect(contractionAlert([{ s: 0, e: 121_000 }], 0, term)).toBe('long');
    expect(contractionAlert([{ s: 0 }], 121_000, term)).toBe('long');
  });
  it('needs 6 starts in 10 minutes, or 3 starts 300 seconds apart or less', () => {
    expect(contractionAlert(at(0, 120, 240, 360, 480), 0, term)).toBe('five');
    expect(contractionAlert(at(0, 120, 240, 360, 480, 600), 0, term)).toBe('six');
    expect(contractionAlert(at(0, 300, 600), 0, term)).toBe('five');
    expect(contractionAlert(at(0, 301, 602), 0, term)).toBeNull();
    expect(contractionAlert(at(0, 200), 0, term)).toBeNull();
  });
  it('counts gaps across midnight', () => {
    const midnight = Date.UTC(2026, 11, 22) / 1000;
    expect(contractionAlert(at(midnight - 290, midnight - 10, midnight + 200), 0, term)).toBe('five');
  });
  it('is always the preterm warning before day 259 or without dates', () => {
    expect(contractionAlert([], 0, 258)).toBe('preterm');
    expect(contractionAlert([], 0, 259)).toBeNull();
    expect(contractionAlert(at(0, 100, 200), 0, undefined)).toBe('preterm');
  });
  it('never clears itself', () => {
    expect(contractionAlert(at(0, 3000, 9000), 0, term, 'five')).toBe('five');
    expect(contractionAlert([], 0, term, 'long')).toBe('long');
    expect(contractionAlert([{ s: 0, e: 130_000 }], 0, term, 'five')).toBe('long');
  });
  it('starts, stops, undoes and stops at 200 rows', () => {
    let rows = startRow([], 1000);
    rows = stopRow(rows, 2000);
    expect(rows).toEqual([{ s: 1000, e: 2000 }]);
    expect(undoTap(rows)).toEqual([{ s: 1000 }]);
    expect(undoTap(undoTap(rows))).toEqual([]);
    expect(startRow(Array.from({ length: MAX_ROWS }, (_, i) => ({ s: i })), 999)).toHaveLength(MAX_ROWS);
    expect(rowsAlert([], 0)).toBeNull();
  });
});

describe('movements', () => {
  it('opens counting at 24 weeks and reaches the contact step for 0, No and Not sure', () => {
    expect([movementStage(167), movementStage(168), movementStage(undefined)]).toEqual(['early', 'counting', 'unknown']);
    expect([afterQuestion('no'), afterQuestion('unsure'), afterFinish(0)]).toEqual(['contact', 'contact', 'contact']);
    expect([afterQuestion('yes'), afterFinish(1)]).toEqual(['counter', 'saved']);
  });
});

describe('check-ups', () => {
  it('gives the same windows from either date, and passes only without a date', () => {
    const lmp = '2026-06-01';
    const fromDue = pregnancyProgress({ basis: 'dueDate', date: addDays(lmp, 280), startedOn: today }, today).lmp;
    expect(checkWindows(fromDue, [], today)).toEqual(checkWindows(lmp, [], today));
    expect(checkWindows(lmp, [], today).map((w) => w.passed)).toEqual([true, true, false, false]);
    const plan = { id: 'a', profileId: 'p1', title: 'x', start: '2026-07-01', end: '2026-07-01', kind: 'appointment' as const, slot: 'v1' as const };
    expect(checkWindows(lmp, [plan], today)[0]).toMatchObject({ passed: false, plan });
    // A date from an earlier pregnancy does not count.
    expect(checkWindows(lmp, [{ ...plan, start: '2025-01-01' }], today)[0].plan).toBeUndefined();
  });
});

const data = (): AppData => ({
  ...sample(),
  profiles: [profile({ stage: 'pregnant', pregnancy: { basis: 'lmp', date: '2026-06-01', startedOn: today }, pregView: { baby: false, sizes: true, food: true, week: true }, birthPlan: ['money'] })],
  plans: [{ id: 'pv', profileId: 'p1', title: 'Appointment', start: '2026-12-24', end: '2026-12-24', kind: 'appointment' }],
  movements: [{ id: 'm1', profileId: 'p1', date: today, time: '10:00', minutes: 20, taps: 9 }],
  tightenings: [{ id: 'r1', profileId: 'p1', date: today, rows: at(0, 100), alert: 'five' }],
  contacts: [{ id: 'c1', profileId: 'p1', name: 'Suja', phone: '+91 98470 00000', role: 'asha' }],
  visits: [{ id: 'v1', profileId: 'p1', date: '2026-12-01', said: 'rest', tests: [{ name: 'Scan', done: false }], planId: 'pv' }],
  ashaLog: [{ id: 'a1', profileId: 'p1', date: today, contactId: 'c1', type: 'call', planId: 'pv' }],
  asks: [{ id: 'q1', profileId: 'p1', list: 'doctor', text: 'Ask this', done: false, order: 1 }],
});

describe('backup of the new records', () => {
  const read = async (d: AppData, passphrase?: string) =>
    parseBackup(await createBackup(d, DEFAULT_PREFS, { passphrase, exportedAt: 'x', iterations: 1000 }), { today, passphrase });

  it('round-trips plain and encrypted', async () => {
    for (const pass of [undefined, 'correct horse battery']) {
      const result = await read(data(), pass);
      expect(result.ok && result.data).toEqual(data());
    }
  });
  it('restores a file made before these records existed', async () => {
    const file = JSON.parse(await createBackup(sample(), DEFAULT_PREFS, { exportedAt: 'x' }));
    for (const k of ['movements', 'tightenings', 'contacts', 'visits', 'ashaLog', 'asks']) delete file.data[k];
    const result = await parseBackup(JSON.stringify(file), { today });
    expect(result.ok && result.data.visits).toEqual([]);
  });
  it('keeps visit–plan and log–contact links with new ids, and drops dangling ones', async () => {
    const merged = addAsNewProfiles(emptyData(), data())!;
    expect(merged.visits[0].planId).toBe(merged.plans[0].id);
    expect(merged.visits[0].planId).not.toBe('pv');
    expect(merged.ashaLog[0].contactId).toBe(merged.contacts[0].id);
    const result = await read({ ...data(), plans: [], contacts: [] });
    expect(result.ok && [result.data.visits[0].planId, result.data.ashaLog[0].planId, result.data.ashaLog[0].contactId]).toEqual([undefined, undefined, undefined]);
  });
  it('refuses records outside the limits', () => {
    expect(validateTightening({ id: 'r', profileId: 'p', date: today, rows: [{ s: 5, e: 4 }] }, today).ok).toBe(false);
    expect(validateTightening({ id: 'r', profileId: 'p', date: today, rows: [{ s: 5 }, { s: 4 }] }, today).ok).toBe(false);
    expect(validateContact({ id: 'c', profileId: 'p', name: 'x', role: 'asha', phone: '12;ext=1' }, today).ok).toBe(false);
    expect(validateVisit({ id: 'v', profileId: 'p', date: addDays(today, 1), tests: [] }, today).ok).toBe(false);
  });
});

describe('visits and contacts', () => {
  it('builds tel links from digits only', () => {
    expect(telHref('+91 (484) 23-45')).toBe('tel:+914842345');
    expect(telHref('12;phone-context=evil?x=1')).toBe('tel:121');
    expect(isPhone('108,,1234')).toBe(false);
    expect(isPhone('()--')).toBe(false);
  });
  it('keeps one linked appointment and removes it with the date', () => {
    const made = linkedPlan([], undefined, { date: today, title: 'Appointment', profileId: 'p1' }, () => 'n');
    expect(made.planId).toBe('n');
    const plans = data().plans;
    expect(linkedPlan(plans, 'pv', { date: today, title: 'other', profileId: 'p1' }, () => 'n').ops[0]).toMatchObject({ put: { value: { id: 'pv', title: 'Appointment', start: today } } });
    expect(linkedPlan(plans, 'pv', null, () => 'n').ops).toEqual([{ remove: { kind: 'plans', id: 'pv' } }]);
  });
  it('shows the notice within 3 days, with open tests the day before', () => {
    const d = data();
    expect(visitNotice(d, 'p1', '2026-12-20')).toBeNull();
    expect(visitNotice(d, 'p1', '2026-12-21')).toEqual({ date: '2026-12-24', tests: false });
    expect(visitNotice(d, 'p1', '2026-12-23')).toEqual({ date: '2026-12-24', tests: true });
    expect(searchVisits(d.visits, 'SCAN', true)).toHaveLength(1);
    expect(searchVisits(d.visits, 'nothing', false)).toHaveLength(0);
  });
  it('puts nothing in the doctor summary until ticked, and movement notes only when ticked too', () => {
    const d = data();
    const p = d.profiles[0];
    expect(careSummary(d, p, today, NO_CARE)).toEqual({ visits: null, preg: null, asha: [] });
    expect(careSummary(d, p, today, { ...NO_CARE, preg: true }).preg!.moves).toEqual([]);
    expect(careSummary(d, p, today, { ...NO_CARE, preg: true, moves: true }).preg!.moves).toHaveLength(1);
    expect(careSummary(d, p, today, { ...NO_CARE, visits: true, hidden: ['v1'] }).visits!.list).toEqual([]);
  });
  it('keeps pregnancy settings when the mode stops', () => {
    const next = stopPregnancy(data().profiles[0], today);
    expect(next).toMatchObject({ stage: 'cycling', pregView: { baby: false }, birthPlan: ['money'] });
  });
});

const medicine = (patch: Partial<KitItem> = {}): KitItem => ({ id: 'i1', profileId: 'p1', kind: 'medicine', name: 'Tablet A', times: ['09:00'], ...patch });

describe('medicines', () => {
  it('is due by its schedule and only between its dates', () => {
    expect(dueOn(medicine(), today, false)).toBe(true);
    expect(dueOn(medicine({ when: 'weekdays', days: [2] }), today, false)).toBe(true); // a Tuesday
    expect(dueOn(medicine({ when: 'weekdays', days: [3] }), today, false)).toBe(false);
    const third = medicine({ when: 'interval', every: 3, start: '2026-12-19' });
    expect([dueOn(third, today, false), dueOn(third, addDays(today, 1), false)]).toEqual([true, false]);
    expect(nextDue(third, addDays(today, 1))).toBe('2026-12-25');
    expect(dueOn(medicine({ when: 'period' }), today, false)).toBe(false);
    expect(dueOn(medicine({ when: 'asNeeded' }), today, true)).toBe(false);
    expect(dueOn(medicine({ end: '2026-12-21' }), today, false)).toBe(false);
    expect(dueOn(medicine({ start: '2026-12-23' }), today, false)).toBe(false);
  });
  it('records taken and skipped, taking stock only for taken', () => {
    let d: AppData = { ...sample(), items: [medicine({ stock: 5, lowAt: 4 })], logs: [] };
    const apply = (ops: ReturnType<typeof setDose>) => {
      for (const op of ops) if ('put' in op) d = { ...d, [op.put.kind]: [...(d[op.put.kind] as { id: string }[]).filter((x) => x.id !== op.put.value.id), op.put.value] };
    };
    const set = (skipped: boolean) => apply(setDose(d, d.items[0], today, '09:00', '09:05', () => 'l1', skipped));
    set(false);
    expect(d.items[0].stock).toBe(4);
    expect(isLow(d.items[0])).toBe(true);
    set(true);
    expect(d.items[0].stock).toBe(5);
    expect(doseHistory(d, d.items[0])).toMatchObject([{ date: today, at: '09:05', skipped: true }]);
    expect(itemsFor(d, profile(), today, today).find((r) => r.type === 'dose')).toMatchObject({ taken: false, skipped: true });
  });
  it('exports repeat rules to the calendar, and none for as needed or ended', () => {
    const ics = (patch: Partial<KitItem>) => buildIcs(medicineEvents(medicine(patch), today, 'Reminder'), new Date(0));
    expect(ics({ when: 'weekdays', days: [1, 4] })).toContain('RRULE:FREQ=WEEKLY;BYDAY=MO,TH');
    expect(ics({ when: 'weekdays', days: [1, 4] })).toContain('DTSTART:20261224T090000');
    expect(ics({ when: 'interval', every: 3, start: '2026-12-20', end: '2027-01-10' })).toContain('RRULE:FREQ=DAILY;INTERVAL=3;UNTIL=20270110T235959');
    expect(medicineEvents(medicine({ when: 'asNeeded' }), today, 'x')).toEqual([]);
    expect(medicineEvents(medicine({ end: '2026-01-01' }), today, 'x')).toEqual([]);
    expect(ics({ name: 'Tablet A' })).not.toContain('Tablet');
  });
  it('round-trips the new fields through a backup', async () => {
    const full = medicine({ for: 'other', forText: 'Knee', prescriber: 'Dr X', start: today, end: addDays(today, 30), when: 'weekdays', days: [1], food: 'after', lowAt: 3 });
    const d = { ...sample(), items: [full] };
    const result = await parseBackup(await createBackup(d, DEFAULT_PREFS, { exportedAt: 'x' }), { today });
    expect(result.ok && result.data.items).toEqual([full]);
  });
});

describe('wording', () => {
  const partA = [enPreg, mlPreg, enWeeks, mlWeeks] as Record<string, string>[];
  it('has no sex, reassurance, calorie, weight or celebration words on pregnancy screens', () => {
    const banned = /\bboy|\bgirl|gender|\bsex\b|\bnormal\b|false labour|kcal|calorie|\bbmi\b|\bkg\b|missed|congratulations|paracetamol|ibuprofen|folic|ആൺകുഞ്ഞ്|പെൺകുഞ്ഞ്|ലിംഗ|അഭിനന്ദന|കലോറി|സാധാരണമാണ് ഈ എണ്ണം/i;
    for (const d of partA) {
      for (const [key, value] of Object.entries(d)) {
        expect(value, key).not.toMatch(banned);
        if (key !== 'pg.caffeine') expect(value, key).not.toMatch(/\bmg\b/);
      }
    }
  });
  it('keeps pregnancy, ASHA and doctor words out of discreet labels', () => {
    const banned = /pregnan|baby|kick|labour|asha|doctor|ഗർഭ|കുഞ്ഞ|പ്രസവ|ആശാ|ആശയ|ഡോക്ടർ/i;
    for (const d of [enPreg, mlPreg, enCare, mlCare] as Record<string, string>[]) {
      for (const [key, value] of Object.entries(d)) if (key.startsWith('discreet.')) expect(value, key).not.toMatch(banned);
    }
  });
});

describe('text', () => {
  it('shows no stray backslashes', () => {
    for (const d of [enPreg, mlPreg, enWeeks, mlWeeks, enCare, mlCare] as Record<string, string>[]) {
      for (const [key, value] of Object.entries(d)) expect(value, key).not.toContain('\\');
    }
  });
});
