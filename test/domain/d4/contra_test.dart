/// The part of tests/unit/contra.test.ts that is about contra.ts and family.ts. The engine is
/// in d1, the summary in d5, the backup in d3, the words in words_test.dart.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/contra.dart';
import 'package:lunacare/domain/cycle/method.dart';
import 'package:lunacare/domain/family.dart';
import 'package:lunacare/domain/gates.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';
final earlier = cycles('2026-06-30', [28, 28, 28, 28, 28]); // last start 2026-11-17

MethodUse mk(MethodId method, [String start = '2026-01-01']) => MethodUse(id: method.name, method: method, start: start);
Profile using(MethodUse u) => profile.copyWith(
  contra: () => Contra(uses: [u], show: true),
  hormonal: hormonalMethods.contains(u.method),
);
DayLog unprotected(String date) => log(date).copyWith(intimacy: () => Intimacy.unprotected);

void main() {
  test('the line for an injection that is late', () {
    expect(methodLine(mk(MethodId.injection), MethodPhase.late)!.key, 'contra.shotLate');
  });

  test('clamps three months to the month end', () {
    expect(contraDates(mk(MethodId.injection, '2026-11-30').copyWith(shots: () => ['2026-11-30']), today).first.date, '2027-02-28');
  });

  test('asks to be reminded again at each step', () {
    final u = mk(MethodId.injection, '2026-09-01').copyWith(shots: () => ['2026-09-01'], kind: () => MethodKind.antara);
    expect({
      for (final d in ['2026-11-17', '2026-11-28', '2026-12-01']) contraDates(u, d).first.signature,
    }, hasLength(3));
  });

  test('keeps one method at a time and writes the hormonal flag', () {
    final first = setMethod(profile, mk(MethodId.implant));
    final next = setMethod(first, mk(MethodId.condom, '2026-06-01'));
    expect((first.hormonal, next.hormonal), (true, false));
    expect(next.contra!.uses.map((u) => u.end), ['2026-06-01', null]);
    expect(currentUse(stopMethod(next, today)), isNull);
  });

  group('after unprotected sex (§5)', () {
    AppData data([List<DayLog>? logs, List<Period>? periods]) => sample().copyWith(periods: periods ?? earlier, logs: logs ?? [unprotected('2026-12-20')]);

    test('what to say by the day', () {
      expect([0, 3, 4, 5, 6].map(ecStep), [
        (step: EcStep.soon, lastDay: false),
        (step: EcStep.soon, lastDay: true),
        (step: EcStep.maybe, lastDay: false),
        (step: EcStep.maybe, lastDay: true),
        (step: EcStep.over, lastDay: false),
      ]);
    });

    test('is hidden where a method covers it, and when trying', () {
      bool applies(Profile p) => worryApplies(p, methodState(p, const [], today), today);
      expect(applies(profile), isTrue);
      expect(applies(using(mk(MethodId.condom))), isTrue);
      for (final id in [MethodId.ius, MethodId.implant, MethodId.copper]) {
        expect(applies(using(mk(id))), isFalse);
      }
      expect(applies(using(mk(MethodId.sterilM).copyWith(confirmed: () => '2026-05-01'))), isFalse);
      expect(applies(using(mk(MethodId.injection, '2026-12-01'))), isFalse);
      expect(applies(using(mk(MethodId.injection))), isTrue);
      expect(applies(profile.copyWith(contra: () => const Contra(uses: [], show: false, trying: true))), isFalse);
    });

    test('dates the test from the next likely period, else 21 days on', () {
      // A steady forecast: 2026-11-17 + 28 = 2026-12-15, already past the sex, so 21 days.
      expect(afterSex(data(), profile, today)!.testFrom, '2027-01-10');
      expect(afterSex(data([unprotected('2026-12-10')]), profile, today)!.testFrom, '2026-12-16');
      expect(afterSex(data(null, []), profile, today)!.testFrom, '2027-01-10');
      final pill = data([unprotected('2026-12-10').copyWith(ec: () => EcKind.pill)]);
      expect(afterSex(pill, profile, today)!.testFrom, '2026-12-31');
    });

    test('is ended by a period, not by spotting', () {
      final spotted = data([log('2026-12-10').copyWith(sex: () => const SexNote(broke: true)), log('2026-12-14').copyWith(flow: () => Flow.spotting)]);
      expect(afterSex(spotted, profile, today)!.spotting, isTrue);
      expect(afterSex(data([unprotected('2026-12-10')], [...earlier, period('2026-12-15')]), profile, today), isNull);
    });

    test('notices a pill not marked or skipped in the last 7 days', () {
      const pack = KitItem(
        id: 'pk',
        profileId: 'p1',
        kind: ItemKind.medicine,
        name: 'Pill',
        times: ['09:00'],
        when: Schedule.pack,
        purpose: Purpose.contraception,
        start: '2026-12-01',
        pack: Pack(type: PackType.p28),
      );
      final p = using(mk(MethodId.pillPop, '2026-12-01').copyWith(itemIds: () => ['pk']));
      DayLog taken(String day, {bool? skipped}) => log(day).copyWith(
        doses: [Dose(itemId: 'pk', time: '09:00', skipped: skipped)],
      );
      final week = [for (var i = 0; i < 7; i++) taken(addDays(today, -1 - i))];
      String? missed(List<DayLog> logs) => missedPill(sample().copyWith(items: [pack], logs: logs), p, today);
      expect(missed(week), isNull);
      expect(missed(week.sublist(1)), '2026-12-21');
      expect(missed([...week, taken(today, skipped: true)]), today);
    });
  });

  group('who sees it, and privacy (§9)', () {
    test('gates by age', () {
      expect(adultGate(profile.copyWith(birthYear: () => 2012), today), Gate.hidden);
      expect(adultGate(profile.copyWith(stage: Stage.firstPeriods), today), Gate.hidden);
      expect(adultGate(profile, today), Gate.ask);
      expect(adultGate(withContra(profile, adult: true), today), Gate.ok);
      expect(adultGate(profile.copyWith(birthYear: () => 1995), today), Gate.ok);
    });

    final p = using(mk(MethodId.pillPop)).copyWith(showIntimacy: true, birthYear: () => 1995);
    final noted = log('2026-09-02')
        .copyWith(intimacy: () => Intimacy.unprotected, sex: () => const SexNote(broke: true), ec: () => EcKind.pill, effects: () => [EffectId.fever]);
    final data = sample().copyWith(profiles: [p], logs: [noted]);

    test('says nothing of it in the family check', () {
      final said = [
        for (final r in familyCheck(data, (start: '2027-01-01', end: '2027-01-02'), today))
          r is ClashRow ? '${r.clash.result.name} ${r.clash.range}' : '${r.runtimeType}',
      ];
      expect(jsonEncode(said), isNot(matches(RegExp('method|pill|unprotected', caseSensitive: false))));
    });

    test('clears only sex notes', () {
      expect(withoutSexNotes(data.logs.first), log('2026-09-02').copyWith(effects: () => [EffectId.fever]));
    });
  });
}
