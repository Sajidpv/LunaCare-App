// What the web app's own rules answer for made-up data; fixture_test.dart compares.
//   node --experimental-strip-types test/domain/d5/gen_fixture.mjs
import { writeFileSync } from 'node:fs';
import { lib } from '../d4/load.mjs';
import { maker, today } from '../d4/gen_data.mjs';

const { doctorSummary } = await lib('summary');
const { careSummary } = await lib('careSummary');
const { checkWindows } = await lib('pregnancy/checks');
const movements = await lib('pregnancy/movements');
const t = await lib('pregnancy/tightenings');
const { addDays } = await lib('dates');
// The web app fetches the method rules lazily; importing them plugs them into the engine.
await lib('cycle/method');

const make = maker(20261225);
let seed = 11;
const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647);
const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
const pick = (list) => list[int(0, list.length - 1)];
const maybe = (p, f) => (rnd() < p ? f() : undefined);
const some = (list, p) => list.filter(() => rnd() < p);
const flip = () => rnd() < 0.6;
const clean = (o) => (o === undefined ? null : JSON.parse(JSON.stringify(o)));

/** The records only the care summary reads. */
function care(data) {
  const who = () => (rnd() < 0.9 ? 'p1' : 'p2');
  const ago = (a, b) => addDays(today, -int(a, b));
  const many = (n, f) => Array.from({ length: int(0, n) }, (_, i) => f(i));
  data.plans = many(8, (i) => {
    const start = ago(-60, 320);
    return clean({ id: `pl${i}`, profileId: who(), title: 'A', start, end: start, kind: 'appointment',
      slot: maybe(0.6, () => pick(['v1', 'v2', 'v3', 'v4', 'scan'])), done: maybe(0.6, () => rnd() < 0.8) });
  });
  data.visits = many(8, (i) => ({ id: `v${i}`, profileId: who(), date: ago(0, 30),
    tests: many(2, (n) => ({ name: `T${i}${n}`, done: flip() })), ...(data.plans.length && flip() ? { planId: pick(data.plans).id } : {}) }));
  data.movements = many(5, (i) => ({ id: `m${i}`, profileId: who(), date: ago(0, 250), time: pick(['10:00', '09:00']), minutes: int(0, 90), taps: int(0, 10) }));
  data.ashaLog = many(5, (i) => ({ id: `a${i}`, profileId: who(), date: ago(0, 5), type: 'call' }));
  data.asks = many(5, (i) => ({ id: `q${i}`, profileId: who(), list: pick(['doctor', 'asha']), text: `Q${i}`, done: flip(), order: int(0, 3) }));
  return data;
}

function rows() {
  let s = int(0, 1000) * 1000;
  const style = pick(['close', 'apart', 'mixed']);
  return Array.from({ length: int(0, 9) }, () => {
    s += style === 'close' ? int(60, 130) * 1000 : style === 'apart' ? int(280, 900) * 1000 : pick([120000, 300000, 300001, 600000, int(1, 700) * 1000]);
    return clean({ s, e: rnd() < 0.85 ? s + pick([30000, 30000, 45500, 120000, 120001]) : undefined });
  });
}

const cases = [];
for (let i = 0; i < 300; i++) {
  const data = care(make());
  const p = data.profiles[0];
  // More of the pregnancies and of the body signs than the plain mix gives.
  if (i % 4 === 0) Object.assign(p, { stage: 'pregnant', pregnancy: { basis: pick(['lmp', 'dueDate']), date: addDays(today, int(-200, 100)), startedOn: today } });
  if (i % 4 === 1) {
    p.bodySigns = { enabled: true, adult: true, track: some(['acne', 'hairGrowth', 'hairThinning', 'skinPatches'], 0.7), showWeight: true, showWaist: true, hideFood: false, level: 'regular', ...maybe(0.5, () => ({ told: 'yes' })) };
    p.stage = 'cycling';
  }
  const day = rnd() < 0.7 ? today : addDays(today, int(-20, 20));
  const options = {
    measures: flip(), notes: flip(), intimacy: flip(), list: flip(), signs: flip(), signWeight: flip(), signWaist: flip(),
    pill: flip(), peri: flip(), cup: flip(), contra: flip(),
  };
  const careOptions = { visits: flip(), preg: flip(), moves: flip(), asha: flip(), hidden: some(data.visits.map((v) => v.id), 0.2) };
  const lmp = addDays(day, -int(0, 300));
  const list = rows();
  const now = (list.at(-1)?.s ?? 0) + int(0, 130000);
  const ageDays = pick([undefined, 100, 258, 259, 270]);
  const seen = pick([undefined, 'long', 'six', 'five']);

  cases.push({
    in: clean({ data, today: day, options, careOptions, lmp, rows: list, now, ageDays, seen }),
    out: {
      summary: clean(doctorSummary(data, p, day, options)),
      care: clean(careSummary(data, p, day, careOptions)),
      checks: clean(checkWindows(lmp, data.plans, day)),
      stage: movements.movementStage(ageDays),
      rowsAlert: t.rowsAlert(list, now),
      alert: t.contractionAlert(list, now, ageDays, seen),
      higher: t.higherAlert(seen, t.rowsAlert(list, now)),
      start: clean(t.startRow(list, now)),
      stop: clean(t.stopRow(list, now)),
      undo: clean(t.undoTap(list)),
      running: t.running(list),
      span: t.span(now),
    },
  });
}
writeFileSync(new URL('fixture.json', import.meta.url), JSON.stringify(cases));
console.log(cases.length, 'cases');
