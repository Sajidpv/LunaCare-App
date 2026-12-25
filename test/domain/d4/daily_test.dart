/// Port of tests/unit/daily.test.ts (its backup test is with the backup, in d3), and the
/// check-in of ux.test.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/actions.dart' show invert;
import 'package:lunacare/data/validate.dart';
import 'package:lunacare/domain/checkin.dart';
import 'package:lunacare/domain/daily.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/ops.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';

var _n = 0;
String id() => 'n${++_n}';

({AppData data, RoutineItem change}) fixture() {
  final data = sample();
  final routines = [for (final r in defaultItems('p1', id)) r.kind == RoutineKind.change ? r.copyWith(supplyId: () => 's1') : r];
  return (
    data: data.copyWith(
      routines: routines,
      items: [
        ...data.items,
        const KitItem(id: 's1', profileId: 'p1', kind: ItemKind.supply, name: 'Pads', stock: 6),
      ],
    ),
    change: routines.firstWhere((r) => r.kind == RoutineKind.change),
  );
}

RoutineTick tick(String itemId, String time, {String date = today}) => RoutineTick(id: id(), profileId: 'p1', itemId: itemId, date: date, time: time);
int? stock(AppData data, [String item = 's1']) => data.items.firstWhere((i) => i.id == item).stock;

void main() {
  test('shows pad change on period days only, and never in pregnancy', () {
    final data = fixture().data.copyWith(periods: [period('2026-12-20', null)]);
    List<RoutineKind> kinds(String date, [Profile p = profile]) => [
      for (final r in itemsFor(data, p, date, today))
        if (r is ItemRow) r.item.kind,
    ];
    expect(kinds(today), contains(RoutineKind.change));
    expect(kinds('2026-12-10'), isNot(contains(RoutineKind.change)));
    expect(kinds(today, profile.copyWith(stage: Stage.pregnant)), isNot(contains(RoutineKind.change)));
  });

  test('honours chosen weekdays', () {
    var data = fixture().data;
    data = data.copyWith(
      routines: [
        data.routines.first.copyWith(show: const RoutineShow.weekdays([2])),
        ...data.routines.skip(1),
      ], // Tuesday
    );
    List<String> ids(String date) => [
      for (final r in itemsFor(data, profile, date, today))
        if (r is ItemRow) r.item.id,
    ];
    expect(ids('2026-12-22'), contains(data.routines.first.id));
    expect(ids('2026-12-23'), isNot(contains(data.routines.first.id)));
  });

  test('keeps ticks at 23:59 and 00:00 on their own local day', () {
    var data = fixture().data;
    final water = data.routines.first.id;
    data = data.copyWith(
      ticks: [
        tick(water, '23:59', date: '2026-12-21'),
        tick(water, '00:00'),
      ],
    );
    expect(timeline(data, 'p1', '2026-12-21').entries.map((e) => e.time), ['23:59']);
    expect(timeline(data, 'p1', today).entries.map((e) => e.time), ['00:00']);
    expect(validateRoutineTick(data.ticks.first.toJson(), today), isA<Valid<RoutineTick>>());
  });

  test('restores stock on undo and leaves it alone on edit', () {
    final (:data, :change) = fixture();
    final add = addTick(data, change, tick(change.id, '10:00'));
    final ticked = applyOps(data, add);
    expect(stock(ticked), 5);
    expect(stock(applyOps(ticked, invert(data, add))), 6);

    final saved = ticked.ticks.first;
    final edited = applyOps(ticked, [Put(saved.copyWith(time: '09:00'))]);
    expect(stock(edited), 5);
    final removed = applyOps(edited, removeTicks(edited, edited.ticks));
    expect(stock(removed), 6);
    expect(removed.ticks, isEmpty);
  });

  test('does not invent stock when the supply is empty', () {
    final (:data, :change) = fixture();
    final empty = data.copyWith(items: [for (final i in data.items) i.id == 's1' ? i.copyWith(stock: () => 0) : i]);
    final ticked = applyOps(empty, addTick(empty, change, tick(change.id, '10:00')));
    expect(stock(applyOps(ticked, removeTicks(ticked, ticked.ticks))), 0);
  });

  test('records a medicine dose with the actual time and restores stock', () {
    var data = fixture().data;
    final medicine = data.items.first.copyWith(stock: () => 10);
    data = data.copyWith(items: [medicine, ...data.items.skip(1)]);
    final ticked = applyOps(data, setDose(data, medicine, today, '09:00', '09:20', id));
    expect(stock(ticked, 'i1'), 9);
    final entry = timeline(ticked, 'p1', today).entries.first as DoseEntry;
    expect((entry.time, entry.scheduled), ('09:20', '09:00'));
    final moved = applyOps(ticked, setDose(ticked, medicine, today, '09:00', '09:45', id));
    expect(stock(moved, 'i1'), 9);
    final undone = applyOps(moved, setDose(moved, medicine, today, '09:00', null, id));
    expect(stock(undone, 'i1'), 10);
    expect(undone.logs.where((l) => l.date == today), isEmpty);
  });

  test('keeps the name of an archived item in history', () {
    var data = fixture().data;
    data = data.copyWith(ticks: [tick(data.routines.first.id, '08:00')]);
    data = data.copyWith(
      routines: [
        data.routines.first.copyWith(archived: () => true),
        ...data.routines.skip(1),
      ],
    );
    expect(itemsFor(data, profile, today, today).whereType<ItemRow>().map((r) => r.item.id), isNot(contains(data.routines.first.id)));
    expect((timeline(data, 'p1', today).entries.first as TickEntry).item?.kind, RoutineKind.water);
  });

  test('states a usual time only from 5 ticks', () {
    const times = ['08:05', '08:20', '08:40', '08:55'];
    expect(usualTime(times), isNull);
    expect(usualTime([...times, '08:30']), (from: 8, to: 9));
  });

  test('check-in counts flow, pain, mood and the list', () {
    final data = sample().copyWith(logs: []);
    final empty = checkIn(data, profile, today);
    expect((empty.started, empty.left), (false, empty.total));
    final some = checkIn(
      data.copyWith(
        logs: [
          log(today).copyWith(pain: () => 0, moods: [MoodId.calm]),
        ],
      ),
      profile,
      today,
    );
    expect((some.started, some.left), (true, some.total - 2));
  });

  test('a pill asked about yesterday takes one from stock when marked', () {
    const pack = KitItem(
      id: 'm1',
      profileId: 'p1',
      kind: ItemKind.medicine,
      name: 'Pill',
      times: ['09:00'],
      when: Schedule.pack,
      start: '2026-12-01',
      pack: Pack(type: PackType.p21),
      stock: 21,
    );
    const data = AppData(items: [pack]);
    expect(setDose(data, pack, '2026-12-09', '09:00', '09:00', () => 'l1').whereType<Put>().map((o) => o.value), contains(pack.copyWith(stock: () => 20)));
    expect(removeTicks(data, const []), isEmpty);
  });
}
