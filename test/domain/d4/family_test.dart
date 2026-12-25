/// Port of tests/unit/family.test.ts. Its backup tests are in d3.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/age.dart';
import 'package:lunacare/domain/bodysigns.dart';
import 'package:lunacare/domain/cycle/chance.dart';
import 'package:lunacare/domain/cycle/clash.dart';
import 'package:lunacare/domain/family.dart';
import 'package:lunacare/domain/first_period.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/section.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';

Profile girl(Puberty puberty, {int year = 2015, int month = 3}) =>
    profile.copyWith(id: 'g', stage: Stage.firstPeriods, birthYear: () => year, birthMonth: () => month, puberty: () => puberty);

Profile born(int? year, [int? month]) => profile.copyWith(birthYear: () => year, birthMonth: () => month);

void main() {
  group('age', () {
    test('counts the birth month as not yet passed, and an unknown month as December', () {
      expect(isMinor(born(2008, 12), today), isTrue);
      expect(isMinor(born(2008, 11), today), isFalse);
      expect(isMinor(born(2008), today), isTrue);
      expect(isMinor(profile, today), isFalse);
      expect(ageMonths(profile, today), isNull);
    });

    test('applies the under-18 rules from the birth date, even if "adult" was answered', () {
      final young = born(2012).copyWith(
        bodySigns: () => const BodySigns(
          enabled: true,
          adult: true,
          track: [SignId.skinPatches],
          showWeight: true,
          showWaist: true,
          hideFood: false,
          level: PlanLevel.regular,
        ),
      );
      expect(isTeen(young, today), isTrue);
      final content = visibleContent(young, today);
      expect((content.mode, content.weight, content.waist, content.meals, content.plans), (BodyMode.teen, false, false, false, false));
      expect(chance(cycles('2026-09-01', [28, 28, 28]), young, today), isA<ChanceHidden>());
    });

    test('reminds about consent for other adults only', () {
      Profile p(Relation relation, [int? year]) => born(year).copyWith(relation: () => relation);
      expect(isOtherAdult(p(Relation.mother), today), isTrue);
      expect(isOtherAdult(p(Relation.daughter), today), isFalse);
      expect(isOtherAdult(p(Relation.daughter, 2000), today), isTrue);
      expect(isOtherAdult(p(Relation.sister, 2014), today), isFalse);
      expect(isOtherAdult(p(Relation.me, 1990), today), isFalse);
    });
  });

  group('first period outlook', () {
    test('uses discharge first: 6 to 12 months after it', () {
      final o = outlook(girl(const Puberty(discharge: '2026-10', breast: '2025-02')), today);
      expect((o.basis, o.from, o.to, o.confidence, o.anyTime), (Basis.discharge, '2027-04', '2027-10', OutlookConfidence.fair, false));
    });

    test('is less sure when breast development disagrees', () {
      expect(outlook(girl(const Puberty(discharge: '2026-10', breast: '2026-09')), today).confidence, OutlookConfidence.low);
    });

    test('else uses breast development: 2 to 3 years after it', () {
      final o = outlook(girl(const Puberty(breast: '2026-02')), today);
      expect((o.basis, o.from, o.to, o.confidence), (Basis.breast, '2028-02', '2029-02', OutlookConfidence.low));
    });

    test('gives no personal estimate from age alone', () {
      final o = outlook(girl(const Puberty(hair: true, motherAge: 13)), today);
      expect((o.basis, o.confidence, o.anyTime, o.from), (Basis.age, OutlookConfidence.none, false, null));
      expect(outlook(profile.copyWith(stage: Stage.firstPeriods), today).basis, Basis.unknown);
    });

    test('never puts the window wholly in the past, and never starts it before now', () {
      final past = outlook(girl(const Puberty(discharge: '2025-01')), today);
      expect((past.anyTime, past.from), (true, null));
      final o = outlook(girl(const Puberty(discharge: '2026-03')), today);
      expect((o.from, o.to), ('2026-12', '2027-03'));
    });

    test('advises a doctor at the three limits', () {
      expect(outlook(girl(const Puberty(breast: '2022-06')), today).doctor, [OutlookDoctor.earlyBreast, OutlookDoctor.threeYears]);
      expect(outlook(girl(const Puberty(), year: 2011, month: 11), today).doctor, [OutlookDoctor.by15]);
      expect(outlook(girl(const Puberty(), year: 2011, month: 12), today).doctor, isEmpty);
      expect(outlook(girl(const Puberty(breast: '2023-03')), today).doctor, [OutlookDoctor.threeYears]);
    });

    test('says whether to carry a kit', () {
      final soon = girl(const Puberty(discharge: '2026-10'));
      expect(couldStart(soon, '2027-05-01', '2027-05-02', today), isTrue);
      expect(couldStart(soon, '2027-01-01', '2027-01-02', today), isFalse);
      expect(couldStart(girl(const Puberty()), '2027-01-01', '2027-01-02', today), isTrue);
      expect(couldStart(girl(const Puberty(), year: 2019), '2027-01-01', '2027-01-02', today), isFalse);
    });
  });

  test('family check answers for every profile', () {
    final data = sample().copyWith(
      profiles: [
        profile,
        girl(const Puberty(discharge: '2026-05')),
        profile.copyWith(id: 'preg', stage: Stage.pregnant),
        profile.copyWith(id: 'new'),
      ],
      periods: cycles('2026-09-08', [28, 28, 28]),
    );
    final rows = familyCheck(data, (start: '2026-12-29', end: '2027-01-02'), today);
    expect(rows.map((r) => r.runtimeType), [ClashRow, FirstRow, PregnantRow, ClashRow]);
    expect(((rows[0] as ClashRow).clash.result, (rows[0] as ClashRow).pack), (ClashResult.likely, PackAdvice.pads));
    expect((rows[1] as FirstRow).carry, isTrue);
    expect(((rows[3] as ClashRow).clash.result, (rows[3] as ClashRow).pack), (ClashResult.noData, null));
  });

  test('sections follow the stage first, then the PMOS pages, and are neutral when discreet', () {
    expect(sectionFor(profile, '/', discreet: false), isNull);
    expect(sectionFor(profile, '/food', discreet: false), SectionScope.pcos);
    expect(sectionFor(profile.copyWith(stage: Stage.pregnant), '/food', discreet: false), SectionScope.pregnancy);
    expect(sectionFor(girl(const Puberty()), '/', discreet: false), SectionScope.first);
    expect(sectionFor(girl(const Puberty()), '/', discreet: true), isNull);
    expect(sectionFor(null, '/food', discreet: false), isNull);
  });
}
