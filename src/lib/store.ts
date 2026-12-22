/*
 * In-memory store backed by IndexedDB. Writes update memory first, then go through one
 * serial queue. WebCrypto work is always finished before a transaction starts.
 */
import {
  cryptoAvailable, decryptText, encryptText, generateDek, generateRecoveryCode, importDek,
  isValidPin, normalizeRecoveryCode, PBKDF2_ITERATIONS, retryDelayMs, unwrapDek, wrapDek,
} from './crypto';
import {
  createDb, KINDS, recordAad, type Entity, type Kind, type Security, type StoredRecord,
  type ThinkalDb,
} from './db';
import { newId } from './id';
import { migrate, SCHEMA_VERSION } from './migrate';
import { DEFAULT_PREFS, emptyData, upgradeProfile, type AppData, type Prefs } from './types';

export type StoreStatus = 'loading' | 'locked' | 'ready' | 'error';

export interface State {
  status: StoreStatus;
  prefs: Prefs;
  data: AppData;
  pinEnabled: boolean;
  /** "Couldn't save. Your phone may be out of space." */
  saveError: boolean;
  /** Why the database could not be used. */
  error?: 'unavailable' | 'newer';
}

export type Op = { put: Entity } | { remove: { kind: Kind; id: string } };

export type UnlockResult =
  | { ok: true }
  | { ok: false; reason: 'wrong' | 'wait'; retryAt: number };

export interface StoreOptions {
  dbName?: string;
  /** Lowered only by tests. */
  iterations?: number;
  now?: () => number;
}

/** Non-sensitive mirror read by the pre-paint script in the root layout. */
export const UI_MIRROR_KEY = 'thinkal.ui';
/** Set once the Hide button has been explained. */
export const HIDE_SEEN_KEY = 'thinkal.hideSeen';

const idOf = (op: Op) => ('put' in op ? op.put.value.id : op.remove.id);

function applyOps(data: AppData, ops: Op[]): AppData {
  const next: AppData = { ...data };
  for (const op of ops) {
    const kind = 'put' in op ? op.put.kind : op.remove.kind;
    const list = (next[kind] as { id: string }[]).slice();
    const index = list.findIndex((x) => x.id === idOf(op));
    if ('put' in op) {
      if (index >= 0) list[index] = op.put.value;
      else list.push(op.put.value);
    } else if (index >= 0) list.splice(index, 1);
    Object.assign(next, { [kind]: list });
  }
  return next;
}

export const toEntities = (data: AppData): Entity[] =>
  KINDS.flatMap((kind) => data[kind].map((value) => ({ kind, value }) as Entity));

export function createStore(options: StoreOptions = {}) {
  const db: ThinkalDb = createDb(options.dbName);
  const iterations = options.iterations ?? PBKDF2_ITERATIONS;
  const now = options.now ?? Date.now;

  let state: State = {
    status: 'loading', prefs: DEFAULT_PREFS, data: emptyData(), pinEnabled: false, saveError: false,
  };
  let key: CryptoKey | null = null;
  let keyId: string | null = null;
  let queue: Promise<unknown> = Promise.resolve();
  /** Queued jobs that a write must not overtake (load, PIN changes, restore, erase). */
  let exclusive = 0;
  /** Resolves when the last write has opened its transaction, which fixes its order. */
  let begun: Promise<unknown> = Promise.resolve();
  const pending = new Set<Op[]>();
  const pendingPrefs = new Set<Partial<Prefs>>();
  let persisted = false;
  const listeners = new Set<() => void>();
  const channel =
    typeof BroadcastChannel === 'undefined' ? null : new BroadcastChannel(options.dbName ?? 'thinkal');

  const set = (patch: Partial<State>) => {
    state = { ...state, ...patch };
    listeners.forEach((l) => l());
  };

  function enqueue<T>(job: () => Promise<T>): Promise<T> {
    exclusive++;
    const run = queue.then(job).finally(() => exclusive--);
    queue = run.catch(() => undefined);
    return run;
  }

  /*
   * A reload or a closed app aborts any transaction that still needs this page. So a write
   * does not wait for earlier writes to finish: once its rows are ready it sends every
   * request at once and calls commit(), and the browser finishes it without the page.
   * IndexedDB runs such transactions in the order they were opened.
   */
  function write<R>(prepare: () => R | Promise<R>, send: (prepared: R) => Promise<void>): Promise<void> {
    const start = () => {
      const prepared = prepare();
      const opened = begun.then(async () => {
        const ready = await prepared;
        return { finished: send(ready) };
      });
      begun = opened.catch(() => undefined);
      return opened.then((o) => o.finished);
    };
    if (exclusive) return enqueue(start);
    const finished = start();
    const settled = finished.catch(() => undefined);
    queue = queue.then(() => settled);
    return finished;
  }

  const meta = async <T>(k: 'prefs' | 'schemaVersion' | 'security' | 'rev', tx?: IDBTransaction) =>
    (await db.meta.get(k, tx))?.value as T | undefined;

  /** Changes on every write. Not a counter, so that writing it needs no read first. */
  const bumpRev = (tx: IDBTransaction) => db.meta.put({ key: 'rev', value: newId() }, tx);

  const announce = () => channel?.postMessage('changed');

  function mirror(prefs: Prefs) {
    try {
      globalThis.localStorage?.setItem(
        UI_MIRROR_KEY,
        JSON.stringify({ theme: prefs.theme, lang: prefs.lang, discreet: prefs.discreet }),
      );
    } catch {
      // Storage can be blocked; the only effect is a theme flash on next load.
    }
  }

  async function seal(entities: Entity[], withKey: CryptoKey | null): Promise<StoredRecord[]> {
    return Promise.all(
      entities.map(async (p) => ({
        id: p.value.id,
        payload: withKey
          ? await encryptText(withKey, JSON.stringify(p), recordAad(p.value.id))
          : { p },
      })),
    );
  }

  async function open_(records: StoredRecord[], withKey: CryptoKey | null): Promise<AppData> {
    const entities = await Promise.all(
      records.map(async ({ id, payload }): Promise<Entity> => {
        if ('p' in payload) return payload.p;
        if (!withKey) throw new Error('Locked');
        return JSON.parse(await decryptText(withKey, payload, recordAad(id))) as Entity;
      }),
    );
    const data = emptyData();
    for (const e of entities) (data[e.kind] as { id: string }[]).push(e.value);
    return data;
  }

  /** Reads everything from disk. Must run inside the queue. */
  async function load(): Promise<void> {
    const { prefs, version, security, records } = await db.transaction('r', ['meta', 'records'], async (tx) => ({
        prefs: await meta<Prefs>('prefs', tx),
        version: await meta<number>('schemaVersion', tx),
        security: await meta<Security>('security', tx),
        records: await db.records.toArray(tx),
      }),
    );
    const merged: Prefs = { ...DEFAULT_PREFS, ...prefs };
    for (const patch of pendingPrefs) Object.assign(merged, patch);
    if (version !== undefined && version > SCHEMA_VERSION) {
      set({ status: 'error', error: 'newer' });
      return;
    }
    if (security && (!key || keyId !== security.keyId)) {
      key = null;
      keyId = null;
      set({ status: 'locked', prefs: merged, data: emptyData(), pinEnabled: true });
      return;
    }
    if (!security) {
      key = null;
      keyId = null;
    }
    let data = await open_(records, key);
    if (version !== undefined && version < SCHEMA_VERSION) {
      data = migrate(data, version);
      await rewrite(data, key);
    }
    data.profiles = data.profiles.map(upgradeProfile);
    for (const ops of pending) data = applyOps(data, ops);
    mirror(merged);
    set({ status: 'ready', prefs: merged, data, pinEnabled: !!security, error: undefined });
  }

  async function rewrite(data: AppData, withKey: CryptoKey | null) {
    const sealed = await seal(toEntities(data), withKey);
    await db.transaction('rw', ['meta', 'records'], async (tx) => {
      await db.records.clear(tx);
      await db.records.bulkPut(sealed, tx);
      await db.meta.put({ key: 'schemaVersion', value: SCHEMA_VERSION }, tx);
      await bumpRev(tx);
    });
  }

  function open(): Promise<void> {
    return enqueue(async () => {
      try {
        await db.open();
        await load();
      } catch {
        set({ status: 'error', error: 'unavailable' });
      }
    });
  }

  if (channel) channel.onmessage = () => void enqueue(load).catch(() => undefined);

  function fail() {
    set({ saveError: true });
    // Roll memory back to what is really on disk (plus writes still waiting).
    void enqueue(load).catch(() => undefined);
  }

  /**
   * Aborts the transaction if the key these rows were sealed with is no longer the one in
   * use, without a read first: `add` fails when the row exists. Without a PIN that row is
   * `security` itself; with one it is the mark left when a key is retired.
   */
  function guard(tx: IDBTransaction, usedKeyId: string | null) {
    const row = usedKeyId === null ? 'security' : (`retired:${usedKeyId}` as const);
    const store = tx.objectStore('meta');
    store.add({ key: row, value: null });
    store.delete(row);
  }

  /** Applies a batch of changes atomically. Resolves to false if it could not be saved. */
  function commit(ops: Op[]): Promise<boolean> {
    if (state.status !== 'ready') return Promise.resolve(false);
    pending.add(ops);
    set({ data: applyOps(state.data, ops), saveError: false });
    const puts = ops.flatMap((o) => ('put' in o ? [o.put] : []));
    const removes = ops.flatMap((o) => ('remove' in o ? [o.remove.id] : []));
    return write(
      async () => {
        const usedKeyId = keyId;
        // Without a PIN there is nothing to wait for.
        const rows = key ? await seal(puts, key) : puts.map((p) => ({ id: p.value.id, payload: { p } }));
        return { usedKeyId, rows };
      },
      ({ usedKeyId, rows }) =>
        db.transaction('rw', ['meta', 'records'], async (tx) => {
          guard(tx, usedKeyId);
          const sent = [
            db.records.bulkPut(rows, tx),
            db.records.bulkDelete(removes, tx),
            db.meta.put({ key: 'schemaVersion', value: SCHEMA_VERSION }, tx),
            bumpRev(tx),
          ];
          tx.commit();
          await Promise.all(sent);
        }),
    ).then(
      () => {
        pending.delete(ops);
        announce();
        if (!persisted && puts.some((e) => e.kind === 'periods')) {
          persisted = true;
          void globalThis.navigator?.storage?.persist?.().catch(() => undefined);
        }
        return true;
      },
      () => {
        pending.delete(ops);
        fail();
        return false;
      },
    );
  }

  function setPrefs(patch: Partial<Prefs>): Promise<boolean> {
    const own = { ...patch };
    pendingPrefs.add(own);
    const prefs = { ...state.prefs, ...own };
    set({ prefs, saveError: false });
    mirror(prefs);
    return write(
      () => null,
      // Merge onto what is on disk, so another tab's changes are not overwritten.
      () =>
        db.transaction('rw', ['meta'], (tx) =>
          new Promise<void>((resolve) => {
            const store = tx.objectStore('meta');
            const read = store.get('prefs');
            read.onsuccess = () => {
              const stored = (read.result as { value?: Prefs } | undefined)?.value;
              store.put({ key: 'prefs', value: { ...DEFAULT_PREFS, ...stored, ...own } });
              store.put({ key: 'rev', value: newId() });
              tx.commit();
              resolve();
            };
          }),
        ),
    ).then(
      () => {
        pendingPrefs.delete(own);
        announce();
        return true;
      },
      () => {
        pendingPrefs.delete(own);
        fail();
        return false;
      },
    );
  }

  /** Swaps records and `security` in one transaction; a failure leaves the old state. */
  async function reencrypt(nextKey: CryptoKey | null, security: Security | null) {
    const before = await meta<unknown>('rev');
    const data = await open_(await db.records.toArray(), key);
    const sealed = await seal(toEntities(data), nextKey);
    await db.transaction('rw', ['meta', 'records'], async (tx) => {
      if ((await meta<unknown>('rev', tx)) !== before) throw new Error('Changed elsewhere');
      await db.records.clear(tx);
      await db.records.bulkPut(sealed, tx);
      if (security) await db.meta.put({ key: 'security', value: security }, tx);
      else await db.meta.delete('security', tx);
      // A tab still holding the old key must not write with it again.
      if (keyId && keyId !== security?.keyId) await db.meta.put({ key: `retired:${keyId}`, value: true }, tx);
      await bumpRev(tx);
    });
    key = nextKey;
    keyId = security?.keyId ?? null;
    set({ pinEnabled: !!security });
    announce();
  }

  async function buildSecurity(
    dek: Uint8Array<ArrayBuffer>,
    pin: string,
    id: string,
    recoveryCode: string = generateRecoveryCode(),
  ) {
    const security: Security = {
      v: 1,
      keyId: id,
      iterations,
      pin: await wrapDek(dek, pin, iterations),
      recovery: await wrapDek(dek, recoveryCode, iterations),
      fails: 0,
      nextTryAt: 0,
    };
    return { security, recoveryCode };
  }

  /**
   * Turns the PIN on and returns the recovery code, which is shown once. The screen passes
   * a code it has already shown and had confirmed, so the PIN is never on without it.
   */
  function enablePin(pin: string, code?: string): Promise<string> {
    return enqueue(async () => {
      if (state.status !== 'ready' || state.pinEnabled) throw new Error('Not allowed');
      if (!isValidPin(pin)) throw new Error('PIN must be 6 digits');
      if (!cryptoAvailable()) throw new Error('Encryption unavailable');
      const dek = generateDek();
      try {
        const { security, recoveryCode } = await buildSecurity(dek, pin, newId(), code);
        await reencrypt(await importDek(dek), security);
        return recoveryCode;
      } finally {
        dek.fill(0);
      }
    });
  }

  async function recordFailure(security: Security): Promise<UnlockResult> {
    const fails = security.fails + 1;
    const nextTryAt = now() + retryDelayMs(fails);
    await db.meta.put({ key: 'security', value: { ...security, fails, nextTryAt } });
    return { ok: false, reason: 'wrong', retryAt: nextTryAt };
  }

  /** Checks the PIN and, if right, hands the raw data key to `apply`, then zeroes it. */
  async function withPin(
    pin: string,
    apply: (dek: Uint8Array<ArrayBuffer>, security: Security) => Promise<void>,
  ): Promise<UnlockResult> {
    const security = await meta<Security>('security');
    if (!security) throw new Error('PIN is off');
    if (now() < security.nextTryAt) return { ok: false, reason: 'wait', retryAt: security.nextTryAt };
    const dek = await unwrapDek(security.pin, pin, security.iterations);
    if (!dek) return recordFailure(security);
    try {
      const clean = { ...security, fails: 0, nextTryAt: 0 };
      await db.meta.put({ key: 'security', value: clean });
      await apply(dek, clean);
    } finally {
      dek.fill(0);
    }
    return { ok: true };
  }

  const unlock = (pin: string) =>
    enqueue(() =>
      withPin(pin, async (dek, security) => {
        key = await importDek(dek);
        keyId = security.keyId;
        await load();
      }),
    );

  const disablePin = (pin: string) =>
    enqueue(() =>
      withPin(pin, async (dek) => {
        key = await importDek(dek);
        await reencrypt(null, null);
      }),
    );

  /** Rewraps the data key only; records are untouched. */
  const changePin = (current: string, next: string) =>
    enqueue(async () => {
      if (!isValidPin(next)) throw new Error('PIN must be 6 digits');
      return withPin(current, async (dek, security) => {
        const pin = await wrapDek(dek, next, security.iterations);
        await db.meta.put({ key: 'security', value: { ...security, pin } });
      });
    });

  /** Forgotten PIN: the recovery code sets a new PIN and is replaced by a new code. */
  const recover = (code: string, newPin: string, nextCode?: string) =>
    enqueue(async (): Promise<{ ok: true; recoveryCode: string } | { ok: false }> => {
      if (!isValidPin(newPin)) throw new Error('PIN must be 6 digits');
      const security = await meta<Security>('security');
      if (!security) return { ok: false };
      const dek = await unwrapDek(security.recovery, normalizeRecoveryCode(code), security.iterations);
      if (!dek) return { ok: false };
      try {
        const next = await buildSecurity(dek, newPin, security.keyId, nextCode);
        await db.meta.put({ key: 'security', value: next.security });
        key = await importDek(dek);
        keyId = security.keyId;
        await load();
        return { ok: true, recoveryCode: next.recoveryCode };
      } finally {
        dek.fill(0);
      }
    });

  const lock = () =>
    enqueue(async () => {
      if (!state.pinEnabled) return;
      key = null;
      keyId = null;
      set({ status: 'locked', data: emptyData() });
    });

  /** Restore: swaps in the whole data set and prefs atomically, keeping the PIN as it is. */
  function replaceAll(data: AppData, prefs: Prefs): Promise<boolean> {
    return enqueue(async () => {
      if (state.status !== 'ready') return false;
      try {
        const usedKeyId = keyId;
        const sealed = await seal(toEntities(data), key);
        await db.transaction('rw', ['meta', 'records'], async (tx) => {
          const security = await meta<Security>('security', tx);
          if ((security?.keyId ?? null) !== usedKeyId) throw new Error('Key changed');
          await db.records.clear(tx);
          await db.records.bulkPut(sealed, tx);
          await db.meta.put({ key: 'prefs', value: prefs }, tx);
          await db.meta.put({ key: 'schemaVersion', value: SCHEMA_VERSION }, tx);
          await bumpRev(tx);
        });
        announce();
        await load();
        return true;
      } catch {
        fail();
        return false;
      }
    });
  }

  /** Delete all data, including the PIN. Also the "erase and start again" path. */
  const eraseAll = () =>
    enqueue(async () => {
      await db.transaction('rw', ['meta', 'records'], async (tx) => {
        await db.records.clear(tx);
        const old = keyId ?? (await meta<Security>('security', tx))?.keyId;
        await db.meta.clear(tx);
        if (old) await db.meta.put({ key: `retired:${old}`, value: true }, tx);
      });
      key = null;
      keyId = null;
      pending.clear();
      pendingPrefs.clear();
      try {
        globalThis.localStorage?.removeItem(UI_MIRROR_KEY);
        globalThis.localStorage?.removeItem(HIDE_SEEN_KEY);
      } catch {
        // Nothing to remove if storage is blocked.
      }
      set({
        status: 'ready', prefs: DEFAULT_PREFS, data: emptyData(), pinEnabled: false, saveError: false,
      });
      announce();
    });

  return {
    db,
    subscribe(listener: () => void) {
      listeners.add(listener);
      return () => {
        listeners.delete(listener);
      };
    },
    getSnapshot: () => state,
    open,
    commit,
    setPrefs,
    enablePin,
    disablePin,
    changePin,
    unlock,
    recover,
    lock,
    replaceAll,
    eraseAll,
    /** Resolves when every queued write has finished. */
    flush: () => enqueue(async () => undefined),
    close() {
      channel?.close();
      db.close();
    },
  };
}

export type Store = ReturnType<typeof createStore>;
