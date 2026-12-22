import { decryptText, deriveKey, encryptText, fromBase64, PBKDF2_ITERATIONS, randomBytes, toBase64 } from './crypto';
import { newId } from './id';
import { migrate, SCHEMA_VERSION } from './migrate';
import { addDays } from './dates';
import { emptyData, MAX_PROFILES, type AppData, type ISODate, type Prefs } from './types';
import {
  validateCheckIn, validateDayLog, validateKitItem, validatePeriod, validatePlan, validatePrefs,
  validateProfile, validatePurchase, validateRoutineItem, validateRoutineTick, type Result,
  validateAshaEntry, validateAsk, validateContact, validateMovement, validateTightening, validateVisit,
} from './validate';

export const BACKUP_FORMAT = 1;
export const MAX_BACKUP_BYTES = 20 * 1024 * 1024;
export const MIN_PASSPHRASE = 10;
// The app was first called Thinkal. The encryption label stays, or older backups could not be
// opened, and both names are accepted on import.
const APP_NAMES = ['lunacare', 'thinkal'];
const AAD = 'thinkal:backup:1';

export const backupFileName = (today: ISODate) => `lunacare-${today}.json`;

export async function createBackup(
  data: AppData,
  prefs: Prefs,
  options: { passphrase?: string; exportedAt: string; iterations?: number },
): Promise<string> {
  const head = {
    app: 'lunacare', format: BACKUP_FORMAT, schema: SCHEMA_VERSION, exportedAt: options.exportedAt,
  };
  const body = { prefs, ...data };
  if (options.passphrase === undefined) {
    return JSON.stringify({ ...head, encrypted: false, data: body });
  }
  if (options.passphrase.length < MIN_PASSPHRASE) throw new Error('Passphrase too short');
  const salt = randomBytes(16);
  const iterations = options.iterations ?? PBKDF2_ITERATIONS;
  const key = await deriveKey(options.passphrase, salt, iterations);
  const sealed = await encryptText(key, JSON.stringify(body), AAD);
  return JSON.stringify({
    ...head,
    encrypted: true,
    kdf: { name: 'PBKDF2', hash: 'SHA-256', iterations, salt: toBase64(salt) },
    iv: sealed.iv,
    data: sealed.ct,
  });
}

export type BackupError =
  | 'tooLarge' | 'notJson' | 'notThinkal' | 'newer' | 'needPassphrase' | 'wrongPassphrase' | 'invalid';

export type ParsedBackup =
  | { ok: true; data: AppData; prefs: Prefs; exportedAt: string }
  | { ok: false; reason: BackupError; field?: string };

const isObject = (v: unknown): v is Record<string, unknown> =>
  typeof v === 'object' && v !== null && !Array.isArray(v);

export async function parseBackup(
  text: string,
  options: { today: ISODate; passphrase?: string },
): Promise<ParsedBackup> {
  const no = (reason: BackupError, field?: string): ParsedBackup => ({ ok: false, reason, field });
  if (text.length > MAX_BACKUP_BYTES || new TextEncoder().encode(text).length > MAX_BACKUP_BYTES) {
    return no('tooLarge');
  }
  let file: unknown;
  try {
    file = JSON.parse(text);
  } catch {
    return no('notJson');
  }
  if (!isObject(file) || !APP_NAMES.includes(file.app as string)) return no('notThinkal');
  const { format, schema } = file;
  if (typeof format !== 'number' || typeof schema !== 'number' || format < 1 || schema < 1) {
    return no('invalid', 'format');
  }
  if (format > BACKUP_FORMAT || schema > SCHEMA_VERSION) return no('newer');

  let body: unknown = file.data;
  if (file.encrypted === true) {
    if (!options.passphrase) return no('needPassphrase');
    const { kdf, iv } = file;
    // The cap stops a crafted file from freezing the phone.
    if (
      !isObject(kdf) || typeof kdf.salt !== 'string' || typeof iv !== 'string' ||
      typeof file.data !== 'string' || !Number.isInteger(kdf.iterations) ||
      (kdf.iterations as number) < 1 || (kdf.iterations as number) > 5_000_000
    ) {
      return no('invalid', 'kdf');
    }
    try {
      const key = await deriveKey(options.passphrase, fromBase64(kdf.salt), kdf.iterations as number);
      body = JSON.parse(await decryptText(key, { iv, ct: file.data }, AAD));
    } catch {
      return no('wrongPassphrase');
    }
  } else if (file.encrypted !== false) return no('invalid', 'encrypted');

  if (!isObject(body)) return no('invalid', 'data');

  // A backup made east of here on the same day may be dated "tomorrow".
  const latest = addDays(options.today, 1);
  const data = emptyData();
  const sections = {
    profiles: validateProfile,
    periods: validatePeriod,
    logs: validateDayLog,
    items: validateKitItem,
    purchases: validatePurchase,
    plans: validatePlan,
    checkins: validateCheckIn,
    routines: validateRoutineItem,
    ticks: validateRoutineTick,
    movements: validateMovement,
    tightenings: validateTightening,
    contacts: validateContact,
    visits: validateVisit,
    ashaLog: validateAshaEntry,
    asks: validateAsk,
  } satisfies Record<keyof AppData, (v: unknown, t: ISODate, p: string) => Result<{ id: string }>>;

  const ids = new Set<string>();
  const logDays = new Set<string>();
  const weeks = new Set<string>();
  // Added after the first builds: a file without them is still a whole backup.
  const later: (keyof AppData)[] = [
    'checkins', 'routines', 'ticks', 'movements', 'tightenings', 'contacts', 'visits', 'ashaLog', 'asks',
  ];
  for (const name of Object.keys(sections) as (keyof AppData)[]) {
    const rows = body[name] === undefined && later.includes(name) ? [] : body[name];
    if (!Array.isArray(rows)) return no('invalid', name);
    for (let i = 0; i < rows.length; i++) {
      const at = `${name}[${i}]`;
      const result = sections[name](rows[i], latest, at);
      if (!result.ok) return no('invalid', result.field);
      const row = result.value as { id: string; profileId?: string; date?: string; weekStart?: string };
      if (ids.has(row.id)) return no('invalid', `${at}.id`);
      ids.add(row.id);
      if (row.profileId !== undefined && !data.profiles.some((p) => p.id === row.profileId)) {
        return no('invalid', `${at}.profileId`);
      }
      if (name === 'logs') {
        const day = `${row.profileId} ${row.date}`;
        if (logDays.has(day)) return no('invalid', `${at}.date`);
        logDays.add(day);
      }
      if (name === 'checkins') {
        const week = `${row.profileId} ${row.weekStart}`;
        if (weeks.has(week)) return no('invalid', `${at}.weekStart`);
        weeks.add(week);
      }
      (data[name] as unknown[]).push(row);
    }
  }
  if (data.profiles.length > MAX_PROFILES) return no('invalid', 'profiles');
  // A link to a record that is not in the file is dropped, not an error.
  const plans = new Set(data.plans.map((p) => p.id));
  const contacts = new Set(data.contacts.map((c) => c.id));
  for (const row of [...data.visits, ...data.ashaLog]) {
    if (row.planId !== undefined && !plans.has(row.planId)) delete row.planId;
  }
  for (const row of data.ashaLog) {
    if (row.contactId !== undefined && !contacts.has(row.contactId)) delete row.contactId;
  }

  const prefs = validatePrefs(body.prefs, latest, 'prefs');
  if (!prefs.ok) return no('invalid', prefs.field);

  return {
    ok: true,
    data: migrate(data, schema),
    prefs: prefs.value,
    exportedAt: typeof file.exportedAt === 'string' ? file.exportedAt : '',
  };
}

export const backupCounts = (data: AppData) => ({
  profiles: data.profiles.length,
  periods: data.periods.length,
  logs: data.logs.length,
  items: data.items.length,
  purchases: data.purchases.length,
  plans: data.plans.length,
  checkins: data.checkins.length,
  routines: data.routines.length,
  ticks: data.ticks.length,
  movements: data.movements.length,
  tightenings: data.tightenings.length,
  contacts: data.contacts.length,
  visits: data.visits.length,
  ashaLog: data.ashaLog.length,
  asks: data.asks.length,
});

/** "Add as new profiles": every id is renewed. Returns null past the 4-profile limit. */
export function addAsNewProfiles(current: AppData, incoming: AppData): AppData | null {
  if (current.profiles.length + incoming.profiles.length > MAX_PROFILES) return null;
  const stocked = new Set(incoming.items.map((i) => i.id));
  const has = (id?: string) => id !== undefined && stocked.has(id);
  const ids = new Map<string, string>();
  const renew = (old: string) => {
    let next = ids.get(old);
    if (!next) ids.set(old, (next = newId()));
    return next;
  };
  const owned = <T extends { id: string; profileId: string }>(rows: T[]) =>
    rows.map((r) => ({ ...r, id: renew(r.id), profileId: renew(r.profileId) }));

  return {
    profiles: [...current.profiles, ...incoming.profiles.map((p) => {
      const supply = p.products?.supply;
      // A link to stock that is not in the file is dropped.
      const linked = supply && Object.fromEntries(Object.entries(supply).filter(([, v]) => has(v)).map(([k, v]) => [k, renew(v)]));
      return { ...p, id: renew(p.id), ...(p.products ? { products: { ...p.products, supply: linked } } : {}) };
    })],
    periods: [...current.periods, ...owned(incoming.periods)],
    logs: [
      ...current.logs,
      ...owned(incoming.logs).map((l) => ({
        ...l,
        doses: l.doses.map((d) => ({ ...d, itemId: renew(d.itemId) })),
      })),
    ],
    items: [...current.items, ...owned(incoming.items)],
    purchases: [...current.purchases, ...owned(incoming.purchases)],
    plans: [...current.plans, ...owned(incoming.plans)],
    checkins: [...current.checkins, ...owned(incoming.checkins)],
    routines: [
      ...current.routines,
      ...owned(incoming.routines).map((r) =>
        r.supplyId ? { ...r, supplyId: renew(r.supplyId) } : r,
      ),
    ],
    ticks: [
      ...current.ticks,
      ...owned(incoming.ticks).map(({ supplyId, ...t }) => ({ ...t, itemId: renew(t.itemId), ...(has(supplyId) ? { supplyId: renew(supplyId!) } : {}) })),
    ],
    movements: [...current.movements, ...owned(incoming.movements)],
    tightenings: [...current.tightenings, ...owned(incoming.tightenings)],
    contacts: [...current.contacts, ...owned(incoming.contacts)],
    visits: [
      ...current.visits,
      ...owned(incoming.visits).map((v) => (v.planId ? { ...v, planId: renew(v.planId) } : v)),
    ],
    ashaLog: [
      ...current.ashaLog,
      ...owned(incoming.ashaLog).map((a) => ({
        ...a,
        ...(a.planId ? { planId: renew(a.planId) } : {}),
        ...(a.contactId ? { contactId: renew(a.contactId) } : {}),
      })),
    ],
    asks: [...current.asks, ...owned(incoming.asks)],
  };
}
