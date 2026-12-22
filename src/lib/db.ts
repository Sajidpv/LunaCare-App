import type { Sealed, Wrap } from './crypto';
import type {
  AppData, AshaEntry, AskItem, CheckIn, Contact, DayLog, KitItem, MovementNote, Period, Plan, Profile,
  Purchase, RoutineItem, RoutineTick, TighteningRun, Visit,
} from './types';

export type Entity =
  | { kind: 'profiles'; value: Profile }
  | { kind: 'periods'; value: Period }
  | { kind: 'logs'; value: DayLog }
  | { kind: 'items'; value: KitItem }
  | { kind: 'purchases'; value: Purchase }
  | { kind: 'plans'; value: Plan }
  | { kind: 'checkins'; value: CheckIn }
  | { kind: 'routines'; value: RoutineItem }
  | { kind: 'ticks'; value: RoutineTick }
  | { kind: 'movements'; value: MovementNote }
  | { kind: 'tightenings'; value: TighteningRun }
  | { kind: 'contacts'; value: Contact }
  | { kind: 'visits'; value: Visit }
  | { kind: 'ashaLog'; value: AshaEntry }
  | { kind: 'asks'; value: AskItem };

export type Kind = keyof AppData;
export const KINDS: Kind[] = [
  'profiles', 'periods', 'logs', 'items', 'purchases', 'plans',
  'checkins', 'routines', 'ticks',
  'movements', 'tightenings', 'contacts', 'visits', 'ashaLog', 'asks',
];

/** Only the random id is indexed: kind, date and profile stay inside the payload. */
export interface StoredRecord {
  id: string;
  payload: { p: Entity } | Sealed;
}

export interface Security {
  v: 1;
  /** Identifies the data key, so another tab never writes with the wrong one. */
  keyId: string;
  iterations: number;
  pin: Wrap;
  recovery: Wrap;
  fails: number;
  nextTryAt: number;
}

export interface MetaRow {
  /** `retired:<keyId>` marks a data key that must never write again. */
  key: 'prefs' | 'schemaVersion' | 'security' | 'rev' | `retired:${string}`;
  value: unknown;
}

/*
 * A small wrapper over IndexedDB, in place of a database library that alone took the app
 * over its first-load size limit. A call made inside `transaction` must be passed the
 * transaction it was given; without one, a call runs in a transaction of its own.
 */
export type Mode = 'r' | 'rw';

// The number Dexie gave its version 1, so a database made with it still opens.
const IDB_VERSION = 10;

const done = (tx: IDBTransaction) =>
  new Promise<void>((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onabort = () => reject(tx.error ?? new Error('Transaction aborted'));
  });

const result = <T>(request: IDBRequest<T>) =>
  new Promise<T>((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });

// Internal ids keep the app's first name, "thinkal" (database, encryption labels, storage keys,
// channel, cache names): renaming them would leave existing data unreadable.
export function createDb(name = 'thinkal') {
  let connection: Promise<IDBDatabase> | null = null;
  let closed = false;

  function connect(): Promise<IDBDatabase> {
    if (closed) return Promise.reject(new Error('Database closed'));
    connection ??= new Promise<IDBDatabase>((resolve, reject) => {
      const request = indexedDB.open(name, IDB_VERSION);
      request.onupgradeneeded = () => {
        request.result.createObjectStore('meta', { keyPath: 'key' });
        request.result.createObjectStore('records', { keyPath: 'id' });
      };
      request.onsuccess = () => {
        const db = request.result;
        db.onversionchange = () => {
          db.close();
          connection = null;
        };
        resolve(db);
      };
      request.onerror = () => reject(request.error);
    }).catch((error: unknown) => {
      connection = null;
      throw error;
    });
    return connection;
  }

  async function transaction<T>(mode: Mode, stores: ('meta' | 'records')[], run: (tx: IDBTransaction) => Promise<T>): Promise<T> {
    const tx = (await connect()).transaction(stores, mode === 'rw' ? 'readwrite' : 'readonly');
    const finished = done(tx);
    try {
      const value = await run(tx);
      await finished;
      return value;
    } catch (error) {
      try {
        tx.abort();
      } catch {
        // Already finished or aborted.
      }
      await finished.catch(() => undefined);
      throw error;
    }
  }

  function table<Row>(store: 'meta' | 'records') {
    const within = <T>(mode: Mode, tx: IDBTransaction | undefined, run: (s: IDBObjectStore) => Promise<T>) =>
      tx ? run(tx.objectStore(store)) : transaction(mode, [store], (own) => run(own.objectStore(store)));
    return {
      get: (key: string, tx?: IDBTransaction) => within('r', tx, (s) => result(s.get(key) as IDBRequest<Row | undefined>)),
      toArray: (tx?: IDBTransaction) => within('r', tx, (s) => result(s.getAll() as IDBRequest<Row[]>)),
      count: (tx?: IDBTransaction) => within('r', tx, (s) => result(s.count())),
      put: (row: Row, tx?: IDBTransaction) => within('rw', tx, async (s) => void (await result(s.put(row)))),
      bulkPut: (rows: Row[], tx?: IDBTransaction) =>
        within('rw', tx, async (s) => void (await Promise.all(rows.map((row) => result(s.put(row)))))),
      delete: (key: string, tx?: IDBTransaction) => within('rw', tx, async (s) => void (await result(s.delete(key)))),
      bulkDelete: (keys: string[], tx?: IDBTransaction) =>
        within('rw', tx, async (s) => void (await Promise.all(keys.map((key) => result(s.delete(key)))))),
      clear: (tx?: IDBTransaction) => within('rw', tx, async (s) => void (await result(s.clear()))),
    };
  }

  return {
    name,
    meta: table<MetaRow>('meta'),
    records: table<StoredRecord>('records'),
    transaction,
    async open() {
      closed = false;
      await connect();
    },
    close() {
      closed = true;
      void connection?.then((db) => db.close()).catch(() => undefined);
      connection = null;
    },
  };
}

export type ThinkalDb = ReturnType<typeof createDb>;

export const recordAad = (id: string) => `thinkal:1:${id}`;
