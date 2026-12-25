/// Port of tests/unit/clash.test.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/cycle/clash.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';

void main() {
  final list = cycles('2026-01-01', [28, 28, 28]); // m 28, h 2, p 5
  final last = list.last.start;
  String day(int n) => addDays(last, n);
  final today = day(10);
  ClashResult ask(int from, int to, [List<Period>? periods, String? now]) =>
      clash((start: day(from), end: day(to)), periods ?? list, profile, now ?? today).result;

  group('clash check', () {
    test('grades overlap', () {
      expect(ask(28, 28), ClashResult.likely); // single day on the centre
      expect(ask(26, 27), ClashResult.possible);
      expect(ask(33, 34), ClashResult.possible);
      expect(ask(15, 20), ClashResult.unlikely);
      expect(ask(40, 45), ClashResult.unlikely);
    });

    test('admits when it is too far to estimate', () => expect(ask(300, 302), ClashResult.tooFar));

    test('has no answer without data', () => expect(ask(20, 22, []), ClashResult.noData));

    test('counts an open period', () {
      final open = [...list.sublist(0, list.length - 1), period(last, null)];
      expect(ask(2, 3, open, day(1)), ClashResult.likely);
    });

    test('follows the shifted window when late', () {
      final now = day(40);
      expect(ask(40, 40, list, now), ClashResult.likely);
      expect(ask(68, 68, list, now), ClashResult.likely);
    });

    test('rejects reversed or past plans', () {
      expect(ask(30, 29), ClashResult.invalid);
      expect(ask(5, 9), ClashResult.invalid);
    });
  });
}
