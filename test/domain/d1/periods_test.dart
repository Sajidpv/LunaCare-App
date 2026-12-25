/// Port of tests/unit/periods.test.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/cycle/periods.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';

SavePlan plan(List<Period> existing, Period candidate, [CloseAnswer? tooClose]) =>
    planSave(existing, candidate, today: '2026-12-22', periodLength: 5, tooClose: tooClose);

PeriodSave saved(SavePlan p, {bool merge = false}) {
  expect(p, isA<PeriodSave>());
  expect((p as PeriodSave).merge, merge);
  return p;
}

void refused(SavePlan p, SaveError reason) => expect((p as SaveRefused).reason, reason);

void main() {
  group('saving periods', () {
    test('saves a plain period', () {
      final r = saved(plan([], period('2026-03-01')));
      expect(r.closed, isEmpty);
      expect(r.removeIds, isEmpty);
    });

    test('proposes a merge for overlapping ranges', () {
      final r = saved(plan([period('2026-03-01')], period('2026-03-04')), merge: true);
      expect((r.period.id, r.period.start, r.period.end), ('per-2026-03-01', '2026-03-01', '2026-03-08'));
      expect(r.removeIds, isEmpty);
    });

    test('merges with one clear day but not two', () {
      saved(plan([period('2026-03-01')], period('2026-03-07')), merge: true);
      expect(plan([period('2026-03-01')], period('2026-03-08')), isA<TooClose>());
    });

    test('merges on both sides', () {
      final r = saved(plan([period('2026-03-01', 3), period('2026-03-09', 3)], period('2026-03-05', 3)), merge: true);
      expect((r.period.start, r.period.end), ('2026-03-01', '2026-03-11'));
      expect(r.removeIds, ['per-2026-03-09']);
    });

    test('asks when starts are under 15 days apart', () {
      final first = [period('2026-03-01')];
      expect(plan(first, period('2026-03-15')), isA<TooClose>());
      saved(plan(first, period('2026-03-16')));
      saved(plan(first, period('2026-03-12'), CloseAnswer.separate));
      final same = saved(plan(first, period('2026-03-12'), CloseAnswer.same), merge: true);
      expect((same.period.start, same.period.end), ('2026-03-01', '2026-03-16'));
    });

    test('does not ask again when only the end of a separate period is edited', () {
      final list = [period('2026-03-01'), period('2026-03-12')];
      saved(plan(list, list[1].copyWith(end: () => '2026-03-13')));
    });

    test('closes an open period when a later one starts', () {
      final r = saved(plan([period('2026-03-01', null)], period('2026-03-29', null)));
      expect(r.closed.single.end, '2026-03-05');

      final still = period('2026-03-01', null).copyWith(bleedThrough: () => '2026-03-12');
      final s = saved(plan([still], period('2026-03-17', null)));
      expect(s.closed.single.end, '2026-03-12');
      expect(s.closed.single.bleedThrough, isNull);
    });

    test('keeps the two apart, but never ends before the start', () {
      final short = saved(plan([period('2026-03-01', null)], period('2026-03-06', null), CloseAnswer.separate));
      expect(short.closed.single.end, '2026-03-03');
    });

    test('closes a back-dated open period that has a later one', () {
      expect(saved(plan([period('2026-03-29')], period('2026-03-01', null))).period.end, '2026-03-05');
    });

    test('rejects future, reversed and over-long periods', () {
      refused(plan([], period('2026-12-23', null)), SaveError.future);
      refused(plan([], period('2026-12-20', 5)), SaveError.future);
      refused(plan([], period('2026-03-05', null).copyWith(end: () => '2026-03-04')), SaveError.endBeforeStart);
      saved(plan([], period('2026-03-01', 30)));
      refused(plan([], period('2026-03-01', 31)), SaveError.tooLong);
      refused(plan([period('2026-03-01', 20)], period('2026-03-15', 20)), SaveError.tooLong);
    });

    test('ignores other profiles', () {
      saved(plan([period('2026-03-01').copyWith(profileId: 'other')], period('2026-03-02')));
    });
  });

  test('a new start close to the last end is proposed as a merge, never stored twice', () {
    for (final start in ['2026-06-05', '2026-06-06', '2026-06-07']) {
      final p = planSave([period('2026-06-01', 5)], Period(id: 'new', profileId: 'p1', start: start), today: start, periodLength: 5);
      expect(p, isA<PeriodSave>().having((s) => s.merge, 'merge', true), reason: start);
    }
  });
}
