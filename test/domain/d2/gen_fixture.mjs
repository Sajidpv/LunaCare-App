// What the web app's own rules answer for made-up data; fixture_test.dart compares.
//   node --experimental-strip-types test/domain/d2/gen_fixture.mjs
import { writeFileSync } from 'node:fs';
import { register } from 'node:module';

register('data:text/javascript,' + encodeURIComponent(`
export async function resolve(spec, ctx, next) {
  if ((spec.startsWith('.') || spec.startsWith('file:')) && !/\\.(ts|mjs|js|json)$/.test(spec)) return next(spec + '.ts', ctx);
  return next(spec, ctx);
}`));

const lib = '/home/claude/period-app/src/lib';
const load = (f) => import(`${lib}/${f}.ts`);
const med = await load('medicines');
const ics = await load('ics');
const kit = await load('kit');
const move = await load('movement');
const sym = await load('symptoms');
const vis = await load('visits');
const ins = await load('insights');
const body = await load('bodysigns');
const { SYMPTOMS, MOODS, emptyData } = await load('types');
const { addDays } = await load('dates');

let seed = 8675309;
const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647);
const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
const pick = (list) => list[int(0, list.length - 1)];
const maybe = (p, f) => (rnd() < p ? f() : undefined);
const some = (n, f) => Array.from({ length: int(0, n) }, (_, i) => f(i));
const clean = (o) => JSON.parse(JSON.stringify(o));
const today = '2026-12-22';
const ago = (a, b) => addDays(today, -int(a, b));
const words = ['Iron', 'ഗുളിക', 'a,b;c\\d', 'line\r\nbreak\rx\ny', 'tab\there\u0001\u007f', '💊 pill', 'Jaw ache', 'ഡോക്ടർ ', 'SCAN', ''];
const text = (n = 3) => Array.from({ length: int(1, n) }, () => pick(words)).join(' ');
const time = () => pick(['00:00', '08:15', '09:00', '21:30', '23:59']);

const item = (i) => clean({
  id: `i${i}`, profileId: rnd() < 0.05 ? 'p2' : 'p1', kind: 'medicine', name: text(), times: Array.from({ length: int(0, 3) }, time),
  when: pick([undefined, 'daily', 'weekdays', 'interval', 'period', 'asNeeded', 'pack', 'pack', 'pack']),
  pack: maybe(0.7, () => ({ type: pick(['21', '21', '28', 'continuous']) })),
  days: maybe(0.6, () => [...new Set(some(4, () => int(0, 6)))]),
  every: maybe(0.5, () => int(1, 6)), start: maybe(0.7, () => ago(-40, 200)), end: maybe(0.25, () => ago(-200, 30)),
  stock: maybe(0.5, () => int(0, 30)), lowAt: maybe(0.5, () => int(0, 10)), archived: maybe(0.1, () => true),
});

const log = (i) => clean({
  id: `l${i}`, profileId: rnd() < 0.05 ? 'p2' : 'p1', date: ago(-2, 110),
  flow: maybe(0.4, () => pick(['none', 'spotting', 'light', 'medium', 'heavy'])), pain: maybe(0.4, () => int(0, 3)),
  symptoms: some(3, () => pick(SYMPTOMS)), moods: some(2, () => pick(MOODS)), custom: maybe(0.2, () => [text(1)]),
  sleepH: maybe(0.4, () => int(6, 20) / 2), weightKg: maybe(0.2, () => int(400, 700) / 10), energy: maybe(0.3, () => int(1, 3)),
  doses: some(3, () => clean({ itemId: `i${int(0, 2)}`, time: time(), at: maybe(0.5, time), skipped: maybe(0.3, () => rnd() < 0.7) })),
});

const profile = () => clean({
  id: 'p1', name: 'Anju', createdAt: '2026-01-01T00:00:00.000Z', stage: pick(['cycling', 'cycling', 'cycling', 'firstPeriods', 'pregnant']),
  alwaysUseTypical: false, hormonal: rnd() < 0.1, showFertile: true, showIntimacy: false,
  pastPregnancies: rnd() < 0.15 ? [{ from: ago(400, 600), to: ago(100, 399) }] : [], dismissed: {},
  birthYear: maybe(0.3, () => int(1975, 2018)),
  bodySigns: maybe(0.8, () => clean({
    enabled: rnd() < 0.9, adult: maybe(0.7, () => rnd() < 0.8), track: some(4, () => pick(['skinPatches', 'acne', 'hairThinning', 'hairGrowth'])),
    showWeight: rnd() < 0.5, showWaist: rnd() < 0.5, hideFood: false, level: 'beginner',
  })),
});

const periods = () => {
  let start = ago(0, 60);
  return some(14, (i) => {
    const p = clean({ id: `r${i}`, profileId: rnd() < 0.05 ? 'p2' : 'p1', start, end: maybe(0.8, () => addDays(start, int(0, 8))), excludeCycle: maybe(0.08, () => true) });
    start = addDays(start, -int(14, 95));
    return p;
  });
};

const visit = (i) => clean({
  id: `v${i}`, profileId: rnd() < 0.1 ? 'p2' : 'p1', date: ago(0, 100), doctor: maybe(0.5, text), said: maybe(0.5, text),
  tests: some(2, () => clean({ name: text(1), done: rnd() < 0.5, note: maybe(0.3, text) })), planId: maybe(0.7, () => `pl${int(0, 4)}`),
});

const cases = [];
for (let n = 0; n < 120; n++) {
  const p = profile();
  const data = {
    ...emptyData(), periods: periods(), logs: some(30, log), items: some(3, item),
    purchases: some(8, (i) => ({ id: `b${i}`, profileId: 'p1', date: ago(0, 220), label: 'x', paise: int(0, 100000000) })),
    plans: some(5, (i) => ({ id: `pl${i}`, profileId: 'p1', title: text(), start: ago(-10, 20), end: today, kind: 'appointment' })),
    visits: some(4, visit),
    asks: some(4, (i) => ({ id: `a${i}`, profileId: rnd() < 0.2 ? 'p2' : 'p1', list: pick(['doctor', 'asha']), text: 'q', done: false, order: int(0, 3) })),
    routines: some(3, (i) => ({ id: `e${i}`, profileId: 'p1', kind: pick(['exercise', 'water']), repeat: true, show: 'daily', order: i })),
    ticks: some(30, (i) => clean({ id: `t${i}`, profileId: rnd() < 0.1 ? 'p2' : 'p1', itemId: `e${int(0, 2)}`, date: ago(0, 100), time: time(), minutes: maybe(0.8, () => int(0, 90)) })),
    checkins: some(6, (i) => clean({ id: `c${i}`, profileId: 'p1', weekStart: body.weekStartOf(ago(0, 100)), signs: {}, meals: [], otherMin: maybe(0.7, () => int(0, 300)) })),
  };
  const day = rnd() < 0.7 ? today : ago(-40, 40);
  const it = item(9);
  const now = new Date(Date.UTC(2024, 6, 1) + int(0, 100000000) * 1000 + int(0, 999));
  const cal = {
    title: text(20), expected: { from: day, to: addDays(day, int(0, 9)) }, expectedTitle: text(30),
    note: maybe(0.6, () => text(40)), planTitle: text(), time: time(), listTitle: text(),
  };
  const events = [
    ...ics.medicineEvents(it, day, cal.title),
    ics.expectedPeriodEvent('p1', cal.expected, cal.expectedTitle, cal.note),
    ics.planEvent({ id: 'x', profileId: 'p1', title: 't', start: day, end: day, kind: 'plan' }, cal.planTitle),
    ics.listItemEvent('k', cal.time, day, cal.listTitle),
  ];
  const q = pick(['', ' ', 'scan', 'SCAN', 'ഡോക്ടർ', 'ache', 'zzz']);
  const openOnly = rnd() < 0.3;
  const peri = rnd() < 0.3, intimacy = rnd() < 0.5;
  const paise = pick([0, int(0, 99), int(0, 99999), int(0, 2000000000)]);
  const typed = `${maybe(0.3, () => '₹ ') ?? ''}${int(0, 99999999)}${maybe(0.6, () => `.${int(0, 999)}`) ?? ''}`;
  cases.push({
    in: clean({ profile: p, data, cal, item: it, today: day, now: now.getTime(), q, openOnly, peri, intimacy, paise, typed }),
    out: clean({
      ics: ics.buildIcs(events, now),
      due: Array.from({ length: 35 }, (_, i) => med.dueOn(it, addDays(day, i - 3), i % 3 === 0)),
      nextDue: med.nextDue(it, day),
      unmarked: data.items.map((x) => med.unmarkedPill(data, x, day) ?? null),
      history: data.items.map((x) => med.doseHistory(data, x)),
      low: data.items.map(kit.isLow),
      totals: kit.monthTotals(data.purchases, day),
      rupees: kit.formatRupees(paise),
      parsed: kit.parseRupees(typed),
      short: sym.shortList(data.logs, day, peri, intimacy),
      search: vis.searchVisits(data.visits, q, openOnly).map((v) => v.id),
      notice: vis.visitNotice(data, 'p1', day),
      asks: vis.asksFor(data, 'p1', 'doctor').map((a) => a.id),
      lengths: ins.lengths(data, p),
      pain: ins.byCycleDay(data, p, day, 'pain'),
      flow: ins.byCycleDay(data, p, day, 'flow'),
      moods: ins.frequency(data, p, day, 'moods'),
      symptoms: ins.frequency(data, p, day, 'symptoms'),
      sleep: ins.sleep(data, p, day),
      habits: ins.habits(data, p, day),
      energy: ins.energy(data, p, day),
      teen: body.isTeen(p, day),
      content: body.visibleContent(p, day),
      facts: body.cycleFacts(data.periods, p, day),
      weeks: body.summary(data, 'p1', day).map((w) => ({ ...w, checkIn: w.checkIn?.id })),
    }),
  });
}
writeFileSync(new URL('fixture.json', import.meta.url), JSON.stringify({ plans: move.PLANS, cases }));
console.log(cases.length, 'cases');
