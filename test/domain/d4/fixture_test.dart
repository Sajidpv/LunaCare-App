/// Compares every rule with the web app's own answers (fixture.json, made by gen_fixture.mjs).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/changes.dart';
import 'package:lunacare/domain/checkin.dart';
import 'package:lunacare/domain/contra.dart';
import 'package:lunacare/domain/cycle/method.dart';
import 'package:lunacare/domain/daily.dart';
import 'package:lunacare/domain/family.dart';
import 'package:lunacare/domain/first_period.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/ops.dart';
import 'package:lunacare/domain/products.dart';

typedef Json = Map<String, Object?>;

/// As JSON.stringify: an absent field is left out.
Json obj(Map<String, Object?> m) => {
  for (final e in m.entries)
    if (e.value != null) e.key: e.value,
};

Object opJson(Op op) => switch (op) {
  Put(:final value) => {
    'put': {'kind': op.kind.name, 'value': value.toJson()},
  },
  Remove() => {
    'remove': {'kind': op.kind.name, 'id': op.id},
  },
};
List<Object> ops(List<Op> list) => list.map(opJson).toList();

Json rowJson(DailyRow r) => switch (r) {
  ItemRow(:final item, :final ticks) => {
    'type': 'item',
    'item': item.toJson(),
    'ticks': [for (final t in ticks) t.toJson()],
  },
  DoseRow() => obj({'type': 'dose', 'medicine': r.medicine.toJson(), 'time': r.time, 'at': r.at, 'taken': r.taken, 'skipped': r.skipped}),
};

Json entryJson(TimelineEntry e) => switch (e) {
  TickEntry(:final tick, :final item) => obj({'type': 'tick', 'time': e.time, 'tick': tick.toJson(), 'item': item?.toJson()}),
  DoseEntry() => obj({'type': 'dose', 'time': e.time, 'scheduled': e.scheduled, 'medicine': e.medicine?.toJson(), 'skipped': e.skipped}),
};

Json outlookJson(Outlook o) => obj({
  'basis': o.basis.name,
  'from': o.from,
  'to': o.to,
  'anyTime': o.anyTime,
  'confidence': o.confidence.name,
  'reasons': [for (final r in o.reasons) r.name],
  'doctor': [for (final d in o.doctor) d.name],
});

Json familyJson(FamilyRow row) => {
  'id': row.profile.id,
  ...switch (row) {
    PregnantRow() => {'kind': 'pregnant'},
    FirstRow(:final outlook, :final carry) => {'kind': 'first', 'outlook': outlookJson(outlook), 'carry': carry},
    ClashRow(:final clash, :final pack) => {
      'kind': 'clash',
      'clash': obj({
        'result': clash.result.name,
        'range': clash.range == null ? null : obj({'from': clash.range!.from, 'to': clash.range!.to, 'center': clash.range!.center}),
      }),
      'pack': pack?.name,
    },
  },
};

Json dateJson(ContraDate d) => {'what': d.what.name, 'date': d.date, 'from': d.from, 'to': d.to, 'signature': d.signature};
List<Json> values(List<DatedValue> list) => [
  for (final v in list) {'date': v.date, 'value': v.value},
];

AppData readData(Json j) => AppData.fromLists((k) {
  final rows = [for (final x in (j[k.name] ?? const <Object?>[]) as List) x as Json];
  return switch (k) {
    Kind.profiles => rows.map(Profile.fromJson).toList(),
    Kind.periods => rows.map(Period.fromJson).toList(),
    Kind.logs => rows.map(DayLog.fromJson).toList(),
    Kind.items => rows.map(KitItem.fromJson).toList(),
    Kind.routines => rows.map(RoutineItem.fromJson).toList(),
    Kind.ticks => rows.map(RoutineTick.fromJson).toList(),
    _ => const [],
  };
});

void main() {
  final cases = (jsonDecode(File('test/domain/d4/fixture.json').readAsStringSync()) as List).cast<Json>();

  test('answers as the web app does', () {
    for (final (i, c) in cases.indexed) {
      final input = c['in']! as Json;
      final out = c['out']! as Json;
      final data = readData(input['data']! as Json);
      final p = data.profiles.first;
      final today = input['today']! as String;
      final date = input['date']! as String;
      final now = input['now']! as String;
      final event = input['event']! as Json;
      final dose = input['dose'] as Json?;
      final item = RoutineItem.fromJson(input['item']! as Json);
      final tick = RoutineTick.fromJson(input['tick']! as Json);
      final removed = (input['removed']! as List).toSet();
      final newUse = MethodUse.fromJson(input['newUse']! as Json);
      final edited = MethodUse.fromJson(input['edited']! as Json);
      final method = methodState(p, data.periods, today, data.items);
      final logs = data.logs.where((l) => l.profileId == 'p1').toList();
      var n = 0;

      final answer = <String, Object? Function()>{
        'isPeriodDay': () => isPeriodDay(data, p, date, today),
        'rows': () => itemsFor(data, p, date, today).map(rowJson).toList(),
        'timeline': () {
          final t = timeline(data, 'p1', date);
          return obj({'entries': t.entries.map(entryJson).toList(), 'log': t.log?.toJson()});
        },
        'usual': () {
          final u = usualTime([for (final t in data.ticks) t.time]);
          return u == null ? null : {'from': u.from, 'to': u.to};
        },
        'addTick': () => ops(addTick(data, item, tick)),
        'removeTicks': () => ops(removeTicks(data, data.ticks.where((t) => removed.contains(t.id)).toList())),
        'setDose': () => dose == null
            ? null
            : ops(
                setDose(
                  data,
                  data.items.firstWhere((m) => m.id == dose['medicine']),
                  dose['date']! as String,
                  dose['time']! as String,
                  dose['at'] as String?,
                  () => 'n${++n}',
                  skipped: dose['skipped']! as bool,
                ),
              ),
        'empty': () => data.logs.map(isEmptyLog).toList(),
        'checkIn': () {
          final r = checkIn(data, p, today);
          return {'total': r.total, 'left': r.left, 'started': r.started};
        },
        'cupMode': () => cupMode(p, today).name,
        'cupCard': () => cupCard(data, p, today),
        'cupLater': () => cupLater(p, today).toJson(),
        'changes': () => [for (final t in changes(data, 'p1')) t.toJson()],
        'inside': () {
          final x = inside(data, p, today, now);
          return x == null ? null : {'tick': x.tick.toJson(), 'product': x.product.name, 'minutes': x.minutes, 'over': x.over};
        },
        'boilDue': () => boilDue(data, p, today),
        'lastUsed': () => [for (final x in lastUsedFirst(data, p)) x.name],
        'adultGate': () => adultGate(p, today).name,
        'setMethod': () => setMethod(p, newUse).toJson(),
        'stopMethod': () => stopMethod(p, today).toJson(),
        'updateUse': () => updateUse(p, edited).toJson(),
        'line': () {
          if (method == null) return null;
          final line = methodLine(method.use, method.state);
          return line == null ? null : obj({'key': line.key, 'n': line.n});
        },
        'dates': () => contraDates(currentUse(p), today).map(dateJson).toList(),
        'anyDates': () => [for (final u in p.contra?.uses ?? const <MethodUse>[]) contraDates(u, today).map(dateJson).toList()],
        'missedPill': () => missedPill(data, p, today),
        'worry': () => worryApplies(p, method, today),
        'afterSex': () {
          final a = afterSex(data, p, today);
          return a == null ? null : obj({'since': a.since, 'risk': a.risk, 'testFrom': a.testFrom, 'pill': a.pill, 'spotting': a.spotting});
        },
        'sexNotes': () => hasSexNotes(logs),
        'without': () => [for (final l in logs.take(5)) withoutSexNotes(l).toJson()],
        'peri': () {
          final r = periChanges(data, p, today);
          return obj({
            'gaps': values(r.gaps),
            'bleed': values(r.bleed),
            'symptoms': [
              for (final s in r.symptoms) {'id': s.id, 'total': s.total, 'rows': values(s.rows)},
            ],
            'sleep': r.sleep,
            'lastBleed': r.lastBleed,
          });
        },
        'family': () => familyCheck(data, (start: event['start']! as String, end: event['end']! as String), today).map(familyJson).toList(),
        'awaiting': () => [for (final x in data.profiles) awaitingFirst(data, x)],
        'otherAdult': () => [for (final x in data.profiles) isOtherAdult(x, today)],
      };
      expect(out.keys.where((k) => !answer.containsKey(k)), isEmpty);
      for (final e in answer.entries) {
        expect(e.value(), equals(out[e.key]), reason: 'case $i, ${e.key}: ${jsonEncode(input)}');
      }
    }
  });

  test('the cases reach every kind of answer', () {
    final outs = [for (final c in cases) c['out']! as Json];
    for (final key in ['cupCard', 'boilDue', 'isPeriodDay', 'worry', 'sexNotes']) {
      expect(outs.map((o) => o[key]).toSet(), {true, false}, reason: key);
    }
    for (final key in ['inside', 'missedPill', 'afterSex', 'usual', 'line', 'setDose']) {
      expect(outs.map((o) => o[key] == null).toSet(), {true, false}, reason: key);
    }
    final whats = {
      for (final o in outs)
        for (final list in o['anyDates']! as List)
          for (final d in list as List) (d as Map)['what'],
    };
    expect(whats, {for (final w in ContraWhat.values) w.name});
  });
}
