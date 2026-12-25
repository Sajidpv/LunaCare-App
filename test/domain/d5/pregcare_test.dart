/// The part of tests/unit/pregcare.test.ts about pregnancy rules and the doctor summary. Weeks
/// are in d1, visits and medicines in d2, the backup in d3, the words in d4/words_test.dart.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/care_summary.dart';
import 'package:lunacare/domain/cycle/pregnancy.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/pregnancy/checks.dart';
import 'package:lunacare/domain/pregnancy/movements.dart';
import 'package:lunacare/domain/pregnancy/tightenings.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';
List<TighteningRow> at(List<int> seconds) => [for (final s in seconds) TighteningRow(s: s * 1000, e: (s + 30) * 1000)];

void main() {
  group('tightening alerts', () {
    const term = 270;
    test('warns at 121 seconds, not 120, also while running', () {
      expect(contractionAlert(const [TighteningRow(s: 0, e: 120000)], 0, term), isNull);
      expect(contractionAlert(const [TighteningRow(s: 0, e: 121000)], 0, term), Alert.long);
      expect(contractionAlert(const [TighteningRow(s: 0)], 121000, term), Alert.long);
    });
    test('needs 6 starts in 10 minutes, or 3 starts 300 seconds apart or less', () {
      expect(contractionAlert(at([0, 120, 240, 360, 480]), 0, term), Alert.five);
      expect(contractionAlert(at([0, 120, 240, 360, 480, 600]), 0, term), Alert.six);
      expect(contractionAlert(at([0, 300, 600]), 0, term), Alert.five);
      expect(contractionAlert(at([0, 301, 602]), 0, term), isNull);
      expect(contractionAlert(at([0, 200]), 0, term), isNull);
    });
    test('counts gaps across midnight', () {
      final midnight = DateTime.utc(2026, 12, 22).millisecondsSinceEpoch ~/ 1000;
      expect(contractionAlert(at([midnight - 290, midnight - 10, midnight + 200]), 0, term), Alert.five);
    });
    test('is always the preterm warning before day 259 or without dates', () {
      expect(contractionAlert(const [], 0, 258), Alert.preterm);
      expect(contractionAlert(const [], 0, 259), isNull);
      expect(contractionAlert(at([0, 100, 200]), 0, null), Alert.preterm);
    });
    test('never clears itself', () {
      expect(contractionAlert(at([0, 3000, 9000]), 0, term, Alert.five), Alert.five);
      expect(contractionAlert(const [], 0, term, Alert.long), Alert.long);
      expect(contractionAlert(const [TighteningRow(s: 0, e: 130000)], 0, term, Alert.five), Alert.long);
    });
    test('starts, stops, undoes and stops at 200 rows', () {
      var rows = startRow(const [], 1000);
      rows = stopRow(rows, 2000);
      expect(rows, const [TighteningRow(s: 1000, e: 2000)]);
      expect(undoTap(rows), const [TighteningRow(s: 1000)]);
      expect(undoTap(undoTap(rows)), isEmpty);
      expect(startRow([for (var i = 0; i < maxRows; i++) TighteningRow(s: i)], 999), hasLength(maxRows));
      expect(rowsAlert(const [], 0), isNull);
    });
    test('stores every alert but the preterm one', () {
      expect([for (final a in Alert.values) a.stored], [null, ...RunAlert.values]);
      expect([for (final a in RunAlert.values) Alert.of(a)], [Alert.long, Alert.six, Alert.five]);
    });
  });

  test('movements open counting at 24 weeks and reach the contact step for 0, No and Not sure', () {
    expect([movementStage(167), movementStage(168), movementStage(null)], [MovementStage.early, MovementStage.counting, MovementStage.unknown]);
    expect([afterQuestion(Usual.no), afterQuestion(Usual.unsure), afterFinish(0)], List.filled(3, MovementStep.contact));
    expect([afterQuestion(Usual.yes), afterFinish(1)], [MovementStep.counter, MovementStep.saved]);
  });

  test('check-ups give the same windows from either date, and pass only without a date', () {
    const lmp = '2026-06-01';
    final fromDue = pregnancyProgress(PregnancyInfo(basis: PregnancyBasis.dueDate, date: addDays(lmp, 280), startedOn: today), today).lmp;
    expect(checkWindows(fromDue, const [], today), checkWindows(lmp, const [], today));
    expect(checkWindows(lmp, const [], today).map((w) => w.passed), [true, true, false, false]);
    const plan = Plan(id: 'a', profileId: 'p1', title: 'x', start: '2026-07-01', end: '2026-07-01', kind: PlanKind.appointment, slot: PlanSlot.v1);
    final first = checkWindows(lmp, const [plan], today).first;
    expect((first.passed, first.plan), (false, plan));
    // A date from an earlier pregnancy does not count.
    expect(checkWindows(lmp, [plan.copyWith(start: '2025-01-01')], today).first.plan, isNull);
  });

  test('puts nothing in the doctor summary until ticked, and movement notes only when ticked too', () {
    final data = sample().copyWith(
      profiles: [
        profile.copyWith(stage: Stage.pregnant, pregnancy: () => const PregnancyInfo(basis: PregnancyBasis.lmp, date: '2026-06-01', startedOn: today)),
      ],
      movements: const [MovementNote(id: 'm1', profileId: 'p1', date: today, time: '10:00', minutes: 20, taps: 9)],
      visits: const [Visit(id: 'v1', profileId: 'p1', date: '2026-12-01', said: 'rest', tests: [VisitTest(name: 'Scan', done: false)])],
    );
    final p = data.profiles.first;
    expect(careSummary(data, p, today, noCare), const CareSummary(asha: []));
    expect(careSummary(data, p, today, noCare.copyWith(preg: true)).preg!.moves, isEmpty);
    expect(careSummary(data, p, today, noCare.copyWith(preg: true, moves: true)).preg!.moves, hasLength(1));
    expect(careSummary(data, p, today, noCare.copyWith(visits: true, hidden: ['v1'])).visits!.list, isEmpty);
  });
}
