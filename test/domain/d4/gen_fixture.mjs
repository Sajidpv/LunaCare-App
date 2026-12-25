// What the web app's own rules answer for made-up data; fixture_test.dart compares.
//   node --experimental-strip-types test/domain/d4/gen_fixture.mjs
import { writeFileSync } from 'node:fs';
import { lib } from './load.mjs';
import { maker, today } from './gen_data.mjs';

const daily = await lib('daily');
const { checkIn } = await lib('checkin');
const products = await lib('products');
const contra = await lib('contra');
const { periChanges } = await lib('changes');
const family = await lib('family');
const { currentUse, methodState } = await lib('cycle/method');
const { addDays } = await lib('dates');

const make = maker(20261224);
let seed = 7;
const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647);
const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
const pick = (list) => list[int(0, list.length - 1)];
const clean = (o) => (o === undefined ? null : JSON.parse(JSON.stringify(o)));

const cases = [];
for (let i = 0; i < 350; i++) {
  const data = make();
  const p = data.profiles[0];
  const day = rnd() < 0.7 ? today : addDays(today, int(-20, 20));
  // Every fifth: an adult with pads, a cup or tampon in today and a period just over, so that
  // the cup card, the timer and the boiling reminder are reached.
  if (i % 5 === 0) {
    Object.assign(p, {
      stage: 'cycling', birthYear: 1995, birthMonth: 1, pastPregnancies: [], dismissed: rnd() < 0.2 ? p.dismissed : {},
      products: { using: rnd() < 0.7 ? ['pad'] : ['pad', 'cup'], ...(rnd() < 0.3 ? { cup: { boiledOn: addDays(day, -int(0, 30)) } } : {}) },
    });
    const end = addDays(day, -int(0, 9));
    data.periods = [1, 0].map((n) => ({
      id: `q${n}`, profileId: 'p1', start: addDays(end, -4 - 28 * n), end: addDays(end, -28 * n),
    }));
    data.logs = rnd() < 0.7 ? [] : data.logs;
    data.routines.push({ id: 'oc', profileId: 'p1', kind: 'change', repeat: true, show: 'period', order: 1 });
    data.ticks.push({ id: 'tc', profileId: 'p1', itemId: 'oc', date: addDays(day, -int(0, 2)), time: pick(['08:00', '23:00']), product: pick(['cup', 'tampon']) });
  }
  const date = rnd() < 0.6 ? day : addDays(day, int(-20, 3));
  const now = pick(['00:00', '06:59', '07:00', '10:59', '11:00', '23:59']);
  const event = { start: addDays(day, int(-5, 250)), end: '' };
  event.end = addDays(event.start, int(0, 6));
  const eventDate = date;
  let n = 0;
  const newId = () => `n${++n}`;

  const medicine = data.items.length && rnd() < 0.9 ? pick(data.items) : undefined;
  const dose = medicine && {
    medicine: medicine.id, date: eventDate, time: pick(medicine.times.length ? medicine.times : ['09:00']),
    at: rnd() < 0.75 ? '09:20' : null, skipped: rnd() < 0.3,
  };
  const item = data.routines.length ? pick(data.routines) : { id: 'o', profileId: 'p1', kind: 'change', repeat: true, show: 'daily', order: 0 };
  const tick = clean({
    id: 'new', profileId: 'p1', itemId: item.id, date, time: '10:00',
    product: rnd() < 0.7 ? pick(['pad', 'cup', 'tampon', 'cloth', 'underwear']) : undefined,
    out: rnd() < 0.2 ? true : undefined,
  });
  const removed = data.ticks.filter(() => rnd() < 0.5);
  const use = currentUse(p);
  const method = methodState(p, data.periods, day, data.items);
  const newUse = { id: 'nu', method: pick(['none', 'condom', 'pillPop', 'implant', 'copper', 'injection']), start: addDays(day, int(-300, 0)) };
  const edited = p.contra?.uses.length ? { ...pick(p.contra.uses), strings: true } : newUse;
  const logs = data.logs.filter((l) => l.profileId === 'p1');
  const after = contra.afterSex(data, p, day);

  cases.push({
    in: clean({ data, today: day, date, now, event, dose, item, tick, removed: removed.map((t) => t.id), newUse, edited }),
    out: {
      isPeriodDay: daily.isPeriodDay(data, p, date, day),
      rows: clean(daily.itemsFor(data, p, date, day)),
      timeline: clean(daily.timeline(data, 'p1', date)),
      usual: daily.usualTime(data.ticks.map((t) => t.time)),
      addTick: clean(daily.addTick(data, item, tick)),
      removeTicks: clean(daily.removeTicks(data, removed)),
      setDose: dose ? clean(daily.setDose(data, medicine, dose.date, dose.time, dose.at ?? undefined, newId, dose.skipped)) : null,
      empty: data.logs.map((l) => daily.isEmptyLog(l)),
      checkIn: checkIn(data, p, day),
      cupMode: products.cupMode(p, day),
      cupCard: products.cupCard(data, p, day),
      cupLater: clean(products.cupLater(p, day)),
      changes: clean(products.changes(data, 'p1')),
      inside: clean(products.inside(data, p, day, now)),
      boilDue: products.boilDue(data, p, day),
      lastUsed: products.lastUsedFirst(data, p),
      adultGate: contra.adultGate(p, day),
      setMethod: clean(contra.setMethod(p, newUse)),
      stopMethod: clean(contra.stopMethod(p, day)),
      updateUse: clean(contra.updateUse(p, edited)),
      line: method ? clean(contra.methodLine(method.use, method.state)) : null,
      dates: clean(contra.contraDates(use, day)),
      anyDates: clean((p.contra?.uses ?? []).map((u) => contra.contraDates(u, day))),
      missedPill: contra.missedPill(data, p, day) ?? null,
      worry: contra.worryApplies(p, method, day),
      afterSex: clean(after),
      sexNotes: contra.hasSexNotes(logs),
      without: clean(logs.slice(0, 5).map((l) => contra.withoutSexNotes(l))),
      peri: clean(periChanges(data, p, day)),
      family: clean(family.familyCheck(data, event, day).map(({ profile, ...r }) => ({ id: profile.id, ...r }))),
      awaiting: data.profiles.map((x) => family.awaitingFirst(data, x)),
      otherAdult: data.profiles.map((x) => family.isOtherAdult(x, day)),
    },
  });
}
writeFileSync(new URL('fixture.json', import.meta.url), JSON.stringify(cases));
console.log(cases.length, 'cases');
