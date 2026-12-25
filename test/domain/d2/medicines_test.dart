/// The medicine, pill pack and symptom parts of tests/unit/modes.test.ts and pregcare.test.ts.
/// What records a dose (daily.ts) is package D4's; the file checks are D3's.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/ics.dart';
import 'package:lunacare/domain/kit.dart';
import 'package:lunacare/domain/medicines.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/movement.dart';
import 'package:lunacare/domain/symptoms.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';

const pack = KitItem(
  id: 'm1',
  profileId: 'p1',
  kind: ItemKind.medicine,
  name: 'Pill',
  times: ['09:00'],
  when: Schedule.pack,
  purpose: Purpose.contraception,
  start: '2026-12-01',
  pack: Pack(type: PackType.p21),
  stock: 21,
);
const medicine = KitItem(id: 'i1', profileId: 'p1', kind: ItemKind.medicine, name: 'Tablet A', times: ['09:00']);

AppData empty() => AppData.fromLists((_) => const []);

void main() {
  group('pill packs', () {
    test('is due on days 1 to 21 of 28', () {
      final days = ['2026-12-01', '2026-12-21', '2026-12-22', '2026-12-28', '2026-12-29'];
      expect([for (final d in days) packDay(pack, d)], [1, 21, 22, 28, 1]);
      expect([for (final d in days) dueOn(pack, d, false)], [true, true, false, false, true]);
      expect(dueOn(pack, '2026-11-30', false), isFalse);
      expect(dueOn(pack.copyWith(pack: () => const Pack(type: PackType.p28, inactive: 7)), '2026-12-25', false), isTrue);
      expect(nextDue(pack, '2026-12-23'), '2026-12-29');
      expect(dueOn(pack.copyWith(start: () => '2026-12-25'), '2026-12-25', false), isTrue);
    });

    test('asks about yesterday only when due and unmarked', () {
      final data = empty().copyWith(items: [pack]);
      expect(unmarkedPill(data, pack, '2026-12-10'), '2026-12-09');
      expect(unmarkedPill(data, pack, '2026-12-24'), isNull);
      final marked = data.copyWith(logs: [log('2026-12-09').copyWith(doses: const [Dose(itemId: 'm1', time: '09:00')])]);
      expect(unmarkedPill(marked, pack, '2026-12-10'), isNull);
    });

    test('exports one event per pack for 21 days, six packs, with stable ids', () {
      final events = medicineEvents(pack, '2026-12-10', 'Reminder');
      expect(events, hasLength(6));
      expect((events[0].start, events[0].rrule), ('2026-12-10', 'FREQ=DAILY;COUNT=12'));
      expect((events[1].start, events[1].rrule), ('2026-12-29', 'FREQ=DAILY;COUNT=21'));
      expect([for (final e in events) RegExp(r'-(\d+)@').firstMatch(e.uid)![1]], ['1', '2', '3', '4', '5', '6']);
      expect(medicineEvents(pack, '2026-12-29', 'x')[0].uid, events[1].uid);
      expect(medicineEvents(pack.copyWith(pack: () => const Pack(type: PackType.continuous)), '2026-12-10', 'x')[0].rrule, 'FREQ=DAILY');
    });
  });

  group('medicines', () {
    test('is due by its schedule and only between its dates', () {
      expect(dueOn(medicine, today, false), isTrue);
      expect(dueOn(medicine.copyWith(when: () => Schedule.weekdays, days: () => [2]), today, false), isTrue); // a Tuesday
      expect(dueOn(medicine.copyWith(when: () => Schedule.weekdays, days: () => [3]), today, false), isFalse);
      final third = medicine.copyWith(when: () => Schedule.interval, every: () => 3, start: () => '2026-12-19');
      expect([dueOn(third, today, false), dueOn(third, addDays(today, 1), false)], [true, false]);
      expect(nextDue(third, addDays(today, 1)), '2026-12-25');
      expect(dueOn(medicine.copyWith(when: () => Schedule.period), today, false), isFalse);
      expect(dueOn(medicine.copyWith(when: () => Schedule.asNeeded), today, true), isFalse);
      expect(dueOn(medicine.copyWith(end: () => '2026-12-21'), today, false), isFalse);
      expect(dueOn(medicine.copyWith(start: () => '2026-12-23'), today, false), isFalse);
    });

    test('keeps the history newest first, and knows when stock is low', () {
      final data = empty().copyWith(
        logs: [
          log('2026-12-20').copyWith(doses: const [Dose(itemId: 'i1', time: '09:00')]),
          log(today).copyWith(doses: const [Dose(itemId: 'i1', time: '09:00', at: '09:05'), Dose(itemId: 'i1', time: '21:00')]),
        ],
      );
      expect([for (final x in doseHistory(data, medicine)) (x.date, x.dose.time)], [(today, '21:00'), (today, '09:00'), ('2026-12-20', '09:00')]);
      expect(isLow(medicine.copyWith(stock: () => 4, lowAt: () => 4)), isTrue);
      expect(isLow(medicine.copyWith(stock: () => 5, lowAt: () => 4)), isFalse);
      expect(isLow(medicine), isFalse);
    });

    test('exports repeat rules to the calendar, and none for as needed or ended', () {
      String ics(KitItem item) => buildIcs(medicineEvents(item, today, 'Reminder'), DateTime.utc(1970));
      final weekly = medicine.copyWith(when: () => Schedule.weekdays, days: () => [1, 4]);
      expect(ics(weekly), contains('RRULE:FREQ=WEEKLY;BYDAY=MO,TH'));
      expect(ics(weekly), contains('DTSTART:20261224T090000'));
      final third = medicine.copyWith(when: () => Schedule.interval, every: () => 3, start: () => '2026-12-20', end: () => '2027-01-10');
      expect(ics(third), contains('RRULE:FREQ=DAILY;INTERVAL=3;UNTIL=20270110T235959'));
      expect(medicineEvents(medicine.copyWith(when: () => Schedule.asNeeded), today, 'x'), isEmpty);
      expect(medicineEvents(medicine.copyWith(end: () => '2026-01-01'), today, 'x'), isEmpty);
      expect(ics(medicine), isNot(contains('Tablet')));
    });
  });

  group('the longer symptom list', () {
    Map<String, String> words(String lang) => (jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map).cast();
    final en = words('en'), ml = words('ml');

    test('puts every symptom in exactly one group, named in both languages', () {
      final grouped = [for (final g in symptomGroups.values) ...g];
      expect(grouped, unorderedEquals(SymptomId.values));
      for (final id in SymptomId.values) {
        for (final d in [en, ml]) {
          expect(d['symptom.${id.name}'], isNotEmpty, reason: id.name);
        }
      }
    });

    test('finds by other words in both languages', () {
      List<SymptomId> find(String text, Map<String, String> d) =>
          search(text, SymptomId.values, (s) => [d['symptom.${s.name}']!, d['symptom.alias.${s.name}'] ?? '']);
      expect(find(' Hot Flash', en), [SymptomId.hotFlush]);
      expect(find('thalavedana', ml), [SymptomId.headache]);
      // A vowel sign typed as two parts is the same letter.
      expect(fold('\u0D15\u0D46\u0D3E'), fold('\u0D15\u0D4A'));
    });

    test('keeps a short list of 8, the most used first', () {
      final logs = [log('2026-12-20').copyWith(symptoms: [SymptomId.itching])];
      expect(shortList(logs, today, false, false), [SymptomId.itching, ...SymptomId.values.take(7)]);
      expect(shortList([], today, true, false).take(4), periFirst);
    });
  });

  test('rupees are read and written as in India', () {
    expect([parseRupees('₹ 1,234.5'), parseRupees('0.29'), parseRupees('12.345'), parseRupees('-1'), parseRupees('12345678')], [123450, 29, null, null, null]);
    expect(
      [for (final p in [0, 50, 24000, 100000, 1234567890, 100005, -500]) formatRupees(p)],
      ['₹0', '₹0.5', '₹240', '₹1,000', '₹1,23,45,678.9', '₹1,000.05', '₹-5'],
    );
  });

  test('month totals cross a year', () {
    expect(monthBefore('2027-01-15', 2), '2026-11');
    final totals = monthTotals(sample().purchases, today);
    expect(totals.map((t) => t.month), ['2026-07', '2026-08', '2026-09', '2026-10', '2026-11', '2026-12']);
    expect(totals.map((t) => t.paise), [0, 0, 0, 24000, 0, 0]);
  });

  test('the plans add up', () {
    expect(plans.values.map((p) => p.length), [7, 7]);
    expect(aerobicMinutes(PlanLevel.beginner), 35);
  });
}
