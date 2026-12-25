/// Port of tests/unit/status.test.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/cycle/status.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';

const start = '2026-06-01';
String day(int n) => addDays(start, n);
String kind(List<Period> periods, String today, [Profile p = profile]) => status(periods, p, today).kind;

void main() {
  group('status', () {
    test('reports pregnancy first', () {
      final p = profile.copyWith(
        stage: Stage.pregnant,
        pregnancy: () => PregnancyInfo(basis: PregnancyBasis.lmp, date: start, startedOn: day(40)),
      );
      final s = status([period(start, null)], p, day(101)) as PregnantStatus;
      expect((s.progress!.week, s.progress!.day), (14, 3));
    });

    test('reports no periods', () => expect(kind([], start), 'none'));

    test('switches from bleeding to confirmEnd after day 10', () {
      final open = [period(start, null)];
      expect(status(open, profile, day(9)), isA<BleedingStatus>().having((s) => s.day, 'day', 10));
      expect(kind(open, day(10)), 'confirmEnd');
    });

    test('extends bleeding after "Still bleeding"', () {
      final open = [period(start, null).copyWith(bleedThrough: () => day(12))];
      expect(kind(open, day(13)), 'bleeding');
      expect(kind(open, day(14)), 'confirmEnd');
    });

    final one = [period(start)]; // m 28, h 7: window days 21–35

    test('moves through upcoming, due and late', () {
      final up = status(one, profile, day(20)) as UpcomingStatus;
      expect((up.daysUntil, up.rough), (1, true));
      expect(kind(one, day(21)), 'due');
      expect(kind(one, day(35)), 'due');
      final late = status(one, profile, day(36)) as LateStatus;
      expect((late.days, late.rough), (8, true));
    });

    test('lapses after more than 90 days', () {
      expect(kind(one, day(90)), 'late');
      expect(status(one, profile, day(91)), const LapsedStatus(91));
    });

    test('restarts after a pregnancy', () {
      final p = profile.copyWith(pastPregnancies: [PastPregnancy(from: start, to: day(200))]);
      expect(kind(one, day(210), p), 'none');
      expect(kind([...one, period(day(220))], day(225), p), 'upcoming');
    });

    test('is not rough with three usable cycles', () {
      final list = cycles('2026-01-01', [28, 28, 28]);
      expect(status(list, profile, addDays(list.last.start, 10)), isA<UpcomingStatus>().having((s) => s.rough, 'rough', false));
    });

    // The start button must never show while today is inside a logged period.
    test('stays on the period day when the logged end is today or later', () {
      final endsToday = [period(start, 5)];
      expect(status(endsToday, profile, day(4)), isA<BleedingStatus>().having((s) => s.day, 'day', 5));
      expect(status([period(start, 8)], profile, day(3)), isA<BleedingStatus>().having((s) => s.day, 'day', 4));
      expect(kind(endsToday, day(5)), 'upcoming');
    });
  });
}
