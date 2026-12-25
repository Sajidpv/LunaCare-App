/// Port of tests/unit/estimate.test.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/cycle/estimate.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';

const first = '2026-01-01';

void main() {
  group('estimate', () {
    test('handles no periods', () {
      final e = estimate([], profile);
      expect(e.confidence, Confidence.none);
      expect(forecast(e, '2026-06-01'), isNull);
    });

    test('uses priors with a single period', () {
      final one = [period(first)];
      (int, int) mh(Profile p) => (estimate(one, p).m, estimate(one, p).h);
      expect(mh(profile), (28, 7));
      expect(estimate(one, profile).confidence, Confidence.rough);
      expect(mh(profile.copyWith(typicalCycle: () => 35)), (35, 5));
      expect(mh(profile.copyWith(stage: Stage.firstPeriods)), (32, 7));
    });

    test('blends, then takes the median', () {
      (int, int, Confidence) of(List<int> lengths) {
        final e = estimate(cycles(first, lengths), profile);
        return (e.m, e.h, e.confidence);
      }

      expect(of([30]), (29, 4, Confidence.rough));
      expect(of([28, 30, 27]), (28, 2, Confidence.steady));
      expect(of([26, 34, 29, 41]), (32, 8, Confidence.irregular));
    });

    test('calls a spread of 9 steady and 10 irregular', () {
      expect(estimate(cycles(first, [25, 30, 34]), profile).confidence, Confidence.steady);
      expect(estimate(cycles(first, [25, 30, 35]), profile).confidence, Confidence.irregular);
    });

    test('uses only the last 6 usable cycles', () {
      final e = estimate(cycles(first, [60, 60, 28, 28, 28, 28, 28, 28]), profile);
      expect((e.n, e.m, e.spread), (6, 28, 0));
    });

    test('ignores out of range, excluded and pregnancy intervals', () {
      expect(estimate(cycles(first, [14, 91]), profile).n, 0);
      expect(estimate(cycles(first, [15, 90]), profile).lengths, [15, 90]);

      final periods = cycles(first, [28, 40, 28]);
      periods[1] = periods[1].copyWith(excludeCycle: () => true);
      expect(estimate(periods, profile).lengths, [28, 28]);

      final list = cycles(first, [28, 30, 29]);
      final after = profile.copyWith(pastPregnancies: [PastPregnancy(from: list[1].start, to: list[2].start)]);
      expect(estimate(list, after).lengths, [29]);
    });

    test('lets "always use my own numbers" win', () {
      final p = profile.copyWith(typicalCycle: () => 40, alwaysUseTypical: true);
      expect(estimate(cycles(first, [28, 28, 28]), p).m, 40);
    });

    test('takes period length from recorded ends', () {
      expect(estimate([period(first, null)], profile).p, 5);
      expect(estimate([period(first, null)], profile.copyWith(typicalPeriod: () => 14)).p, 10);
      expect(estimate(cycles(first, [28], 3), profile).p, 3);
    });
  });

  group('forecast', () {
    test('starts today when late and counts later centres from there', () {
      final e = estimate([period(first)], profile); // m 28, h 7
      final today = addDays(first, 40);
      final f = forecast(e, today)!;
      expect(f.late, isTrue);
      expect((f.windows[0].center, f.windows[0].from, f.windows[0].to), (today, today, addDays(today, 7)));
      expect(f.windows[1].center, addDays(today, 28));
      expect(forecast(e, addDays(first, 35))!.late, isFalse);
    });

    test('never starts the first window before day 15', () {
      final e = estimate([period(first)], profile.copyWith(typicalCycle: () => 18));
      expect(forecast(e, first)!.windows[0].from, addDays(first, 15));
    });

    test('widens with distance and limits how far ahead it looks', () {
      final steady = estimate(cycles(first, [28, 28, 28]), profile);
      expect((steady.h, steady.p, steady.m), (2, 5, 28));
      final f = forecast(steady, steady.lastStart!)!;
      expect(f.windows.map((w) => w.h), [2, 3, 4, 4, 5, 5]);

      final wide = estimate([period(first)], profile);
      expect(forecast(wide, first)!.windows, hasLength(2));
      expect(forecast(wide.copyWith(m: 15), first)!.windows, hasLength(1));
    });

    test('gives nothing after more than 90 days', () {
      final e = estimate([period(first)], profile);
      expect(forecast(e, addDays(first, 90)), isNotNull);
      expect(forecast(e, addDays(first, 91)), isNull);
    });
  });
}
