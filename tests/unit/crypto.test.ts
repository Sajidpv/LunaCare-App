import 'fake-indexeddb/auto';
import { afterEach, describe, expect, it, vi } from 'vitest';
import {
  decryptText, encryptText, formatRecoveryCode, generateDek, generateRecoveryCode, importDek,
  normalizeRecoveryCode, retryDelayMs, unwrapDek, wrapDek,
} from '@/lib/crypto';
import { createStore, toEntities, type Store } from '@/lib/store';
import { sample } from './helpers';

const stores: Store[] = [];
let n = 0;
let clock = 1_000_000;

async function fresh(name = `crypto-${++n}`) {
  const store = createStore({ dbName: name, iterations: 10, now: () => clock });
  stores.push(store);
  await store.open();
  return store;
}

async function seeded() {
  const store = await fresh();
  await store.commit(toEntities(sample()).map((put) => ({ put })));
  return store;
}

/* Payloads only: the fixture ids spell out dates, real ids are random. */
const dump = async (s: Store) =>
  JSON.stringify((await s.db.records.toArray()).map((r) => r.payload));

afterEach(() => {
  stores.splice(0).forEach((s) => s.close());
  vi.restoreAllMocks();
});

describe('crypto wrappers', () => {
  it('round trips and binds data to its record id', async () => {
    const key = await importDek(generateDek());
    const a = await encryptText(key, 'ആർത്തവം', 'thinkal:1:a');
    const b = await encryptText(key, 'ആർത്തവം', 'thinkal:1:a');
    expect(a.iv).not.toBe(b.iv);
    expect(a.ct).not.toBe(b.ct);
    expect(await decryptText(key, a, 'thinkal:1:a')).toBe('ആർത്തവം');
    await expect(decryptText(key, a, 'thinkal:1:b')).rejects.toThrow();
  });

  it('unwraps only with the right secret', async () => {
    const dek = generateDek();
    const wrap = await wrapDek(dek, '123456', 10);
    expect(await unwrapDek(wrap, '123456', 10)).toEqual(dek);
    expect(await unwrapDek(wrap, '654321', 10)).toBeNull();
  });

  it('makes and normalises recovery codes', () => {
    const code = generateRecoveryCode();
    expect(code).toMatch(/^[0-9A-HJKMNP-TV-Z]{20}$/);
    expect(formatRecoveryCode(code).split(' ')).toHaveLength(5);
    expect(normalizeRecoveryCode(' oil0-abcd ')).toBe('0110ABCD');
  });

  it('doubles the delay up to 15 minutes', () => {
    expect([4, 5, 6, 7, 30].map(retryDelayMs)).toEqual([0, 30_000, 60_000, 120_000, 900_000]);
  });
});

describe('store', () => {
  it('keeps data across a reopen', async () => {
    const store = await seeded();
    await store.setPrefs({ lang: 'ml' });
    const again = await fresh(store.db.name);
    expect(again.getSnapshot().status).toBe('ready');
    expect(again.getSnapshot().prefs.lang).toBe('ml');
    expect(again.getSnapshot().data.periods).toHaveLength(3);
  });

  it('keeps another tab\'s preference changes', async () => {
    const first = await seeded();
    const second = await fresh(first.db.name);
    await first.setPrefs({ lang: 'ml' });
    await second.setPrefs({ theme: 'dark' });
    const again = await fresh(first.db.name);
    expect(again.getSnapshot().prefs).toMatchObject({ lang: 'ml', theme: 'dark' });
  });

  it('encrypts everything with a PIN and unlocks again', async () => {
    const store = await seeded();
    expect(await dump(store)).toContain('secret note');
    await store.enablePin('123456');
    const raw = await dump(store);
    for (const secret of ['secret note', 'Anju', '2026-09', 'periods', 'profileId']) {
      expect(raw).not.toContain(secret);
    }

    const again = await fresh(store.db.name);
    expect(again.getSnapshot()).toMatchObject({ status: 'locked', data: { profiles: [] } });
    expect(await again.unlock('000000')).toMatchObject({ ok: false, reason: 'wrong' });
    expect(await again.unlock('123456')).toEqual({ ok: true });
    expect(again.getSnapshot().data.logs[0].note).toContain('secret note');

    await again.commit([{ put: { kind: 'plans', value: { ...sample().plans[0], id: 'new' } } }]);
    expect(await dump(again)).not.toContain('Kochi');
  });

  it('makes wrong guesses wait after five failures', async () => {
    const store = await seeded();
    await store.enablePin('123456');
    await store.lock();
    for (let i = 0; i < 5; i++) await store.unlock('000000');
    expect(await store.unlock('123456')).toMatchObject({ reason: 'wait', retryAt: clock + 30_000 });
    clock += 30_000;
    expect(await store.unlock('123456')).toEqual({ ok: true });
  });

  it('recovers with the code, which is then replaced', async () => {
    const store = await seeded();
    const code = await store.enablePin('123456');
    await store.lock();
    expect(await store.recover('0'.repeat(20), '222222')).toEqual({ ok: false });
    const typed = formatRecoveryCode(code).toLowerCase();
    const result = await store.recover(typed, '222222');
    expect(result.ok).toBe(true);
    expect(store.getSnapshot().data.periods).toHaveLength(3);
    await store.lock();
    expect(await store.recover(code, '333333')).toEqual({ ok: false });
    expect(await store.unlock('222222')).toEqual({ ok: true });
  });

  it('changes and removes the PIN', async () => {
    const store = await seeded();
    await store.enablePin('123456');
    const before = await dump(store);
    expect(await store.changePin('999999', '222222')).toMatchObject({ ok: false });
    expect(await store.changePin('123456', '222222')).toEqual({ ok: true });
    expect(await dump(store)).toBe(before);
    expect(await store.disablePin('222222')).toEqual({ ok: true });
    expect(await dump(store)).toContain('secret note');
    expect(store.getSnapshot().pinEnabled).toBe(false);
  });

  it('leaves plaintext readable if turning the PIN on is interrupted', async () => {
    const store = await seeded();
    vi.spyOn(store.db.records, 'bulkPut').mockImplementationOnce(() => {
      throw new Error('interrupted');
    });
    await expect(store.enablePin('123456')).rejects.toThrow();
    const again = await fresh(store.db.name);
    expect(again.getSnapshot()).toMatchObject({ status: 'ready', pinEnabled: false });
    expect(again.getSnapshot().data.periods).toHaveLength(3);
  });

  it('rolls memory back when a write fails', async () => {
    const store = await seeded();
    vi.spyOn(store.db.records, 'bulkPut').mockImplementationOnce(() => {
      throw new Error('QuotaExceededError');
    });
    const saving = store.commit([{ put: { kind: 'plans', value: { ...sample().plans[0], id: 'lost' } } }]);
    expect(store.getSnapshot().data.plans).toHaveLength(2);
    expect(await saving).toBe(false);
    await store.flush();
    expect(store.getSnapshot()).toMatchObject({ saveError: true });
    expect(store.getSnapshot().data.plans).toHaveLength(1);
  });

  it('never lets a stale tab write plaintext after a PIN is set', async () => {
    const first = await seeded();
    const stale = await fresh(first.db.name);
    stale.close();
    await stale.db.open();
    await first.enablePin('123456');
    expect(await stale.commit([{ put: { kind: 'plans', value: { ...sample().plans[0], id: 'x' } } }])).toBe(false);
    expect(await dump(first)).not.toContain('Kochi');
  });

  it('erases everything', async () => {
    const store = await seeded();
    await store.enablePin('123456');
    await store.eraseAll();
    expect(await store.db.records.count()).toBe(0);
    // Only the mark that stops another tab writing with the erased key may remain.
    expect((await store.db.meta.toArray()).filter((r) => !r.key.startsWith('retired:'))).toEqual([]);
    expect(store.getSnapshot()).toMatchObject({ status: 'ready', pinEnabled: false });
  });

  it('refuses a database from a newer version', async () => {
    const store = await seeded();
    await store.db.meta.put({ key: 'schemaVersion', value: 99 });
    const again = await fresh(store.db.name);
    expect(again.getSnapshot()).toMatchObject({ status: 'error', error: 'newer' });
  });
});
