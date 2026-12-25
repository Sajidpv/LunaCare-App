/// Port of tests/unit/pregnancy.test.ts, and the week pages of pregcare.test.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/cycle/estimate.dart';
import 'package:lunacare/domain/cycle/pregnancy.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/pregnancy/weeks.dart';

import '../../helpers/sample.dart';

const lmp = '2026-03-01';
const byLmp = PregnancyInfo(basis: PregnancyBasis.lmp, date: lmp, startedOn: '2026-04-10');

void main() {
  group('pregnancy', () {
    test('agrees between the LMP and due-date paths', () {
      const today = '2026-07-15';
      final a = pregnancyProgress(byLmp, today);
      final b = pregnancyProgress(byLmp.copyWith(basis: PregnancyBasis.dueDate, date: addDays(lmp, 280)), today);
      expect(a, b);
      expect(a.dueDate, '2026-12-06');
    });

    test('marks day 280, 294 and 301', () {
      PregnancyProgress at(int n) => pregnancyProgress(byLmp, addDays(lmp, n));
      final forty = at(280);
      expect((forty.week, forty.day, forty.valid, forty.contactHospital), (40, 0, true, false));
      expect(at(294).contactHospital, isFalse);
      expect(at(295).contactHospital, isTrue);
      expect(at(301).valid, isTrue);
      expect(at(302).valid, isFalse);
      expect(at(-1).valid, isFalse);
    });

    test('restarts estimates after stopping', () {
      final before = cycles('2026-01-01', [29, 30]); // the last one starts 2026-03-01
      final p = profile.copyWith(stage: Stage.pregnant, pregnancy: () => byLmp);
      final stopped = stopPregnancy(p, '2026-08-01');
      expect(stopped.stage, Stage.cycling);
      expect(stopped.pastPregnancies, const [PastPregnancy(from: lmp, to: '2026-08-01')]);
      expect(stopped.pregnancy, isNull);
      expect(estimate(before, stopped).confidence, Confidence.none);
      final later = [...before, period('2026-09-10'), period('2026-10-08')];
      expect(estimate(later, stopped).lengths, [28]);
    });

    test('keeps pregnancy settings when the mode stops', () {
      final p = profile.copyWith(
        stage: Stage.pregnant,
        pregnancy: () => byLmp,
        pregView: () => const PregView(baby: false),
        birthPlan: () => ['money'],
      );
      final next = stopPregnancy(p, '2026-12-22');
      expect(next.pregView!.baby, isFalse);
      expect(next.birthPlan, ['money']);
    });
  });

  group('weeks', () {
    test('gives every week one page', () {
      expect([weekBand(3), weekBand(4), weekBand(40), weekBand(41)], ['w0', 4, 40, 'w41']);
      expect([hasSize('w0'), hasSize(4), hasSize(5), hasSize('w41')], [false, false, true, false]);
    });

    test('starts the 41-week line on day 287', () {
      const today = '2026-12-22';
      int age(int days) => pregnancyProgress(PregnancyInfo(basis: PregnancyBasis.lmp, date: addDays(today, -days), startedOn: today), today).ageDays;
      expect(age(286) >= past41Days, isFalse);
      expect(age(287) >= past41Days, isTrue);
    });
  });
}
