// What the web app's own rules answer for many made-up histories; fixture_test.dart compares.
//   node --experimental-strip-types test/domain/d1/gen_fixture.mjs
import { writeFileSync } from 'node:fs';
import { register } from 'node:module';

register('data:text/javascript,' + encodeURIComponent(`
export async function resolve(spec, ctx, next) {
  if ((spec.startsWith('.') || spec.startsWith('file:')) && !/\\.(ts|mjs|js|json)$/.test(spec)) return next(spec + '.ts', ctx);
  return next(spec, ctx);
}`));

const lib = '/home/claude/period-app/src/lib';
const load = (f) => import(`${lib}/${f}.ts`);
const method = await load('cycle/method');
const { estimate, forecast, usableLengths, periodLength } = await load('cycle/estimate');
const { clash } = await load('cycle/clash');
const { chance } = await load('cycle/chance');
const { status } = await load('cycle/status');
const { flags } = await load('cycle/flags');
const { longGap, yearWithout, bleedingDays } = await load('cycle/gap');
const { symptomPatterns } = await load('cycle/patterns');
const { planSave } = await load('cycle/periods');
const { pregnancyProgress, stopPregnancy } = await load('cycle/pregnancy');
const { health, checkedRules } = await load('health');
const { outlook, couldStart } = await load('firstPeriod');
const { addDays, addMonths } = await load('dates');

let seed = 20261223;
const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647);
const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
const pick = (list) => list[int(0, list.length - 1)];
const maybe = (p, f) => (rnd() < p ? f() : undefined);
const clean = (o) => JSON.parse(JSON.stringify(o));
const today = '2026-12-22';
const ago = (a, b) => addDays(today, -int(a, b));

const METHODS = ['none', 'withdrawal', 'condom', 'pillCombined', 'pillPop', 'pillUnsure', 'chhaya', 'injection', 'implant',
  'ius', 'copper', 'patch', 'ring', 'sterilF', 'sterilM', 'fertilityAware', 'lam', 'other'];
const HORMONAL = method.HORMONAL;

function use(i, open) {
  const m = pick(METHODS);
  const start = ago(1, 500);
  return clean({
    id: `u${i}`, method: m, start,
    end: open ? undefined : addDays(start, int(0, 200)),
    kind: m === 'injection' ? maybe(0.5, () => 'antara') : undefined,
    shots: m === 'injection' ? maybe(0.7, () => [ago(0, 200)]) : undefined,
    due: m === 'injection' ? maybe(0.2, () => ago(-60, 60)) : undefined,
    replaceBy: maybe(0.3, () => ago(-200, 200)),
    birth: m === 'lam' ? maybe(0.8, () => ago(0, 300)) : undefined,
    confirmed: m.startsWith('steril') ? maybe(0.5, () => ago(0, 100)) : undefined,
    checked: m === 'lam' ? maybe(0.1, () => ago(0, 100)) : undefined,
    itemIds: maybe(0.3, () => ['pk']),
  });
}

function profile() {
  const stage = pick(['cycling', 'cycling', 'cycling', 'cycling', 'firstPeriods', 'pregnant']);
  const uses = rnd() < 0.45 ? [...(rnd() < 0.3 ? [use(1, false)] : []), use(2, rnd() < 0.8)] : undefined;
  return clean({
    id: 'p1', name: 'Anju', createdAt: `${ago(10, 600)}T00:00:00.000Z`, stage,
    typicalCycle: maybe(0.3, () => int(18, 45)), typicalPeriod: maybe(0.3, () => int(1, 12)),
    alwaysUseTypical: rnd() < 0.15,
    hormonal: uses ? HORMONAL.includes(uses.at(-1).method) && !uses.at(-1).end : rnd() < 0.08,
    showFertile: rnd() < 0.9, showIntimacy: false,
    peri: maybe(0.15, () => clean({ on: rnd() < 0.85, since: '2025-01-01', confirmedGap: maybe(0.3, () => ago(0, 100)) })),
    pregnancy: stage === 'pregnant' ? maybe(0.9, () => ({ basis: pick(['lmp', 'dueDate']), date: ago(-280, 320), startedOn: ago(0, 200) })) : undefined,
    pastPregnancies: rnd() < 0.1 ? [{ from: ago(400, 600), to: ago(100, 399) }] : [],
    dismissed: rnd() < 0.15 ? { couldPregnant: ago(0, 30) } : {},
    birthYear: maybe(0.4, () => int(1975, 2018)), birthMonth: maybe(0.3, () => int(1, 12)),
    puberty: stage === 'firstPeriods' ? clean({
      breast: maybe(0.5, () => ago(0, 1400).slice(0, 7)), discharge: maybe(0.4, () => ago(0, 500).slice(0, 7)),
      hair: maybe(0.3, () => rnd() < 0.7), spurt: maybe(0.3, () => rnd() < 0.7), motherAge: maybe(0.2, () => int(9, 17)),
    }) : undefined,
    contra: uses ? { uses, show: true } : undefined,
  });
}

function periodsFor() {
  const style = pick(['steady', 'wild', 'wild', 'few', 'none', 'long']);
  if (style === 'none') return [];
  const count = style === 'few' ? int(1, 2) : int(2, 11);
  const base = int(22, 40);
  let start = ago(0, style === 'long' ? 900 : 130);
  const list = [];
  for (let i = 0; i < count; i++) {
    const open = i === 0 && rnd() < 0.2;
    const days = rnd() < 0.1 ? int(8, 16) : int(2, 7);
    list.unshift(clean({
      id: `r${i}`, profileId: rnd() < 0.04 ? 'p2' : 'p1', start,
      end: open ? undefined : addDays(start, days - 1),
      bleedThrough: open && rnd() < 0.5 ? addDays(start, int(0, 14)) : undefined,
      excludeCycle: rnd() < 0.05 ? true : undefined,
    }));
    start = addDays(start, -(style === 'steady' ? base + int(-1, 1) : style === 'long' ? int(12, 450) : int(12, 95)));
  }
  return rnd() < 0.3 ? list.reverse() : list;
}

function logsFor(periods) {
  return Array.from({ length: rnd() < 0.3 ? 0 : int(1, 25) }, (_, i) => {
    const near = periods.length && rnd() < 0.6 ? addDays(pick(periods).start, int(0, 30)) : ago(-3, 150);
    return clean({
      id: `l${i}`, profileId: rnd() < 0.04 ? 'p2' : 'p1', date: near,
      flow: maybe(0.4, () => pick(['none', 'spotting', 'spotting', 'light', 'medium', 'heavy'])),
      soaking: maybe(0.05, () => true), pain: maybe(0.35, () => int(0, 3)),
      symptoms: rnd() < 0.5 ? [pick(['cramps', 'headache', 'pelvicPain', 'acne'])] : [], moods: [], doses: [],
      ec: maybe(0.04, () => pick(['pill', 'iud'])),
      effects: maybe(0.1, () => [pick(['strings', 'cameOut', 'site', 'smellyDischarge', 'fever', 'bleedAfterSex'])]),
    });
  });
}

const pack = () => clean({
  id: 'pk', profileId: 'p1', kind: 'medicine', name: 'Pill', times: ['09:00'], when: 'pack',
  start: maybe(0.9, () => ago(-10, 90)), pack: { type: pick(['21', '28', 'continuous']), inactive: maybe(0.6, () => pick([0, 2, 4, 7])) },
});

const cases = [];
for (let i = 0; i < 400; i++) {
  const p = profile();
  const periods = periodsFor();
  const logs = logsFor(periods);
  const items = rnd() < 0.5 ? [pack()] : [];
  const day = rnd() < 0.7 ? today : ago(-40, 20);
  const planStart = addDays(day, int(-3, 250));
  const plan = { start: planStart, end: addDays(planStart, int(-1, 12)) };
  const base = periods.length && rnd() < 0.8 ? addDays(pick(periods).start, int(-25, 25)) : ago(-2, 100);
  const candidate = clean({
    id: periods.length && rnd() < 0.25 ? pick(periods).id : 'new', profileId: 'p1', start: base,
    end: rnd() < 0.65 ? addDays(base, rnd() < 0.05 ? int(-2, 35) : int(0, 7)) : undefined,
  });
  const tightenings = rnd() < 0.2 ? [{ id: 't', profileId: 'p1', date: day, rows: [], alert: 'five' }] : [];
  const data = { periods, logs, tightenings };
  const est = estimate(periods, p);
  const c = chance(periods, p, day, logs);
  const days = [];
  if (c.show) for (let d = addDays(c.from, -2); d <= addDays(c.to, 2); d = addDays(d, 1)) days.push(c.on(d) ?? null);
  const tooClose = pick([undefined, 'same', 'separate']);
  const state = method.methodState(p, periods, day, items);
  cases.push({
    in: clean({ profile: p, periods, logs, items, tightenings, today: day, plan, candidate, tooClose }),
    out: clean({
      estimate: est,
      usable: usableLengths(periods, p),
      periodLength: periodLength(periods, p),
      forecast: forecast(est, day),
      status: status(periods, p, day, items),
      clash: clash(plan, periods, p, day),
      chance: { ...c, on: undefined, days: c.show ? days : undefined },
      flags: flags(p, periods, logs, day),
      health: health(data, p, day),
      rules: checkedRules(p),
      save: planSave(periods, candidate, { today: day, periodLength: est.p, tooClose }),
      gap: longGap(p, periods, logs, day),
      yearWithout: yearWithout(p, periods, logs, day),
      bleeding: bleedingDays(p, periods, logs),
      patterns: symptomPatterns(p, periods, logs),
      outlook: outlook(p, day),
      couldStart: couldStart(p, plan.start, plan.end, day),
      method: state && { use: state.use, state: state.state, period: state.period, chance: state.chance, break: state.break },
      stopped: stopPregnancy(p, day),
      progress: p.pregnancy ? pregnancyProgress(p.pregnancy, day) : null,
    }),
  });
}
writeFileSync(new URL('fixture.json', import.meta.url), JSON.stringify(cases));
console.log(cases.length, 'cases');
