/// Port of tests/unit/flags.test.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/cycle/flags.dart';
import 'package:lunacare/domain/cycle/patterns.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';

const first = '2026-01-01';

List<Flag> run(List<Period> periods, {List<DayLog> logs = const [], Profile p = profile, String? today}) =>
    flags(p, periods, logs, today ?? addDays(periods.isEmpty ? first : periods.last.start, 6));
FlagLevel? level(List<Flag> list, FlagId id) => list.where((f) => f.id == id).firstOrNull?.level;

void main() {
  final teen = profile.copyWith(stage: Stage.firstPeriods);

  group('doctor flags', () {
    test('1: needs two of six intervals outside the range', () {
      FlagLevel? of(List<int> lengths, [Profile p = profile]) => level(run(cycles(first, lengths), p: p), FlagId.cycleLength);
      expect(of([23, 28]), isNull);
      expect(of([23, 39]), FlagLevel.mention);
      expect(of([24, 38]), isNull);
      expect(of([21, 45], teen), isNull);
      expect(of([20, 46], teen), FlagLevel.mention);
    });

    test('2: needs a spread over 9 across 4 intervals', () {
      FlagLevel? of(List<int> lengths) => level(run(cycles(first, lengths)), FlagId.variation);
      expect(of([25, 35, 30]), isNull);
      expect(of([25, 34, 30, 30]), isNull);
      expect(of([25, 35, 30, 30]), FlagLevel.mention);
    });

    test('3: more than 90 days without a period', () {
      FlagLevel? of(int days) => level(run([period(first)], today: addDays(first, days)), FlagId.noPeriod);
      expect(of(90), isNull);
      expect(of(91), FlagLevel.soon);
    });

    test('skips 1–3 with hormonal contraception', () {
      final list = cycles(first, [20, 45, 20, 45]);
      expect(run(list, p: profile.copyWith(hormonal: true), today: addDays(list.last.start, 120)), isEmpty);
    });

    test('4: long bleeding', () {
      FlagLevel? of(List<Period> list, [Profile p = profile]) => level(run(list, p: p), FlagId.longBleeding);
      expect(of([period(first, 8)]), isNull);
      expect(of([period(first, 9)]), FlagLevel.mention);
      expect(of([period(first, 9), period('2026-01-29', 9)]), FlagLevel.soon);
      expect(of([period(first, 8)], teen), FlagLevel.mention);
      expect(of([period(first, null).copyWith(bleedThrough: () => addDays(first, 8))]), FlagLevel.mention);
    });

    test('5: soaking in the last two cycles', () {
      final list = cycles(first, [28, 28]);
      FlagLevel? of(String date) => level(run(list, logs: [log(date).copyWith(soaking: () => true)]), FlagId.soaking);
      expect(of(list[1].start), FlagLevel.soon);
      expect(of(list[0].start), isNull);
    });

    test('6: severe pain in two of the last three cycles', () {
      final list = cycles(first, [28, 28, 28]);
      DayLog pain(int i) => log(list[i].start).copyWith(pain: () => 3);
      FlagLevel? of(List<DayLog> logs) => level(run(list, logs: logs), FlagId.severePain);
      expect(of([pain(3)]), isNull);
      expect(of([pain(0), pain(3)]), isNull);
      expect(of([pain(1), pain(3)]), FlagLevel.mention);
    });

    test('7: spotting outside periods on three days', () {
      final list = [period(first)];
      DayLog spot(int n) => log(addDays(first, n)).copyWith(flow: () => Flow.spotting);
      final today = addDays(first, 30);
      FlagLevel? of(List<DayLog> logs, [String? on]) => level(run(list, logs: logs, today: on ?? today), FlagId.spotting);
      expect(of([spot(10), spot(11)]), isNull);
      expect(of([spot(1), spot(10), spot(11)]), isNull);
      expect(of([spot(10), spot(11), spot(12)]), FlagLevel.mention);
      expect(of([spot(10), spot(11), spot(12)], addDays(first, 75)), isNull);
    });

    test('8: any bleeding during pregnancy', () {
      final p = profile.copyWith(
        stage: Stage.pregnant,
        pregnancy: () => const PregnancyInfo(basis: PregnancyBasis.lmp, date: first, startedOn: '2026-02-01'),
      );
      DayLog bleed(String date, Flow flow) => log(date).copyWith(flow: () => flow);
      expect(level(run([], logs: [bleed('2026-03-01', Flow.spotting)], p: p, today: '2026-03-02'), FlagId.pregnancyBleeding), FlagLevel.now);
      expect(run([], logs: [bleed('2026-01-15', Flow.medium)], p: p, today: '2026-03-02'), isEmpty);
      expect(run([period(first)], p: p, today: '2026-08-01'), isEmpty);
    });

    test('brings a dismissed flag back only when its data changes', () {
      final found = run([period(first, 9)]);
      final dismissed = {'flag:longBleeding': found[0].signature};
      expect(visibleFlags(found, dismissed), isEmpty);
      expect(visibleFlags(run([period(first, 9), period('2026-01-29', 9)]), dismissed), hasLength(1));
    });
  });

  test('symptom patterns: a symptom seen in at least two cycles, by cycle day', () {
    final list = cycles(first, [28, 28, 28]);
    DayLog cramps(int i, int n) => log(addDays(list[i].start, n)).copyWith(symptoms: [SymptomId.cramps]);
    final logs = [cramps(0, 0), cramps(0, 1), cramps(0, 27), cramps(1, 0), cramps(1, 1)];
    expect(symptomPatterns(profile, list, logs), const [
      SymptomPattern(symptom: SymptomId.cramps, fromDay: 1, toDay: 2, inCycles: 2, ofCycles: 3),
    ]);
    expect(symptomPatterns(profile, list, logs.sublist(0, 2)), isEmpty);
  });
}
