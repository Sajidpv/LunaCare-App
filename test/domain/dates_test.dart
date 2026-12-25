import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/models.dart';

void main() {
  test('handles leap days and year boundaries', () {
    expect(addDays('2028-02-28', 1), '2028-02-29');
    expect(addDays('2027-02-28', 1), '2027-03-01');
    expect(addDays('2026-12-31', 1), '2027-01-01');
    expect(diffDays('2027-01-01', '2026-01-01'), 365);
    expect(addMonths('2026-01-31', 1), '2026-02-28');
    expect(addMonths('2026-11-30', 3), '2027-02-28');
    expect(addMonths('2026-05-31', -1), '2026-04-30');
  });

  test('is unaffected by DST weeks', () {
    for (final start in ['2026-03-07', '2026-03-28', '2026-10-24', '2026-10-31']) {
      expect(diffDays(addDays(start, 7), start), 7);
      expect(addDays(addDays(start, 1), 1), addDays(start, 2));
    }
  });

  test('round trips 10,000 days', () {
    final first = toDay('2000-01-01');
    var previous = '';
    for (var d = first; d < first + 10000; d++) {
      final iso = fromDay(d);
      expect(toDay(iso), d);
      expect(iso.compareTo(previous), greaterThan(0));
      previous = iso;
    }
  });

  test('rejects impossible dates', () {
    for (final bad in ['2026-02-29', '2026-13-01', '2026-1-1', '', 20260101]) {
      expect(isISODate(bad), isFalse);
    }
  });

  test('uses the local calendar day', () {
    expect(todayLocal(DateTime(2026, 12, 31, 23, 59)), '2026-12-31');
    expect(todayLocal(DateTime(2027)), '2027-01-01');
    expect(msUntilLocalMidnight(DateTime(2026, 6, 1, 23)), 3600000);
    expect(weekday('2026-12-22'), 2);
    expect(weekday('1969-12-31'), 3);
  });

  test('prints dates as the web app did', () {
    final rows = jsonDecode(File('test/fixtures/dates.json').readAsStringSync()) as List;
    for (final [lang as String, style as String, from as String, to as String?, want as String] in rows.cast<List<Object?>>()) {
      final l = Lang.values.byName(lang);
      final got = style == 'time'
          ? formatTime(from, l)
          : to == null
          ? formatDate(from, l, DateStyle.values.byName(style))
          : intlRange(from, to, l, DateStyle.values.byName(style));
      expect(got, want, reason: '$lang $style $from $to');
    }
    expect(formatRange('2026-12-31', '2027-01-04', Lang.en), '31 December – 4 January');
  });
}
