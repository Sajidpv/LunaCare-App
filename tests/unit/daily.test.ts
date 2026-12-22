import { describe, expect, it } from 'vitest';
import { addAsNewProfiles, createBackup, parseBackup } from '@/lib/backup';
import { addTick, defaultItems, invert, itemsFor, removeTicks, setDose, timeline, usualTime } from '@/lib/daily';
import type { Op } from '@/lib/store';
import { DEFAULT_PREFS, type AppData, type RoutineTick } from '@/lib/types';
import { validateRoutineTick } from '@/lib/validate';
import { period, profile, sample } from './helpers';

const today = '2026-12-22';

function apply(data: AppData, ops: Op[]): AppData {
  const next = structuredClone(data);
  for (const op of ops) {
    const kind = 'put' in op ? op.put.kind : op.remove.kind;
    const id = 'put' in op ? op.put.value.id : op.remove.id;
    const list = next[kind] as { id: string }[];
    const at = list.findIndex((x) => x.id === id);
    if ('put' in op) list.splice(at < 0 ? list.length : at, at < 0 ? 0 : 1, op.put.value);
    else if (at >= 0) list.splice(at, 1);
  }
  return next;
}

let n = 0;
const id = () => `n${++n}`;

function fixture() {
  const data = sample();
  data.routines = defaultItems('p1', id);
  data.items.push({ id: 's1', profileId: 'p1', kind: 'supply', name: 'Pads', times: [], stock: 6 });
  const change = data.routines.find((r) => r.kind === 'change')!;
  change.supplyId = 's1';
  return { data, change };
}
const tick = (itemId: string, time: string, patch: Partial<RoutineTick> = {}): RoutineTick => ({
  id: id(), profileId: 'p1', itemId, date: today, time, ...patch,
});
const stock = (data: AppData, item = 's1') => data.items.find((i) => i.id === item)!.stock;

describe('daily list', () => {
  it('shows pad change on period days only, and never in pregnancy', () => {
    const { data } = fixture();
    data.periods = [period('2026-12-20', null)];
    const kinds = (date: string, p = profile()) =>
      itemsFor(data, p, date, today).flatMap((r) => (r.type === 'item' ? [r.item.kind] : []));
    expect(kinds(today)).toContain('change');
    expect(kinds('2026-12-10')).not.toContain('change');
    expect(kinds(today, profile({ stage: 'pregnant' }))).not.toContain('change');
  });

  it('honours chosen weekdays', () => {
    const { data } = fixture();
    data.routines[0].show = [2]; // Tuesday
    const ids = (date: string) =>
      itemsFor(data, profile(), date, today).map((r) => (r.type === 'item' ? r.item.id : ''));
    expect(ids('2026-12-22')).toContain(data.routines[0].id);
    expect(ids('2026-12-23')).not.toContain(data.routines[0].id);
  });

  it('keeps ticks at 23:59 and 00:00 on their own local day', () => {
    const { data } = fixture();
    const water = data.routines[0].id;
    data.ticks = [tick(water, '23:59', { date: '2026-12-21' }), tick(water, '00:00')];
    expect(timeline(data, 'p1', '2026-12-21').entries.map((e) => e.time)).toEqual(['23:59']);
    expect(timeline(data, 'p1', today).entries.map((e) => e.time)).toEqual(['00:00']);
    expect(validateRoutineTick(data.ticks[0], today).ok).toBe(true);
  });

  it('restores stock on undo and leaves it alone on edit', () => {
    const { data, change } = fixture();
    const add = addTick(data, change, tick(change.id, '10:00'));
    const ticked = apply(data, add);
    expect(stock(ticked)).toBe(5);
    expect(stock(apply(ticked, invert(data, add)))).toBe(6);

    const saved = ticked.ticks[0];
    const edited = apply(ticked, [{ put: { kind: 'ticks', value: { ...saved, time: '09:00' } } }]);
    expect(stock(edited)).toBe(5);
    const removed = apply(edited, removeTicks(edited, edited.ticks));
    expect(stock(removed)).toBe(6);
    expect(removed.ticks).toEqual([]);
  });

  it('does not invent stock when the supply is empty', () => {
    const { data, change } = fixture();
    data.items.find((i) => i.id === 's1')!.stock = 0;
    const ticked = apply(data, addTick(data, change, tick(change.id, '10:00')));
    expect(stock(apply(ticked, removeTicks(ticked, ticked.ticks)))).toBe(0);
  });

  it('records a medicine dose with the actual time and restores stock', () => {
    const { data } = fixture();
    const medicine = data.items[0];
    medicine.stock = 10;
    const ticked = apply(data, setDose(data, medicine, today, '09:00', '09:20', id));
    expect(stock(ticked, 'i1')).toBe(9);
    expect(timeline(ticked, 'p1', today).entries[0]).toMatchObject({ time: '09:20', scheduled: '09:00' });
    const moved = apply(ticked, setDose(ticked, medicine, today, '09:00', '09:45', id));
    expect(stock(moved, 'i1')).toBe(9);
    const undone = apply(moved, setDose(moved, medicine, today, '09:00', undefined, id));
    expect(stock(undone, 'i1')).toBe(10);
    expect(undone.logs.find((l) => l.date === today)).toBeUndefined();
  });

  it('keeps the name of an archived item in history', () => {
    const { data } = fixture();
    data.ticks = [tick(data.routines[0].id, '08:00')];
    data.routines[0].archived = true;
    expect(itemsFor(data, profile(), today, today)).not.toContainEqual(
      expect.objectContaining({ item: data.routines[0] }),
    );
    expect(timeline(data, 'p1', today).entries[0]).toMatchObject({ item: { kind: 'water' } });
  });

  it('states a usual time only from 5 ticks', () => {
    const times = ['08:05', '08:20', '08:40', '08:55'];
    expect(usualTime(times)).toBeNull();
    expect(usualTime([...times, '08:30'])).toEqual({ from: 8, to: 9 });
  });

  it('backs up, restores old files and renews ids', async () => {
    const { data, change } = fixture();
    data.ticks = [tick(change.id, '10:00')];
    const exportedAt = '2026-12-22T10:00:00.000Z';
    const text = await createBackup(data, DEFAULT_PREFS, { exportedAt });
    expect(await parseBackup(text, { today })).toMatchObject({ ok: true, data });

    const old = JSON.parse(text);
    delete old.data.checkins;
    delete old.data.routines;
    delete old.data.ticks;
    expect(await parseBackup(JSON.stringify(old), { today })).toMatchObject({
      ok: true, data: { routines: [], ticks: [], checkins: [] },
    });

    const merged = addAsNewProfiles(data, data)!;
    const copy = merged.ticks[1];
    const item = merged.routines.find((r) => r.id === copy.itemId)!;
    expect(item.id).not.toBe(change.id);
    expect(item.supplyId).not.toBe('s1');
    expect(merged.items.some((i) => i.id === item.supplyId)).toBe(true);
  });
});
