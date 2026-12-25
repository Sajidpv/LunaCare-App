/// Port of tests/unit/bodysigns.test.ts. Its file checks (validate.ts) are package D3's.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/bodysigns.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';

Profile withSigns({bool? adult, Stage stage = Stage.cycling}) => profile.copyWith(
  stage: stage,
  bodySigns: () => BodySigns(
    enabled: true,
    adult: adult,
    track: const [SignId.acne, SignId.skinPatches],
    showWeight: true,
    showWaist: true,
    hideFood: false,
    level: PlanLevel.beginner,
  ),
);

void main() {
  group('body signs', () {
    test('treats unknown age as teen', () {
      expect(isTeen(withSigns(), today), isTrue);
      expect(isTeen(withSigns(adult: false), today), isTrue);
      expect(isTeen(withSigns(adult: true), today), isFalse);
    });

    test('lets first periods override adult', () {
      expect(isTeen(withSigns(adult: true, stage: Stage.firstPeriods), today), isTrue);
    });

    test('gates content by age and stage', () {
      expect(visibleContent(profile, today).mode, BodyMode.off);
      expect(visibleContent(withSigns(), today), const BodyContent(BodyMode.teen, signs: [SignId.acne, SignId.hairGrowth]));
      expect(visibleContent(withSigns(adult: true, stage: Stage.pregnant), today), const BodyContent(BodyMode.pregnant));
      final adult = visibleContent(withSigns(adult: true), today);
      expect((adult.mode, adult.weight, adult.plans), (BodyMode.adult, true, true));
      expect(adult.signs, [SignId.acne, SignId.skinPatches]);
    });

    test('counts cycles at 20, 21, 35 and 36 days', () {
      final f = cycleFacts(cycles('2026-08-01', [20, 21, 35, 36]), profile, today);
      expect((f.cycles, f.under21, f.over35, f.longest, f.fullYear), (4, 1, 1, 36, false));
    });

    test('knows when logs go back 12 months', () {
      expect(cycleFacts(cycles('2025-12-22', [30]), profile, today).fullYear, isTrue);
      expect(cycleFacts(cycles('2025-12-23', [30]), profile, today).fullYear, isFalse);
    });

    test('keys weeks by Monday across a year boundary', () {
      expect(weekStartOf('2027-01-03'), '2026-12-28'); // Sunday
      expect(weekStartOf('2027-01-04'), '2027-01-04'); // Monday
    });

    test('counts movement minutes once', () {
      final data = AppData.fromLists((_) => const []).copyWith(
        routines: const [RoutineItem(id: 'e', profileId: 'p1', kind: RoutineKind.exercise, repeat: true, show: RoutineShow.daily, order: 0)],
        ticks: const [RoutineTick(id: 't', profileId: 'p1', itemId: 'e', date: today, time: '17:30', minutes: 20)],
        checkins: const [CheckIn(id: 'c', profileId: 'p1', weekStart: '2026-12-21', otherMin: 30)],
      );
      final weeks = summary(data, 'p1', today);
      expect(weeks, hasLength(12));
      expect((weeks[11].listMinutes, weeks[11].movement), (20, 50));
      expect(weeks[10].movement, isNull);
    });
  });
}
