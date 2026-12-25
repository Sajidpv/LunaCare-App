/// Compares every rule with the web app's own answers (fixture.json, made by gen_fixture.mjs).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/cycle/chance.dart';
import 'package:lunacare/domain/cycle/clash.dart';
import 'package:lunacare/domain/cycle/estimate.dart';
import 'package:lunacare/domain/cycle/flags.dart';
import 'package:lunacare/domain/cycle/gap.dart';
import 'package:lunacare/domain/cycle/method.dart';
import 'package:lunacare/domain/cycle/patterns.dart';
import 'package:lunacare/domain/cycle/periods.dart';
import 'package:lunacare/domain/cycle/pregnancy.dart';
import 'package:lunacare/domain/cycle/status.dart';
import 'package:lunacare/domain/first_period.dart';
import 'package:lunacare/domain/health.dart';
import 'package:lunacare/domain/models.dart';

typedef Json = Map<String, Object?>;

/// As JSON.stringify: an absent field is left out.
Json obj(Map<String, Object?> m) => {
  for (final e in m.entries)
    if (e.value != null) e.key: e.value,
};

Json estimateJson(Estimate e) => obj({
  'n': e.n,
  'lengths': e.lengths,
  'm': e.m,
  'h': e.h,
  'p': e.p,
  'spread': e.spread,
  'confidence': e.confidence.name,
  'lastStart': e.lastStart,
  'noDates': e.noDates ? true : null,
});
Json windowJson(ForecastWindow w) => {'k': w.k, 'center': w.center, 'h': w.h, 'from': w.from, 'to': w.to};
Json? forecastJson(Forecast? f) => f == null ? null : {'late': f.late, 'windows': f.windows.map(windowJson).toList()};
Json progressJson(PregnancyProgress p) => {
  'lmp': p.lmp,
  'dueDate': p.dueDate,
  'ageDays': p.ageDays,
  'week': p.week,
  'day': p.day,
  'valid': p.valid,
  'contactHospital': p.contactHospital,
};

Json statusJson(Status s) => {
  'kind': s.kind,
  ...switch (s) {
    PregnantStatus(:final progress) => {'progress': progress == null ? null : progressJson(progress)},
    BleedingStatus(:final day, :final period) => {'day': day, 'period': period.toJson()},
    ConfirmEndStatus(:final period) => {'period': period.toJson()},
    LapsedStatus(:final days) => {'days': days},
    LateStatus(:final days, :final rough) => {'days': days, 'rough': rough},
    DueStatus(:final window, :final rough) => {'window': windowJson(window), 'rough': rough},
    UpcomingStatus(:final window, :final daysUntil, :final rough) => {'window': windowJson(window), 'daysUntil': daysUntil, 'rough': rough},
    NoPeriodsStatus() || BreakStatus() || NoDatesStatus() => const <String, Object?>{},
  },
};

Json clashJson(Clash c) => obj({
  'result': c.result.name,
  'range': c.range == null ? null : obj({'from': c.range!.from, 'to': c.range!.to, 'center': c.range!.center}),
});

Json chanceJson(Chance c) => switch (c) {
  ChanceHidden(:final reason) => {'show': false, 'reason': reason.name},
  ChanceShown() => {
    'show': true,
    'ovulation': c.ovulation,
    'from': c.from,
    'to': c.to,
    'rough': c.rough,
    'm': c.m,
    'cycleOnly': c.cycleOnly,
    'days': [for (var d = addDays(c.from, -2); d.compareTo(addDays(c.to, 2)) <= 0; d = addDays(d, 1)) c.on(d)?.name],
  },
};

Json flagJson(Flag f) => {'id': f.id.name, 'level': f.level.name, 'signature': f.signature};
Json reasonJson(Reason r) => obj({
  'id': r.id.name,
  'level': r.level.name,
  'dates': r.dates,
  'range': r.range == null ? null : [r.range!.$1, r.range!.$2],
});

Json saveJson(SavePlan s) => switch (s) {
  SaveRefused(:final reason) => {'kind': 'error', 'reason': reason.name},
  TooClose(:final other) => {'kind': 'tooClose', 'other': other.toJson()},
  PeriodSave(:final merge, :final period, :final closed, :final removeIds) => {
    'kind': merge ? 'merge' : 'save',
    'period': period.toJson(),
    'closed': [for (final p in closed) p.toJson()],
    'removeIds': removeIds,
  },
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

Json? methodJson(MethodNow? m) => m == null
    ? null
    : obj({
        'use': m.use.toJson(),
        'state': m.state.name,
        'period': m.period == PeriodKind.withBreak ? 'break' : m.period.name,
        'chance': m.chance.name,
        'break': m.breakWindow == null ? null : {'from': m.breakWindow!.from, 'to': m.breakWindow!.to},
      });

void main() {
  final cases = (jsonDecode(File('test/domain/d1/fixture.json').readAsStringSync()) as List).cast<Json>();

  test('answers as the web app does', () {
    for (final (i, c) in cases.indexed) {
      final input = c['in']! as Json;
      final out = c['out']! as Json;
      List<T> list<T>(String key, T Function(Json j) read) => [for (final x in input[key]! as List) read(x as Json)];
      final p = Profile.fromJson(input['profile']! as Json);
      final periods = list('periods', Period.fromJson);
      final logs = list('logs', DayLog.fromJson);
      final items = list('items', KitItem.fromJson);
      final today = input['today']! as String;
      final plan = input['plan']! as Json;
      final start = plan['start']! as String, end = plan['end']! as String;
      final data = AppData.fromLists(
        (k) => switch (k) {
          Kind.periods => periods,
          Kind.logs => logs,
          Kind.tightenings => list('tightenings', TighteningRun.fromJson),
          _ => const [],
        },
      );
      final est = estimate(periods, p);
      final answer = <String, Object? Function()>{
        'estimate': () => estimateJson(est),
        'usable': () => usableLengths(periods, p),
        'periodLength': () => periodLength(periods, p),
        'forecast': () => forecastJson(forecast(est, today)),
        'status': () => statusJson(status(periods, p, today, items)),
        'clash': () => clashJson(clash((start: start, end: end), periods, p, today)),
        'chance': () => chanceJson(chance(periods, p, today, logs)),
        'flags': () => flags(p, periods, logs, today).map(flagJson).toList(),
        'health': () {
          final h = health(data, p, today);
          return {'level': h.level.name, 'reasons': h.reasons.map(reasonJson).toList()};
        },
        'rules': () => [for (final r in checkedRules(p)) r.name],
        'save': () => saveJson(
          planSave(
            periods,
            Period.fromJson(input['candidate']! as Json),
            today: today,
            periodLength: est.p,
            tooClose: switch (input['tooClose']) {
              'same' => CloseAnswer.same,
              'separate' => CloseAnswer.separate,
              _ => null,
            },
          ),
        ),
        'gap': () {
          final g = longGap(p, periods, logs, today);
          return g == null ? null : {'from': g.from, 'to': g.to};
        },
        'yearWithout': () => yearWithout(p, periods, logs, today),
        'bleeding': () => bleedingDays(p, periods, logs),
        'patterns': () => [
          for (final x in symptomPatterns(p, periods, logs))
            {'symptom': x.symptom.name, 'fromDay': x.fromDay, 'toDay': x.toDay, 'inCycles': x.inCycles, 'ofCycles': x.ofCycles},
        ],
        'outlook': () => outlookJson(outlook(p, today)),
        'couldStart': () => couldStart(p, start, end, today),
        'method': () => methodJson(methodState(p, periods, today, items)),
        'stopped': () => stopPregnancy(p, today).toJson(),
        'progress': () => p.pregnancy == null ? null : progressJson(pregnancyProgress(p.pregnancy!, today)),
      };
      for (final e in answer.entries) {
        // A null in JavaScript's output is kept; undefined is absent. Both read as null here.
        expect(e.value(), equals(out[e.key]), reason: 'case $i, ${e.key}: ${jsonEncode(input)}');
      }
    }
  });

  test('the cases reach every kind of answer', () {
    Set<Object?> seen(Object? Function(Json out) read) => {for (final c in cases) read(c['out']! as Json)};
    expect(seen((o) => (o['status']! as Json)['kind']), hasLength(10));
    expect(seen((o) => (o['save']! as Json)['kind']), {'error', 'tooClose', 'save', 'merge'});
    expect({for (final c in cases) for (final f in (c['out']! as Json)['flags']! as List) (f as Json)['id']}, hasLength(greaterThanOrEqualTo(13)));
  });
}
