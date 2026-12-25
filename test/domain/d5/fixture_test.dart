/// Compares every rule with the web app's own answers (fixture.json, made by gen_fixture.mjs).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/care_summary.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/pregnancy/checks.dart';
import 'package:lunacare/domain/pregnancy/movements.dart';
import 'package:lunacare/domain/pregnancy/tightenings.dart';
import 'package:lunacare/domain/summary.dart';

typedef Json = Map<String, Object?>;

/// As JSON.stringify: an absent field is left out.
Json obj(Map<String, Object?> m) => {
  for (final e in m.entries)
    if (e.value != null) e.key: e.value,
};

List<Json> dated<T>(List<Dated<T>> list, [Object? Function(T v)? value]) => [
  for (final x in list) {'date': x.date, 'value': value == null ? x.value : value(x.value)},
];

Json summaryJson(DoctorSummary s) => obj({
  'lastStart': s.lastStart,
  'rows': [
    for (final r in s.rows) obj({'start': r.start, 'length': r.length, 'bleeding': r.bleeding, 'flow': r.flow?.name, 'pain': r.pain}),
  ],
  'range': s.range == null ? null : {'min': s.range!.min, 'max': s.range!.max},
  'symptoms': [for (final x in s.symptoms) {'symptom': x.symptom, 'days': x.days}],
  'medicines': [for (final m in s.medicines) m.toJson()],
  'mucus': dated(s.mucus, (v) => v.name),
  'basal': s.basal,
  'cupTotals': dated(s.cupTotals),
  'peri': s.peri == null
      ? null
      : obj({
          'gaps': [for (final v in s.peri!.gaps) {'date': v.date, 'value': v.value}],
          'bleed': [for (final v in s.peri!.bleed) {'date': v.date, 'value': v.value}],
          'symptoms': [
            for (final x in s.peri!.symptoms)
              {
                'id': x.id,
                'total': x.total,
                'rows': [for (final v in x.rows) {'date': v.date, 'value': v.value}],
              },
          ],
          'sleep': s.peri!.sleep,
          'lastBleed': s.peri!.lastBleed,
        }),
  'temps': dated(s.temps),
  'weights': dated(s.weights),
  'notes': dated(s.notes),
  'intimacy': dated(s.intimacy, (v) => obj({'intimacy': v.intimacy?.name, 'broke': v.broke, 'ec': v.ec?.name})),
  'contra': s.contra == null
      ? null
      : {
          'uses': [for (final u in s.contra!.uses) u.toJson()],
          'effects': dated(s.contra!.effects, (v) => [for (final e in v) e.name]),
        },
  'flags': [for (final f in s.flags) {'id': f.id.name, 'level': f.level.name, 'signature': f.signature}],
  'listed': s.listed == null
      ? null
      : {
          'exercise': s.listed!.exercise,
          'medicines': [for (final m in s.listed!.medicines) {'name': m.name, 'times': m.times}],
        },
  'signs': s.signs == null
      ? null
      : obj({
          'teen': s.signs!.teen,
          'facts': obj({
            'hormonal': s.signs!.facts.hormonal,
            'cycles': s.signs!.facts.cycles,
            'longest': s.signs!.facts.longest,
            'under21': s.signs!.facts.under21,
            'over35': s.signs!.facts.over35,
            'sinceLast': s.signs!.facts.sinceLast,
            'fullYear': s.signs!.facts.fullYear,
          }),
          'levels': [for (final l in s.signs!.levels) obj({'sign': l.sign.name, 'latest': l.latest, 'highest': l.highest, 'first': l.first})],
          'sleep': s.signs!.sleep,
          'movement': s.signs!.movement,
          'weight': dated(s.signs!.weight),
          'waist': dated(s.signs!.waist),
          'told': s.signs!.told?.name,
        }),
  'since': s.since,
});

Json progressJson(CarePregnancy p) => {
  'lmp': p.progress.lmp,
  'dueDate': p.progress.dueDate,
  'ageDays': p.progress.ageDays,
  'week': p.progress.week,
  'day': p.progress.day,
  'valid': p.progress.valid,
  'contactHospital': p.progress.contactHospital,
};

Json careJson(CareSummary s) => {
  'visits': s.visits == null
      ? null
      : obj({
          'list': [for (final v in s.visits!.list) v.toJson()],
          'tests': s.visits!.tests,
          'next': s.visits!.next,
          'asks': s.visits!.asks,
        }),
  'preg': s.preg == null
      ? null
      : {
          'progress': progressJson(s.preg!),
          'basis': s.preg!.basis.name,
          'checks': [for (final p in s.preg!.checks) p.toJson()],
          'bleeding': [for (final l in s.preg!.bleeding) l.toJson()],
          'moves': [for (final m in s.preg!.moves) m.toJson()],
        },
  'asha': [for (final a in s.asha) a.toJson()],
};

AppData readData(Json j) => AppData.fromLists((k) {
  final rows = [for (final x in (j[k.name] ?? const <Object?>[]) as List) x as Json];
  return switch (k) {
    Kind.profiles => rows.map(Profile.fromJson).toList(),
    Kind.periods => rows.map(Period.fromJson).toList(),
    Kind.logs => rows.map(DayLog.fromJson).toList(),
    Kind.items => rows.map(KitItem.fromJson).toList(),
    Kind.plans => rows.map(Plan.fromJson).toList(),
    Kind.checkins => rows.map(CheckIn.fromJson).toList(),
    Kind.routines => rows.map(RoutineItem.fromJson).toList(),
    Kind.ticks => rows.map(RoutineTick.fromJson).toList(),
    Kind.movements => rows.map(MovementNote.fromJson).toList(),
    Kind.visits => rows.map(Visit.fromJson).toList(),
    Kind.ashaLog => rows.map(AshaEntry.fromJson).toList(),
    Kind.asks => rows.map(AskItem.fromJson).toList(),
    _ => const [],
  };
});

void main() {
  final cases = (jsonDecode(File('test/domain/d5/fixture.json').readAsStringSync()) as List).cast<Json>();

  test('answers as the web app does', () {
    for (final (i, c) in cases.indexed) {
      final input = c['in']! as Json;
      final out = c['out']! as Json;
      final data = readData(input['data']! as Json);
      final p = data.profiles.first;
      final today = input['today']! as String;
      final o = input['options']! as Json;
      bool on(String key) => o[key]! as bool;
      final co = input['careOptions']! as Json;
      final rows = [for (final x in input['rows']! as List) TighteningRow.fromJson(x as Json)];
      final now = input['now']! as int;
      final age = input['ageDays'] as int?;
      final seen = switch (input['seen']) {
        final String s => Alert.values.byName(s),
        _ => null,
      };
      List<Json> json(List<TighteningRow> list) => [for (final r in list) r.toJson()];

      final answer = <String, Object? Function()>{
        'summary': () => summaryJson(
          doctorSummary(
            data,
            p,
            today,
            SummaryOptions(
              measures: on('measures'),
              notes: on('notes'),
              intimacy: on('intimacy'),
              list: on('list'),
              signs: on('signs'),
              signWeight: on('signWeight'),
              signWaist: on('signWaist'),
              pill: on('pill'),
              peri: on('peri'),
              cup: on('cup'),
              contra: on('contra'),
            ),
          ),
        ),
        'care': () => careJson(
          careSummary(
            data,
            p,
            today,
            CareOptions(
              visits: co['visits']! as bool,
              preg: co['preg']! as bool,
              moves: co['moves']! as bool,
              asha: co['asha']! as bool,
              hidden: (co['hidden']! as List).cast(),
            ),
          ),
        ),
        'checks': () => [
          for (final w in checkWindows(input['lmp']! as String, data.plans, today))
            obj({'slot': w.slot.name, 'from': w.from, 'to': w.to, 'plan': w.plan?.toJson(), 'passed': w.passed}),
        ],
        'stage': () => movementStage(age).name,
        'rowsAlert': () => rowsAlert(rows, now)?.name,
        'alert': () => contractionAlert(rows, now, age, seen)?.name,
        'higher': () => higherAlert(seen, rowsAlert(rows, now))?.name,
        'start': () => json(startRow(rows, now)),
        'stop': () => json(stopRow(rows, now)),
        'undo': () => json(undoTap(rows)),
        'running': () => running(rows),
        'span': () => span(now),
      };
      expect(out.keys.where((k) => !answer.containsKey(k)), isEmpty);
      for (final e in answer.entries) {
        expect(e.value(), equals(out[e.key]), reason: 'case $i, ${e.key}: ${jsonEncode(input)}');
      }
    }
  });

  test('the cases reach every kind of answer', () {
    final outs = [for (final c in cases) c['out']! as Json];
    final summaries = [for (final o in outs) o['summary']! as Json];
    for (final key in ['range', 'peri', 'contra', 'listed', 'signs', 'lastStart']) {
      expect(summaries.map((s) => s[key] == null).toSet(), {true, false}, reason: key);
    }
    for (final key in ['rows', 'symptoms', 'medicines', 'mucus', 'cupTotals', 'temps', 'weights', 'notes', 'intimacy', 'flags']) {
      expect(summaries.map((s) => (s[key]! as List).isEmpty).toSet(), {true, false}, reason: key);
    }
    final signs = [for (final s in summaries) ?s['signs'] as Json?];
    for (final key in ['levels', 'weight', 'waist']) {
      expect(signs.map((s) => (s[key]! as List).isEmpty).toSet(), {true, false}, reason: key);
    }
    for (final key in ['visits', 'preg']) {
      expect(outs.map((o) => (o['care']! as Json)[key] == null).toSet(), {true, false}, reason: key);
    }
    expect(outs.map((o) => o['rowsAlert']).toSet(), {null, 'long', 'six', 'five'});
  });
}
