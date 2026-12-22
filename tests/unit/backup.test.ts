import { describe, expect, it } from 'vitest';
import { addAsNewProfiles, createBackup, parseBackup } from '@/lib/backup';
import { migrate } from '@/lib/migrate';
import { DEFAULT_PREFS } from '@/lib/types';
import { profile, sample } from './helpers';

const today = '2026-12-22';
const exportedAt = '2026-12-22T10:00:00.000Z';
const plain = () => createBackup(sample(), DEFAULT_PREFS, { exportedAt });
const passphrase = 'long enough phrase';
const tamper = async (change: (file: ReturnType<typeof JSON.parse>) => void) => {
  const file = JSON.parse(await plain());
  change(file);
  return parseBackup(JSON.stringify(file), { today });
};

describe('backup', () => {
  it('round trips unprotected and protected', async () => {
    expect(await parseBackup(await plain(), { today })).toMatchObject({
      ok: true, data: sample(), prefs: DEFAULT_PREFS, exportedAt,
    });
    const text = await createBackup(sample(), DEFAULT_PREFS, { exportedAt, passphrase, iterations: 10 });
    expect(text).not.toContain('secret note');
    expect(await parseBackup(text, { today, passphrase })).toMatchObject({ ok: true, data: sample() });
    expect(await parseBackup(text, { today })).toMatchObject({ reason: 'needPassphrase' });
    expect(await parseBackup(text, { today, passphrase: 'wrong phrase!' })).toMatchObject({
      reason: 'wrongPassphrase',
    });
  });

  it('refuses a short passphrase', async () => {
    await expect(createBackup(sample(), DEFAULT_PREFS, { exportedAt, passphrase: 'short' })).rejects.toThrow();
  });

  it('refuses truncated, foreign, oversize and newer files', async () => {
    const text = await plain();
    expect(await parseBackup(text.slice(0, 100), { today })).toMatchObject({ reason: 'notJson' });
    expect(await parseBackup('{"app":"other"}', { today })).toMatchObject({ reason: 'notThinkal' });
    expect(await parseBackup('x'.repeat(21 * 1024 * 1024), { today })).toMatchObject({ reason: 'tooLarge' });
    expect(await tamper((f) => (f.schema = 2))).toMatchObject({ reason: 'newer' });
    expect(await tamper((f) => (f.format = 2))).toMatchObject({ reason: 'newer' });
  });

  it('names the first bad field', async () => {
    expect(await tamper((f) => (f.data.logs[0].tempC = 99))).toMatchObject({
      reason: 'invalid', field: 'logs[0].tempC',
    });
    expect(await tamper((f) => (f.data.periods[1].start = '2026-02-30'))).toMatchObject({
      field: 'periods[1].start',
    });
    expect(await tamper((f) => (f.data.plans[0].profileId = 'ghost'))).toMatchObject({
      field: 'plans[0].profileId',
    });
    expect(await tamper((f) => f.data.logs.push({ ...f.data.logs[0], id: 'again' }))).toMatchObject({
      field: 'logs[1].date',
    });
    expect(await tamper((f) => delete f.data.items)).toMatchObject({ field: 'items' });
  });

  it('enforces the 8-profile limit', async () => {
    const nine = await tamper((f) => {
      for (let i = 2; i <= 9; i++) f.data.profiles.push(profile({ id: `p${i}` }));
    });
    expect(nine).toMatchObject({ field: 'profiles' });

    const current = { ...sample(), profiles: ['a', 'b', 'c', 'd', 'e', 'f', 'g'].map((id) => profile({ id })) };
    const merged = addAsNewProfiles(current, sample())!;
    expect(merged.profiles).toHaveLength(8);
    const added = merged.profiles[7];
    expect(added.id).not.toBe('p1');
    expect(merged.periods.at(-1)!.profileId).toBe(added.id);
    expect(addAsNewProfiles(merged, sample())).toBeNull();
  });

  it('is unharmed by __proto__ keys', async () => {
    const text = (await plain()).replace(
      '"dismissed":{}',
      '"__proto__":{"polluted":1},"dismissed":{"__proto__":"x"}',
    );
    const result = await parseBackup(text, { today });
    expect(result.ok).toBe(true);
    expect(result.ok && Object.keys(result.data.profiles[0].dismissed)).toEqual([]);
    expect(result.ok && Object.getPrototypeOf(result.data.profiles[0])).toBe(Object.prototype);
    expect(({} as Record<string, unknown>).polluted).toBeUndefined();
  });

  it('runs migrations in order', () => {
    const table = { 1: (d: ReturnType<typeof sample>) => ({ ...d, plans: [] }) };
    expect(migrate(sample(), 1, 2, table).plans).toEqual([]);
    expect(() => migrate(sample(), 2, 3, table)).toThrow();
  });
});
