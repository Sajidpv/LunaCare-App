import { addDays, diffDays, isISODate, weekday } from './dates';
import {
  ASHA_TYPES, CONTACT_ROLES, FLOWS, MEAL_HABITS, MEALS, MOODS, READY, RELATIONS, ROUTINE_KINDS, SIGNS, SYMPTOMS,
  type AshaEntry, type AskItem, type Contact, type MovementNote, type TighteningRun, type Visit,
  EFFECTS, KINDS_OF_METHOD, METHODS, type Contra, type MethodUse, MUCUS, PRODUCTS, upgradeProfile, type ProductId, type Products, type CheckIn, type DayLog, type ISODate, type KitItem, type Period, type Plan, type Prefs,
  type Profile, type Purchase, type RoutineItem, type RoutineTick,
} from './types';

import { LIMITS, MIN_DATE, REMIND } from './limits';

export type Result<T> = { ok: true; value: T } | { ok: false; field: string };

class Invalid extends Error {
  constructor(public field: string) {
    super(field);
  }
}

type Obj = Record<string, unknown>;
type Check<T> = (value: unknown, field: string) => T;

const fail = (field: string): never => {
  throw new Invalid(field);
};

const object: Check<Obj> = (v, f) =>
  typeof v === 'object' && v !== null && !Array.isArray(v) ? (v as Obj) : fail(f);

/** Reads own properties only, so inherited or `__proto__` keys are never picked up. */
const get = (o: Obj, key: string): unknown => (Object.hasOwn(o, key) ? o[key] : undefined);

const text = (max: number, min = 0): Check<string> => (v, f) =>
  typeof v === 'string' && v.length <= max && v.trim().length >= min ? v : fail(f);
const id = text(64, 1);
const num = (min: number, max: number, integer = false): Check<number> => (v, f) =>
  typeof v === 'number' && Number.isFinite(v) && v >= min && v <= max && (!integer || Number.isInteger(v))
    ? v
    : fail(f);
const bool: Check<boolean> = (v, f) => (typeof v === 'boolean' ? v : fail(f));
const oneOf = <T>(options: readonly T[]): Check<T> => (v, f) =>
  options.includes(v as T) ? (v as T) : fail(f);
const list = <T>(item: Check<T>, max: number): Check<T[]> => (v, f) =>
  Array.isArray(v) && v.length <= max ? v.map((x, i) => item(x, `${f}[${i}]`)) : fail(f);
const date = (max: ISODate): Check<ISODate> => (v, f) =>
  isISODate(v) && v >= MIN_DATE && v <= max ? v : fail(f);
const timestamp: Check<string> = (v, f) =>
  typeof v === 'string' && v.length <= 40 && !Number.isNaN(Date.parse(v)) ? v : fail(f);
const time: Check<string> = (v, f) =>
  typeof v === 'string' && /^([01]\d|2[0-3]):[0-5]\d$/.test(v) ? v : fail(f);

function reader(o: Obj, path: string) {
  const at = (key: string) => (path ? `${path}.${key}` : key);
  return {
    req: <T>(key: string, check: Check<T>): T => check(get(o, key), at(key)),
    opt: <T>(key: string, check: Check<T>): T | undefined =>
      get(o, key) === undefined ? undefined : check(get(o, key), at(key)),
  };
}

/** Drops keys whose value is undefined. */
const compact = <T extends object>(o: T): T =>
  Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined)) as T;

function wrap<T>(build: (value: unknown, today: ISODate, path: string) => T) {
  return (value: unknown, today: ISODate, path = ''): Result<T> => {
    try {
      return { ok: true, value: build(value, today, path) };
    } catch (e) {
      if (e instanceof Invalid) return { ok: false, field: e.field };
      throw e;
    }
  };
}

const stringMap: Check<Record<string, string>> = (v, f) => {
  const entries = Object.entries(object(v, f)).filter(
    ([k]) => !['__proto__', 'constructor', 'prototype'].includes(k),
  );
  if (entries.length > 200) fail(f);
  return Object.fromEntries(entries.map(([k, x]) => [k, text(2000)(x, `${f}.${k}`)]));
};

const products = (today: ISODate): Check<Products> => (v, f) => {
  const p = reader(object(v, f), f);
  const using = p.req('using', list(oneOf(PRODUCTS), PRODUCTS.length));
  if (new Set(using).size !== using.length) fail(`${f}.using`);
  const replaceOn = date(`${Number(today.slice(0, 4)) + 15}${today.slice(4)}`);
  return compact<Products>({
    using,
    adult: p.opt('adult', bool),
    remindH: p.opt('remindH', (x, at) => {
      const h = reader(object(x, at), at);
      return compact(Object.fromEntries(PRODUCTS.map((k) => [k, h.opt(k, num(REMIND[k].min, REMIND[k].max, true))])) as Partial<Record<ProductId, number>>);
    }),
    supply: p.opt('supply', (x, at) => {
      const s = reader(object(x, at), at);
      return compact({ pad: s.opt('pad', id), tampon: s.opt('tampon', id) });
    }),
    cup: p.opt('cup', (x, at) => {
      const c = reader(object(x, at), at);
      return compact({ startedOn: c.opt('startedOn', date(today)), boiledOn: c.opt('boiledOn', date(today)), replaceOn: c.opt('replaceOn', replaceOn), askAmount: c.opt('askAmount', bool) });
    }),
    washable: p.opt('washable', (x, at) => {
      const w = reader(object(x, at), at);
      const one: Check<{ replaceOn?: ISODate }> = (y, g) => compact({ replaceOn: reader(object(y, g), g).opt('replaceOn', replaceOn) });
      return compact({ cloth: w.opt('cloth', one), underwear: w.opt('underwear', one) });
    }),
  });
};

const contra = (today: ISODate): Check<Contra> => (v, f) => {
  const c = reader(object(v, f), f);
  const ahead = date(`${Number(today.slice(0, 4)) + 15}-12-31`);
  const past = date(today);
  const uses = c.req('uses', list<MethodUse>((x, at) => {
    const u = reader(object(x, at), at);
    const method = u.req('method', oneOf(METHODS));
    const kinds: readonly NonNullable<MethodUse['kind']>[] = method === 'injection' || method === 'copper' ? KINDS_OF_METHOD[method] : [];
    const use = compact<MethodUse>({
      id: u.req('id', id), method, start: u.req('start', past), end: u.opt('end', past), kind: u.opt('kind', oneOf(kinds)),
      shots: u.opt('shots', list(past, 80)), due: u.opt('due', ahead), replaceBy: u.opt('replaceBy', ahead),
      afterBirth: u.opt('afterBirth', bool), birth: u.opt('birth', past), confirmed: u.opt('confirmed', past),
      checked: u.opt('checked', past), strings: u.opt('strings', bool), itemIds: u.opt('itemIds', list(id, 10)),
    });
    if (use.end !== undefined && use.end < use.start) fail(`${at}.end`);
    if (use.shots?.some((s, i) => i > 0 && s < use.shots![i - 1])) fail(`${at}.shots`);
    return use;
  }, 30));
  if (uses.filter((u) => !u.end).length > 1) fail(`${f}.uses`);
  return compact<Contra>({ uses, show: c.req('show', bool), adult: c.opt('adult', bool), trying: c.opt('trying', bool), onCalendar: c.opt('onCalendar', bool) });
};

export const validateProfile = wrap<Profile>((v, today, path) => {
  const r = reader(object(v, path), path);
  return upgradeProfile(compact<Profile>({
    id: r.req('id', id),
    name: r.req('name', text(LIMITS.name, 1)),
    createdAt: r.req('createdAt', timestamp),
    stage: r.req('stage', oneOf(['cycling', 'firstPeriods', 'pregnant'] as const)),
    typicalCycle: r.opt('typicalCycle', num(15, 90, true)),
    typicalPeriod: r.opt('typicalPeriod', num(1, 14, true)),
    alwaysUseTypical: r.req('alwaysUseTypical', bool),
    hormonal: r.req('hormonal', bool),
    showFertile: r.req('showFertile', bool),
    showIntimacy: r.req('showIntimacy', bool),
    // Read so that older backups keep what she uses.
    ...(r.opt('product', oneOf(['pad', 'cup', 'both', 'other'] as const)) !== undefined ? { product: get(v as Obj, 'product') } : {}),
    products: r.opt('products', products(today)),
    peri: r.opt('peri', (x, f) => {
      const p = reader(object(x, f), f);
      return compact({ on: p.req('on', bool), since: p.req('since', date(today)), confirmedGap: p.opt('confirmedGap', date(today)) });
    }),
    bodyNotes: r.opt('bodyNotes', (x, f) => {
      const b = reader(object(x, f), f);
      return { mucus: b.req('mucus', bool), basal: b.req('basal', bool) };
    }),
    customSymptoms: r.opt('customSymptoms', list(text(LIMITS.name, 1), 20)),
    birthDay: r.opt('birthDay', num(1, 31, true)),
    pregnancy: r.opt('pregnancy', (x, f) => {
      const p = reader(object(x, f), f);
      const basis = p.req('basis', oneOf(['lmp', 'dueDate'] as const));
      return {
        basis,
        date: p.req('date', date(basis === 'dueDate' ? addDays(today, 280) : today)),
        startedOn: p.req('startedOn', date(today)),
      };
    }),
    pastPregnancies: r.req(
      'pastPregnancies',
      list((x, f) => {
        const p = reader(object(x, f), f);
        const from = p.req('from', date(today));
        const to = p.req('to', date(today));
        return to >= from ? { from, to } : fail(`${f}.to`);
      }, 50),
    ),
    dismissed: r.req('dismissed', stringMap),
    bodySigns: r.opt('bodySigns', (x, f) => {
      const b = reader(object(x, f), f);
      return compact<NonNullable<Profile['bodySigns']>>({
        enabled: b.req('enabled', bool),
        adult: b.opt('adult', bool),
        told: b.opt('told', oneOf(['yes', 'no', 'skip'] as const)),
        track: b.req('track', list(oneOf(SIGNS), SIGNS.length)),
        showWeight: b.req('showWeight', bool),
        showWaist: b.req('showWaist', bool),
        hideFood: b.req('hideFood', bool),
        level: b.req('level', oneOf(['beginner', 'regular'] as const)),
      });
    }),
    daily: r.opt('daily', (x, f) => {
      const d = reader(object(x, f), f);
      return { hidden: d.req('hidden', bool), presetOffered: d.req('presetOffered', bool) };
    }),
    relation: r.opt('relation', oneOf(RELATIONS)),
    birthYear: r.opt('birthYear', num(1900, Number(today.slice(0, 4)), true)),
    birthMonth: r.opt('birthMonth', num(1, 12, true)),
    puberty: r.opt('puberty', (x, f) => {
      const p = reader(object(x, f), f);
      const month: Check<string> = (v, at) =>
        typeof v === 'string' && /^(19|20)\d\d-(0[1-9]|1[0-2])$/.test(v) && v <= today.slice(0, 7) ? v : fail(at);
      return compact<NonNullable<Profile['puberty']>>({
        breast: p.opt('breast', month),
        discharge: p.opt('discharge', month),
        hair: p.opt('hair', bool),
        spurt: p.opt('spurt', bool),
        motherAge: p.opt('motherAge', num(7, 20, true)),
        ready: p.opt('ready', list(oneOf(READY), READY.length)),
      });
    }),
    pregView: r.opt('pregView', (x, f) => {
      const p = reader(object(x, f), f);
      return { baby: p.req('baby', bool), sizes: p.req('sizes', bool), food: p.req('food', bool), week: p.req('week', bool) };
    }),
    birthPlan: r.opt('birthPlan', list(text(20, 1), 20)),
    contra: r.opt('contra', contra(today)),
  }));
});

export const validatePeriod = wrap<Period>((v, today, path) => {
  const r = reader(object(v, path), path);
  const period = compact<Period>({
    id: r.req('id', id),
    profileId: r.req('profileId', id),
    start: r.req('start', date(today)),
    end: r.opt('end', date(today)),
    bleedThrough: r.opt('bleedThrough', date(today)),
    excludeCycle: r.opt('excludeCycle', bool),
  });
  const bad = (d?: ISODate) =>
    d !== undefined && (d < period.start || diffDays(d, period.start) >= 30);
  if (bad(period.end)) fail(path ? `${path}.end` : 'end');
  if (period.bleedThrough !== undefined && period.bleedThrough < period.start) {
    fail(path ? `${path}.bleedThrough` : 'bleedThrough');
  }
  return period;
});

export const validateDayLog = wrap<DayLog>((v, today, path) => {
  const r = reader(object(v, path), path);
  return compact<DayLog>({
    id: r.req('id', id),
    profileId: r.req('profileId', id),
    date: r.req('date', date(today)),
    flow: r.opt('flow', oneOf(FLOWS)),
    soaking: r.opt('soaking', bool),
    pain: r.opt('pain', oneOf([0, 1, 2, 3] as const)),
    symptoms: r.req('symptoms', list(oneOf(SYMPTOMS), SYMPTOMS.length)),
    moods: r.req('moods', list(oneOf(MOODS), MOODS.length)),
    sleepH: r.opt('sleepH', num(...LIMITS.sleepH)),
    tempC: r.opt('tempC', num(...LIMITS.tempC)),
    weightKg: r.opt('weightKg', num(...LIMITS.weightKg)),
    intimacy: r.opt('intimacy', oneOf(['protected', 'unprotected'] as const)),
    leave: r.opt('leave', oneOf(['half', 'full'] as const)),
    sex: r.opt('sex', (x, f) => {
      const s = reader(object(x, f), f);
      return compact({ by: s.opt('by', list(oneOf(['condom', 'method'] as const), 2)), broke: s.opt('broke', bool) });
    }),
    ec: r.opt('ec', oneOf(['pill', 'iud'] as const)),
    effects: r.opt('effects', list(oneOf(EFFECTS), EFFECTS.length)),
    note: r.opt('note', text(LIMITS.note)),
    energy: r.opt('energy', oneOf([1, 2, 3] as const)),
    custom: r.opt('custom', list(text(LIMITS.name, 1), 20)),
    mucus: r.opt('mucus', oneOf(MUCUS)),
    basal: r.opt('basal', bool),
    doses: r.req(
      'doses',
      list((x, f) => {
        const d = reader(object(x, f), f);
        return compact<DayLog['doses'][number]>({
          itemId: d.req('itemId', id),
          time: d.req('time', time),
          at: d.opt('at', time),
          used: d.opt('used', bool),
          skipped: d.opt('skipped', bool),
        });
      }, 100),
    ),
  });
});

export const validateKitItem = wrap<KitItem>((v, today, path) => {
  const r = reader(object(v, path), path);
  const item = compact<KitItem>({
    id: r.req('id', id),
    profileId: r.req('profileId', id),
    kind: r.req('kind', oneOf(['medicine', 'supply'] as const)),
    name: r.req('name', text(LIMITS.name, 1)),
    dose: r.opt('dose', text(LIMITS.name)),
    times: r.req('times', list(time, 12)),
    when: r.opt('when', oneOf(['daily', 'period', 'weekdays', 'interval', 'asNeeded', 'pack'] as const)),
    pack: r.opt('pack', (x, f) => {
      const p = reader(object(x, f), f);
      return compact({ type: p.req('type', oneOf(['21', '28', 'continuous'] as const)), inactive: p.opt('inactive', oneOf([0, 2, 4, 7] as const)) });
    }),
    days: r.opt('days', list(num(0, 6, true), 7)),
    every: r.opt('every', num(2, 90, true)),
    start: r.opt('start', date(`${Number(today.slice(0, 4)) + 5}-12-31`)),
    end: r.opt('end', date(`${Number(today.slice(0, 4)) + 5}-12-31`)),
    food: r.opt('food', oneOf(['before', 'after'] as const)),
    for: r.opt('for', oneOf(['pregnancy', 'pcos', 'period', 'other', 'contraception'] as const)),
    forText: r.opt('forText', text(LIMITS.name, 1)),
    prescriber: r.opt('prescriber', text(LIMITS.place, 1)),
    stock: r.opt('stock', num(0, 100_000, true)),
    lowAt: r.opt('lowAt', num(0, 100_000, true)),
    archived: r.opt('archived', bool),
  });
  if (item.when === 'pack' && !item.pack) fail(path ? `${path}.pack` : 'pack');
  if (item.when === 'pack' && !item.start) fail(path ? `${path}.start` : 'start');
  return item;
});

export const validatePurchase = wrap<Purchase>((v, today, path) => {
  const r = reader(object(v, path), path);
  return {
    id: r.req('id', id),
    profileId: r.req('profileId', id),
    date: r.req('date', date(today)),
    label: r.req('label', text(LIMITS.name, 1)),
    paise: r.req('paise', num(0, 1_000_000_000, true)),
  };
});

export const validatePlan = wrap<Plan>((v, today, path) => {
  const r = reader(object(v, path), path);
  const max = `${Number(today.slice(0, 4)) + 5}-12-31`;
  const plan = compact<Plan>({
    id: r.req('id', id),
    profileId: r.req('profileId', id),
    title: r.req('title', text(LIMITS.name, 1)),
    start: r.req('start', date(max)),
    end: r.req('end', date(max)),
    kind: r.req('kind', oneOf(['plan', 'appointment'] as const)),
    family: r.opt('family', bool),
    slot: r.opt('slot', oneOf(['v1', 'v2', 'v3', 'v4', 'scan', 'sugar'] as const)),
    done: r.opt('done', bool),
  });
  if (plan.end < plan.start) fail(path ? `${path}.end` : 'end');
  return plan;
});

export const validatePrefs = wrap<Prefs>((v, _today, path) => {
  const r = reader(object(v, path), path);
  return compact<Prefs>({
    lang: r.req('lang', oneOf(['en', 'ml'] as const)),
    theme: r.req('theme', oneOf(['system', 'light', 'dark'] as const)),
    discreet: r.req('discreet', bool),
    weekStart: r.req('weekStart', oneOf([0, 1] as const)),
    tempUnit: r.req('tempUnit', oneOf(['C', 'F'] as const)),
    autoLockMin: r.req('autoLockMin', oneOf([0, 1, 5] as const)),
    activeProfileId: r.opt('activeProfileId', id),
    lastBackupAt: r.opt('lastBackupAt', timestamp),
    checkInAuto: r.opt('checkInAuto', bool),
    onboarded: r.req('onboarded', bool),
  });
});

const level = oneOf([0, 1, 2] as const);

export const validateCheckIn = wrap<CheckIn>((v, today, path) => {
  const r = reader(object(v, path), path);
  const checkIn = compact<CheckIn>({
    id: r.req('id', id),
    profileId: r.req('profileId', id),
    weekStart: r.req('weekStart', date(today)),
    signs: r.req('signs', (x, f) => {
      const s = reader(object(x, f), f);
      return compact(Object.fromEntries(SIGNS.map((k) => [k, s.opt(k, level)])) as CheckIn['signs']);
    }),
    sleepy: r.opt('sleepy', level),
    meals: r.req('meals', list(oneOf(MEAL_HABITS), MEAL_HABITS.length)),
    otherMin: r.opt('otherMin', num(...LIMITS.otherMin, true)),
    strengthDays: r.opt('strengthDays', num(0, 7, true)),
    waistCm: r.opt('waistCm', num(...LIMITS.waistCm)),
  });
  if (weekday(checkIn.weekStart) !== 1) fail(path ? `${path}.weekStart` : 'weekStart');
  return checkIn;
});

export const validateRoutineItem = wrap<RoutineItem>((v, _today, path) => {
  const r = reader(object(v, path), path);
  return compact<RoutineItem>({
    id: r.req('id', id),
    profileId: r.req('profileId', id),
    kind: r.req('kind', oneOf(ROUTINE_KINDS)),
    name: r.opt('name', text(LIMITS.name, 1)),
    repeat: r.req('repeat', bool),
    show: r.req('show', (x, f) =>
      Array.isArray(x) ? list(num(0, 6, true), 7)(x, f) : oneOf(['daily', 'period'] as const)(x, f),
    ),
    order: r.req('order', num(0, 10_000, true)),
    supplyId: r.opt('supplyId', id),
    archived: r.opt('archived', bool),
  });
});

export const validateRoutineTick = wrap<RoutineTick>((v, today, path) => {
  const r = reader(object(v, path), path);
  return compact<RoutineTick>({
    id: r.req('id', id),
    profileId: r.req('profileId', id),
    itemId: r.req('itemId', id),
    date: r.req('date', date(today)),
    time: r.req('time', time),
    minutes: r.opt('minutes', num(...LIMITS.tickMinutes, true)),
    meal: r.opt('meal', oneOf(MEALS)),
    note: r.opt('note', text(LIMITS.tickNote)),
    used: r.opt('used', bool),
    product: r.opt('product', oneOf(PRODUCTS)),
    supplyId: r.opt('supplyId', id),
    out: r.opt('out', bool),
    amountMl: r.opt('amountMl', num(0, 100, true)),
  });
});

const owned = (r: ReturnType<typeof reader>) => ({ id: r.req('id', id), profileId: r.req('profileId', id) });
const long = text(LIMITS.note);

export const validateMovement = wrap<MovementNote>((v, today, path) => {
  const r = reader(object(v, path), path);
  return compact<MovementNote>({
    ...owned(r),
    date: r.req('date', date(today)),
    time: r.req('time', time),
    minutes: r.req('minutes', num(...LIMITS.tickMinutes, true)),
    taps: r.req('taps', num(...LIMITS.taps, true)),
    note: r.opt('note', text(LIMITS.tickNote)),
  });
});

export const validateTightening = wrap<TighteningRun>((v, today, path) => {
  const r = reader(object(v, path), path);
  const at = num(0, 8.64e15, true);
  let previous = 0;
  return compact<TighteningRun>({
    ...owned(r),
    date: r.req('date', date(today)),
    rows: r.req('rows', list((x, f) => {
      const row = reader(object(x, f), f);
      const s = row.req('s', at);
      const e = row.opt('e', at);
      if (s < previous) fail(`${f}.s`);
      if (e !== undefined && e < s) fail(`${f}.e`);
      previous = s;
      return compact({ s, e });
    }, LIMITS.rows)),
    alert: r.opt('alert', oneOf(['long', 'six', 'five'] as const)),
  });
});

export const validateContact = wrap<Contact>((v, _today, path) => {
  const r = reader(object(v, path), path);
  return compact<Contact>({
    ...owned(r),
    name: r.req('name', text(LIMITS.place, 1)),
    phone: r.opt('phone', (x, f) => (typeof x === 'string' && /^[+0-9 ()-]{3,20}$/.test(x) ? x : fail(f))),
    place: r.opt('place', text(LIMITS.place)),
    note: r.opt('note', long),
    role: r.req('role', oneOf(CONTACT_ROLES)),
  });
});

export const validateVisit = wrap<Visit>((v, today, path) => {
  const r = reader(object(v, path), path);
  return compact<Visit>({
    ...owned(r),
    date: r.req('date', date(today)),
    doctor: r.opt('doctor', text(LIMITS.place)),
    place: r.opt('place', text(LIMITS.place)),
    reason: r.opt('reason', text(LIMITS.reason)),
    said: r.opt('said', long),
    tests: r.req('tests', list((x, f) => {
      const t = reader(object(x, f), f);
      return compact({
        name: t.req('name', text(LIMITS.tickNote, 1)),
        done: t.req('done', bool),
        note: t.opt('note', text(LIMITS.tickNote)),
      });
    }, LIMITS.tests)),
    planId: r.opt('planId', id),
  });
});

export const validateAshaEntry = wrap<AshaEntry>((v, today, path) => {
  const r = reader(object(v, path), path);
  return compact<AshaEntry>({
    ...owned(r),
    date: r.req('date', date(today)),
    contactId: r.opt('contactId', id),
    type: r.req('type', oneOf(ASHA_TYPES)),
    told: r.opt('told', long),
    advised: r.opt('advised', long),
    informed: r.opt('informed', bool),
    planId: r.opt('planId', id),
  });
});

export const validateAsk = wrap<AskItem>((v, _today, path) => {
  const r = reader(object(v, path), path);
  return {
    ...owned(r),
    list: r.req('list', oneOf(['doctor', 'asha'] as const)),
    text: r.req('text', text(LIMITS.tickNote, 1)),
    done: r.req('done', bool),
    order: r.req('order', num(0, 10_000, true)),
  };
});
