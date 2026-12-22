import { describe, expect, it } from 'vitest';
import { enUx } from '@/i18n/en-ux';
import { mlUx } from '@/i18n/ml-ux';
import { enGuide } from '@/i18n/en-guide';
import { mlGuide } from '@/i18n/ml-guide';
import { enChart } from '@/i18n/en-chart';
import { mlChart } from '@/i18n/ml-chart';
import { createBackup, parseBackup } from '@/lib/backup';
import { checkIn } from '@/lib/checkin';
import { health } from '@/lib/health';
import { byCycleDay, energy, frequency, habits, lengths } from '@/lib/insights';
import { DEFAULT_PREFS } from '@/lib/types';
import { cycles, log, period, profile, sample } from './helpers';

const today = '2026-12-22';

describe('health notes', () => {
  const data = (periods = cycles('2026-09-01', [28, 28, 28]), logs = [] as ReturnType<typeof log>[]) =>
    ({ ...sample(), periods, logs });

  it('asks for more before it says anything', () => {
    expect(health(data([period('2026-12-01')]), profile(), today).level).toBe('unknown');
  });

  it('only says that nothing is flagged', () => {
    expect(health(data(), profile(), today)).toEqual({ level: 'clear', reasons: [] });
  });

  it('takes the most urgent rule and keeps the entries behind it', () => {
    const logs = [log('2026-12-01', { soaking: true }), ...['2026-12-03', '2026-12-05', '2026-12-09'].map((d) => log(d, { flow: 'spotting' }))];
    const found = health(data(undefined, logs), profile(), today);
    expect(found.level).toBe('soon');
    expect(found.reasons.find((r) => r.id === 'soaking')?.dates).toEqual(['2026-12-01']);
  });

  it('says to make contact now for bleeding in pregnancy', () => {
    const p = profile({ stage: 'pregnant', pregnancy: { basis: 'lmp', date: '2026-09-15', startedOn: '2026-12-01' } });
    expect(health(data([], [log('2026-12-20', { flow: 'light' })]), p, today).level).toBe('now');
  });

  // The app cannot know that anyone is well.
  it('never calls anyone healthy or normal', () => {
    for (const [key, value] of [...Object.entries(enUx), ...Object.entries(mlUx), ...Object.entries(enGuide), ...Object.entries(mlGuide), ...Object.entries(enChart), ...Object.entries(mlChart)]) {
      if (/health\.|rule\./.test(key)) expect(value, key).not.toMatch(/\bhealthy\b|\bnormal\b|ആരോഗ്യവതി|സാധാരണ നില/i);
    }
  });
});

describe('check-in', () => {
  it('counts flow, pain, mood and the list', () => {
    const data = { ...sample(), logs: [] };
    const empty = checkIn(data, profile(), today);
    expect(empty).toMatchObject({ started: false, left: empty.total });
    const some = checkIn({ ...data, logs: [log(today, { pain: 0, moods: ['calm'] })] }, profile(), today);
    expect(some).toMatchObject({ started: true, left: some.total - 2 });
  });
});

describe('insight figures', () => {
  const data = {
    ...sample(),
    logs: [
      log('2026-09-01', { pain: 3, symptoms: ['legPain'], custom: ['Jaw ache'], energy: 1 }),
      log('2026-09-29', { pain: 1, custom: ['Jaw ache'], doses: [{ itemId: 'i1', time: '09:00', skipped: true }] }),
    ],
  };
  it('averages and counts only what was noted', () => {
    expect(lengths(data, profile()).cycle.map((x) => x.value)).toEqual([28, 29]);
    expect(byCycleDay(data, profile(), today, 'pain')[0]).toEqual({ day: 1, value: 2, count: 2 });
    expect(byCycleDay(data, profile(), today, 'pain')[1].value).toBeUndefined();
    expect(frequency(data, profile(), '2026-10-01', 'symptoms')[0]).toEqual({ id: 'Jaw ache', value: 2 });
    expect(energy(data, profile(), '2026-10-01')).toEqual([{ id: '1', value: 1 }]);
    expect(habits(data, profile(), '2026-09-29').at(-1)).toMatchObject({ taken: 0, skipped: 1 });
  });
});

describe('backups', () => {
  const prefs = { ...DEFAULT_PREFS, checkInAuto: false };
  it('carries the new fields', async () => {
    const data = sample();
    data.profiles = [profile({ products: { using: ['cup'] }, customSymptoms: ['Jaw ache'], birthYear: 1999, birthMonth: 4, birthDay: 7 })];
    data.logs = [log('2026-09-02', { energy: 3, custom: ['Jaw ache'], symptoms: ['dizziness', 'poorSleep'] })];
    const parsed = await parseBackup(await createBackup(data, prefs, { exportedAt: '2026-12-20T10:00:00.000Z' }), { today });
    expect(parsed).toMatchObject({ ok: true, data: { profiles: data.profiles, logs: data.logs }, prefs: { checkInAuto: false } });
  });

  it('opens a file made under the old name', async () => {
    const file = await createBackup(sample(), prefs, { exportedAt: '2026-12-20T10:00:00.000Z' });
    expect(file).toContain('"app":"lunacare"');
    expect((await parseBackup(file.replace('"app":"lunacare"', '"app":"thinkal"'), { today })).ok).toBe(true);
  });
});
