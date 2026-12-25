// Made-up data of one or two people, as the web app stores it. Seeded, so a run repeats.
import { lib } from './load.mjs';

const { addDays } = await lib('dates');
const { SYMPTOMS, emptyData } = await lib('types');

export const today = '2026-12-22';

export function maker(start) {
  let seed = start;
  const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647);
  const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
  const pick = (list) => list[int(0, list.length - 1)];
  const maybe = (p, f) => (rnd() < p ? f() : undefined);
  const some = (list, p) => list.filter(() => rnd() < p);
  const ago = (a, b) => addDays(today, -int(a, b));
  const time = () => pick(['00:00', '06:59', '07:00', '09:00', '09:00', '12:30', '18:15', '23:00', '23:59']);
  const clean = (o) => JSON.parse(JSON.stringify(o));

  const METHODS = ['none', 'withdrawal', 'condom', 'pillCombined', 'pillPop', 'pillUnsure', 'chhaya', 'injection', 'implant',
    'ius', 'copper', 'patch', 'ring', 'sterilF', 'sterilM', 'fertilityAware', 'lam', 'other'];
  const HORMONAL = ['pillCombined', 'pillPop', 'pillUnsure', 'injection', 'implant', 'ius', 'patch', 'ring'];
  const PRODUCTS = ['pad', 'cup', 'tampon', 'cloth', 'underwear'];

  const use = (i, open) => {
    const method = pick(METHODS);
    const begin = ago(1, 400);
    return clean({
      id: `u${i}`, method, start: begin, end: open ? undefined : addDays(begin, int(0, 200)),
      kind: method === 'injection' ? maybe(0.5, () => 'antara') : undefined,
      shots: method === 'injection' ? maybe(0.7, () => [ago(0, 130)]) : undefined,
      due: method === 'injection' ? maybe(0.2, () => ago(-60, 60)) : undefined,
      replaceBy: maybe(0.4, () => ago(-90, 90)),
      birth: method === 'lam' ? maybe(0.8, () => ago(0, 300)) : undefined,
      confirmed: method.startsWith('steril') ? maybe(0.4, () => ago(0, 100)) : undefined,
      checked: maybe(0.2, () => ago(0, 100)),
      itemIds: maybe(0.5, () => some(['i0', 'i1', 'i2'], 0.5)),
    });
  };

  function profile(id) {
    const stage = pick(['cycling', 'cycling', 'cycling', 'cycling', 'firstPeriods', 'pregnant']);
    const uses = rnd() < 0.5 ? [...(rnd() < 0.3 ? [use(1, false)] : []), use(2, rnd() < 0.85)] : undefined;
    return clean({
      id, name: 'Anju', createdAt: `${ago(10, 600)}T00:00:00.000Z`, stage,
      typicalCycle: maybe(0.3, () => int(18, 45)), typicalPeriod: maybe(0.3, () => int(1, 12)),
      alwaysUseTypical: rnd() < 0.1,
      hormonal: uses ? HORMONAL.includes(uses.at(-1).method) && !uses.at(-1).end : rnd() < 0.1,
      showFertile: rnd() < 0.9, showIntimacy: rnd() < 0.5,
      products: maybe(0.8, () => clean({
        using: some(PRODUCTS, 0.4), adult: maybe(0.3, () => rnd() < 0.7),
        supply: maybe(0.5, () => clean({ pad: maybe(0.7, () => 's0'), tampon: maybe(0.6, () => 's1') })),
        cup: maybe(0.5, () => clean({ boiledOn: maybe(0.6, () => ago(0, 60)) })),
      })),
      peri: maybe(0.15, () => ({ on: rnd() < 0.85, since: '2025-01-01' })),
      bodyNotes: maybe(0.3, () => ({ mucus: rnd() < 0.7, basal: rnd() < 0.7 })),
      pregnancy: stage === 'pregnant' ? maybe(0.9, () => ({ basis: pick(['lmp', 'dueDate']), date: ago(-250, 320), startedOn: ago(0, 200) })) : undefined,
      pastPregnancies: rnd() < 0.1 ? [{ from: ago(300, 600), to: ago(0, 299) }] : [],
      dismissed: rnd() < 0.2 ? clean({ cupCard: maybe(0.8, () => pick(['never', `later:${ago(0, 300)}`])), couldPregnant: maybe(0.3, () => ago(0, 30)) }) : {},
      daily: maybe(0.3, () => ({ hidden: rnd() < 0.3, presetOffered: true })),
      relation: maybe(0.6, () => pick(['me', 'daughter', 'wife', 'mother', 'sister', 'other'])),
      birthYear: maybe(0.6, () => int(1975, 2018)), birthMonth: maybe(0.3, () => int(1, 12)),
      puberty: stage === 'firstPeriods' ? clean({ breast: maybe(0.5, () => ago(0, 1400).slice(0, 7)), discharge: maybe(0.4, () => ago(0, 500).slice(0, 7)) }) : undefined,
      contra: uses ? clean({ uses, show: true, adult: maybe(0.3, () => rnd() < 0.7), trying: maybe(0.15, () => true) }) : maybe(0.15, () => ({ uses: [], show: false, adult: rnd() < 0.5 })),
      bodySigns: maybe(0.6, () => clean({
        enabled: rnd() < 0.85, adult: maybe(0.7, () => rnd() < 0.85), told: maybe(0.3, () => pick(['yes', 'no', 'skip'])),
        track: some(['acne', 'hairGrowth', 'hairThinning', 'skinPatches'], 0.6), showWeight: rnd() < 0.6, showWaist: rnd() < 0.6,
        hideFood: false, level: 'regular',
      })),
      birthPlan: maybe(0.2, () => ['money']),
    });
  }

  const owner = () => (rnd() < 0.92 ? 'p1' : 'p2');

  return function data() {
    const d = emptyData();
    d.profiles = [profile('p1'), ...(rnd() < 0.5 ? [profile('p2')] : [])];

    const base = int(21, 40);
    const count = rnd() < 0.1 ? 0 : int(1, 12);
    let begin = ago(0, rnd() < 0.2 ? 500 : 45);
    for (let i = 0; i < count; i++) {
      const open = i === 0 && rnd() < 0.25;
      const days = rnd() < 0.1 ? int(8, 14) : int(2, 7);
      d.periods.unshift(clean({
        id: `r${i}`, profileId: owner(), start: begin, end: open ? undefined : addDays(begin, days - 1),
        bleedThrough: open && rnd() < 0.5 ? addDays(begin, int(0, 9)) : undefined,
        excludeCycle: rnd() < 0.05 ? true : undefined,
      }));
      begin = addDays(begin, -(rnd() < 0.6 ? base + int(-2, 2) : int(16, 80)));
    }

    const near = () => (rnd() < 0.5 ? ago(0, 9) : d.periods.length && rnd() < 0.5 ? addDays(pick(d.periods).start, int(0, 25)) : ago(-3, 420));
    const items = [];
    for (let i = 0; i < int(0, 5); i++) {
      const when = pick([undefined, 'daily', 'weekdays', 'interval', 'period', 'asNeeded', 'pack', 'pack']);
      items.push(clean({
        id: `i${i}`, profileId: owner(), kind: 'medicine', name: `M${i}`, times: rnd() < 0.3 ? ['21:00', '09:00'] : ['09:00'], when,
        pack: when === 'pack' ? { type: pick(['21', '28', 'continuous']), inactive: pick([undefined, 0, 2, 4, 7]) } : undefined,
        days: when === 'weekdays' ? some([0, 1, 2, 3, 4, 5, 6], 0.4) : undefined,
        every: when === 'interval' ? int(2, 5) : undefined,
        start: when === 'pack' || rnd() < 0.3 ? ago(-5, 90) : undefined,
        end: maybe(0.1, () => ago(-30, 30)),
        stock: maybe(0.6, () => int(0, 3)), archived: maybe(0.1, () => true),
      }));
    }
    d.items = [...items, ...[0, 1].map((i) => clean({ id: `s${i}`, profileId: 'p1', kind: 'supply', name: `S${i}`, times: [], stock: maybe(0.8, () => int(0, 3)) }))];

    const dates = new Set();
    for (let i = rnd() < 0.15 ? 0 : int(1, 40); i > 0; i--) dates.add(`${owner()} ${near()}`);
    d.logs = [...dates].map((key, i) => {
      const [profileId, date] = key.split(' ');
      const doses = new Map();
      for (let n = rnd() < 0.45 ? int(1, 3) : 0; n > 0 && items.length; n--) {
        const m = pick(items);
        const at = pick(m.times);
        doses.set(`${m.id} ${at}`, clean({ itemId: m.id, time: at, at: maybe(0.8, time), used: maybe(0.3, () => true), skipped: maybe(0.2, () => true) }));
      }
      return clean({
        id: `l${i}`, profileId, date,
        flow: maybe(0.35, () => pick(['none', 'spotting', 'light', 'medium', 'heavy'])),
        soaking: maybe(0.05, () => true), pain: maybe(0.35, () => int(0, 3)),
        symptoms: some(SYMPTOMS.slice(0, 6), 0.15), moods: some(['calm', 'low'], 0.2),
        custom: maybe(0.15, () => some(['Jaw ache', 'Cold feet'], 0.6)),
        sleepH: maybe(0.3, () => int(0, 24) / 2), tempC: maybe(0.15, () => int(3550, 3750) / 100),
        weightKg: maybe(0.15, () => int(400, 800) / 10), note: maybe(0.1, () => pick(['', 'note അ'])),
        mucus: maybe(0.15, () => pick(['dry', 'wet'])), basal: maybe(0.05, () => true),
        intimacy: maybe(0.15, () => pick(['protected', 'unprotected'])),
        sex: maybe(0.1, () => clean({ by: maybe(0.5, () => ['condom']), broke: maybe(0.6, () => true) })),
        ec: maybe(0.05, () => pick(['pill', 'iud'])),
        effects: maybe(0.1, () => [pick(['strings', 'cameOut', 'site', 'smellyDischarge', 'fever', 'bleedAfterSex'])]),
        doses: [...doses.values()],
      });
    });

    const kinds = ['water', 'meal', 'change', 'change', 'rest', 'exercise', 'sleep', 'care', 'custom'];
    for (let i = 0; i < int(0, 7); i++) {
      d.routines.push(clean({
        id: `o${i}`, profileId: owner(), kind: pick(kinds), repeat: rnd() < 0.5,
        show: pick(['daily', 'daily', 'period', [1, 2, 3], [0, 6]]), order: int(0, 4),
        supplyId: maybe(0.3, () => pick(['s0', 's1', 'gone'])), archived: maybe(0.1, () => true),
      }));
    }
    for (let i = 0; i < (d.routines.length ? int(0, 25) : 0); i++) {
      d.ticks.push(clean({
        id: `t${i}`, profileId: owner(), itemId: pick(d.routines).id, date: rnd() < 0.5 ? ago(0, 2) : ago(-1, 200), time: time(),
        minutes: maybe(0.4, () => int(0, 90)), product: maybe(0.6, () => pick(PRODUCTS)), out: maybe(0.2, () => true),
        used: maybe(0.3, () => true), supplyId: maybe(0.2, () => pick(['s0', 's1'])), amountMl: maybe(0.3, () => int(0, 100)),
      }));
    }

    const monday = '2026-12-21';
    for (let i = 0; i < 16; i++) {
      if (rnd() < 0.65) continue;
      d.checkins.push(clean({
        id: `c${i}`, profileId: owner(), weekStart: addDays(monday, -7 * i),
        signs: Object.fromEntries(some(['acne', 'hairGrowth', 'hairThinning', 'skinPatches'], 0.5).map((s) => [s, int(0, 3)])),
        meals: [], otherMin: maybe(0.5, () => int(0, 300)), waistCm: maybe(0.5, () => int(120, 200) / 2),
      }));
    }
    return clean(d);
  };
}
