/// Compares the rules with the web app's own answers (fixture.json, made by gen_fixture.mjs).
/// Calendar text is compared whole.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/bodysigns.dart';
import 'package:lunacare/domain/ics.dart';
import 'package:lunacare/domain/insights.dart';
import 'package:lunacare/domain/kit.dart';
import 'package:lunacare/domain/medicines.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/movement.dart';
import 'package:lunacare/domain/symptoms.dart';
import 'package:lunacare/domain/visits.dart';

typedef Json = Map<String, Object?>;

/// As JSON.stringify: an absent field is left out.
Json obj(Map<String, Object?> m) => {
  for (final e in m.entries)
    if (e.value != null) e.key: e.value,
};

void main() {
  final file = jsonDecode(File('test/domain/d2/fixture.json').readAsStringSync()) as Json;
  final cases = (file['cases']! as List).cast<Json>();

  test('the plans are the web app’s', () {
    expect({
      for (final e in plans.entries) e.key.name: [for (final d in e.value) {'id': d.id.name, 'minutes': d.minutes, 'strength': d.strength}],
    }, file['plans']);
  });

  test('answers as the web app does', () {
    for (final (i, c) in cases.indexed) {
      final input = c['in']! as Json;
      final out = c['out']! as Json;
      final p = Profile.fromJson(input['profile']! as Json);
      final rows = input['data']! as Json;
      final data = AppData.fromLists((k) => [for (final x in rows[k.name]! as List) k.fromJson(x as Json)]);
      final item = KitItem.fromJson(input['item']! as Json);
      final today = input['today']! as String;
      final q = input['q']! as String;
      List<Json> lengthsJson(List<Length> l) => [for (final x in l) {'date': x.date, 'value': x.value}];
      List<Json> counts(List<Count> l) => [for (final x in l) {'id': x.id, 'value': x.value}];
      List<Json> cycleDays(CycleRead r) => [for (final x in byCycleDay(data, p, today, r)) obj({'day': x.day, 'value': x.value, 'count': x.count})];

      final cal = input['cal']! as Json;
      final expected = cal['expected']! as Json;
      final events = [
        ...medicineEvents(item, today, cal['title']! as String),
        expectedPeriodEvent('p1', (from: expected['from']! as String, to: expected['to']! as String), cal['expectedTitle']! as String, cal['note'] as String?),
        planEvent(Plan(id: 'x', profileId: 'p1', title: 't', start: today, end: today, kind: PlanKind.plan), cal['planTitle']! as String),
        listItemEvent('k', cal['time']! as String, today, cal['listTitle']! as String),
      ];
      final now = DateTime.fromMillisecondsSinceEpoch(input['now']! as int, isUtc: true);
      expect(buildIcs(events, now), out['ics'], reason: 'case $i, ics: ${jsonEncode(input['item'])}');

      final answer = <String, Object? Function()>{
        'due': () => [for (var d = 0; d < 35; d++) dueOn(item, addDays(today, d - 3), d % 3 == 0)],
        'nextDue': () => nextDue(item, today),
        'unmarked': () => [for (final x in data.items) unmarkedPill(data, x, today)],
        'history': () => [
          for (final x in data.items) [for (final h in doseHistory(data, x)) {...h.dose.toJson(), 'date': h.date}],
        ],
        'low': () => data.items.map(isLow).toList(),
        'totals': () => [for (final t in monthTotals(data.purchases, today)) {'month': t.month, 'paise': t.paise}],
        'rupees': () => formatRupees(input['paise']! as int),
        'parsed': () => parseRupees(input['typed']! as String),
        'short': () => [for (final s in shortList(data.logs, today, input['peri']! as bool, input['intimacy']! as bool)) s.name],
        'search': () => [for (final v in searchVisits(data.visits, q, input['openOnly']! as bool)) v.id],
        'notice': () {
          final n = visitNotice(data, 'p1', today);
          return n == null ? null : {'date': n.date, 'tests': n.tests};
        },
        'asks': () => [for (final a in asksFor(data, 'p1', AskList.doctor)) a.id],
        'lengths': () {
          final l = lengths(data, p);
          return {'cycle': lengthsJson(l.cycle), 'period': lengthsJson(l.period)};
        },
        'pain': () => cycleDays(CycleRead.pain),
        'flow': () => cycleDays(CycleRead.flow),
        'moods': () => counts(frequency(data, p, today, FrequencyRead.moods)),
        'symptoms': () => counts(frequency(data, p, today, FrequencyRead.symptoms)),
        'sleep': () => [for (final x in sleep(data, p, today)) obj({'date': x.date, 'value': x.value})],
        'habits': () => [for (final x in habits(data, p, today)) {'date': x.date, 'taken': x.taken, 'skipped': x.skipped, 'list': x.list}],
        'energy': () => counts(energy(data, p, today)),
        'teen': () => isTeen(p, today),
        'content': () {
          final v = visibleContent(p, today);
          return {
            'mode': v.mode.name,
            'signs': [for (final s in v.signs) s.name],
            'meals': v.meals,
            'weight': v.weight,
            'waist': v.waist,
            'plans': v.plans,
          };
        },
        'facts': () {
          final f = cycleFacts(data.periods, p, today);
          return obj({
            'hormonal': f.hormonal,
            'cycles': f.cycles,
            'longest': f.longest,
            'under21': f.under21,
            'over35': f.over35,
            'sinceLast': f.sinceLast,
            'fullYear': f.fullYear,
          });
        },
        'weeks': () => [
          for (final w in summary(data, 'p1', today))
            obj({
              'start': w.start,
              'checkIn': w.checkIn?.id,
              'listMinutes': w.listMinutes,
              'movement': w.movement,
              'sleepH': w.sleepH,
              'moodDays': w.moodDays,
              'weightKg': w.weightKg,
            }),
        ],
      };
      for (final e in answer.entries) {
        expect(e.value(), equals(out[e.key]), reason: 'case $i, ${e.key}: ${jsonEncode(input)}');
      }
    }
  });
}

