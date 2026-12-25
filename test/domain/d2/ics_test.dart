/// Port of tests/unit/ics.test.ts.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/ics.dart';

import '../../helpers/sample.dart';

final now = DateTime.utc(2026, 12, 22, 10);
int octets(String s) => utf8.encode(s).length;
String unfold(String s) => s.replaceAll('\r\n ', '');
const window = (from: '2026-12-28', to: '2026-12-31');

void main() {
  group('ics', () {
    test('folds Malayalam at 75 octets without splitting characters', () {
      final line = 'SUMMARY:${'തിങ്കൾ ഓർമ്മ ' * 20}';
      final parts = foldLine(line).split('\r\n');
      expect(parts.length, greaterThan(1));
      for (final part in parts) {
        expect(octets(part), lessThanOrEqualTo(75));
        expect(part, isNot(contains('\uFFFD')));
      }
      expect(unfold(foldLine(line)), line);
    });

    test('escapes text', () => expect(escapeText('a,b;c\\d\ne'), r'a\,b\;c\\d\ne'));

    test('writes an all-day event with an exclusive end and alarm', () {
      final text = buildIcs([expectedPeriodEvent('p1', window, 'Thinkal reminder')], now);
      expect(text, contains('UID:expected-p1@thinkal\r\n'));
      expect(text, contains('DTSTART;VALUE=DATE:20261228\r\n'));
      expect(text, contains('DTEND;VALUE=DATE:20270101\r\n'));
      expect(text, contains('DTSTAMP:20261222T100000Z\r\n'));
      expect(text, contains('TRIGGER:-P2D\r\n'));
      expect(text.replaceAll('\r\n', ''), isNot(contains('\n')));
    });

    test('writes daily floating-time medicine events', () {
      final text = buildIcs(medicineEvents(sample().items[0], '2026-12-22', 'Thinkal reminder'), now);
      expect(text, contains('DTSTART:20261222T090000\r\n'));
      expect(text, contains('RRULE:FREQ=DAILY\r\n'));
    });

    test('keeps UIDs stable and raises SEQUENCE', () {
      final event = expectedPeriodEvent('p1', window, 't');
      String read(String s, String key) => RegExp('$key:(.*)\r\n').firstMatch(s)![1]!;
      final a = buildIcs([event], now);
      final b = buildIcs([event], now.add(const Duration(minutes: 1)));
      expect(read(a, 'UID'), read(b, 'UID'));
      expect(int.parse(read(b, 'SEQUENCE')), greaterThan(int.parse(read(a, 'SEQUENCE'))));
    });
  });
}
