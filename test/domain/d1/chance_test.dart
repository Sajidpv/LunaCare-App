/// Port of tests/unit/chance.test.ts. The reported case: one period, 16–21 December, seen on
/// 22 December.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/domain/cycle/chance.dart';
import 'package:lunacare/domain/cycle/clash.dart';
import 'package:lunacare/domain/cycle/estimate.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/next_text.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';
final hers = [period('2026-12-16', 6)];

ChanceShown shown(Chance c) => c as ChanceShown;
ChanceShown known() => shown(chance(hers, profile, today));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('her next period', () {
    setUpAll(() => Strings.load(Lang.en));

    test('keeps the windows: they are for the first day, not the length', () {
      final windows = forecast(estimate(hers, profile), today)!.windows;
      expect([for (final w in windows) (w.center, w.from, w.to)], [
        ('2027-01-13', '2027-01-06', '2027-01-20'),
        ('2027-02-10', '2027-01-31', '2027-02-20'),
      ]);
    });

    test('says one likely date first, then the range and the length', () {
      final e = estimate(hers, profile);
      final w = forecast(e, today)!.windows[0];
      final words = nextWords((center: w.center, from: w.from, to: w.to), Lang.en);
      final strings = Strings.of(Lang.en);
      expect(strings.t('next.around', words), 'Next period around 13 January');
      expect(strings.t('next.could', words), 'Could start between 6 and 20 January.');
      expect(strings.t('next.lasts', {'n': e.p}), 'Usually lasts about 6 days.');
    });

    test('gives plans the likely day as well as the range', () {
      expect(
        clash((start: '2027-01-13', end: '2027-01-14'), hers, profile, today).range,
        (from: '2027-01-06', to: '2027-01-20', center: '2027-01-13'),
      );
    });
  });

  group('daily pregnancy chance', () {
    test('has a level for every day from today to the next likely period', () {
      final c = known();
      expect((c.ovulation, c.from, c.to, c.rough, c.m), ('2026-12-30', today, '2027-01-12', true, 28));
      for (var d = c.from; d.compareTo(c.to) <= 0; d = addDays(d, 1)) {
        expect(c.on(d), isNotNull);
      }
      expect(c.on(addDays(c.from, -1)), isNull);
      expect(c.on('2027-01-13'), isNull);
    });

    test('places the levels around ovulation', () {
      final c = known();
      List<DayLevel?> days(String from, int n) => [for (var i = 0; i < n; i++) c.on(addDays(from, i))];
      expect(days('2026-12-22', 3), [DayLevel.low, DayLevel.low, DayLevel.low]);
      expect(days('2026-12-25', 7).map((d) => d!.name), ['medium', 'medium', 'medium', 'high', 'high', 'ovulation', 'medium']);
      expect(days('2027-01-01', 2), [DayLevel.low, DayLevel.low]);
    });

    test('shows period days as period', () {
      final c = shown(chance(hers, profile, '2026-12-18'));
      expect([c.on('2026-12-18'), c.on('2026-12-21'), c.on('2026-12-22')], [DayLevel.period, DayLevel.period, DayLevel.low]);
      final open = shown(chance([period('2026-12-20', null)], profile, today));
      expect([open.on(today), open.on('2026-12-24'), open.on('2026-12-25')], [DayLevel.period, DayLevel.period, DayLevel.low]);
    });

    test('uses her own cycle length, and is not rough after three cycles', () {
      final own = shown(chance(hers, profile.copyWith(typicalCycle: () => 32), today));
      expect((own.ovulation, own.m, own.rough), ('2027-01-03', 32, true));
      expect(shown(chance(cycles('2026-09-23', [28, 28, 28]), profile, today)).rough, isFalse);
    });

    test('is hidden, with the reason, when it cannot be estimated', () {
      Object why(Chance c) => c is ChanceHidden ? c.reason : 'shown';
      Object of(Profile p) => why(chance(hers, p, today));
      expect(of(profile.copyWith(birthYear: () => 2012, birthMonth: () => 1)), NoChance.young);
      expect(of(profile.copyWith(stage: Stage.firstPeriods)), NoChance.young);
      expect(of(profile.copyWith(stage: Stage.pregnant)), NoChance.pregnant);
      expect(of(profile.copyWith(hormonal: true)), NoChance.hormonal);
      expect(of(profile.copyWith(peri: () => const Peri(on: true, since: '2026-01-01'))), NoChance.peri);
      expect(of(profile.copyWith(showFertile: false)), NoChance.off);
      expect(why(chance([], profile, today)), NoChance.noData);
      expect(why(chance(hers, profile, '2027-01-21')), NoChance.late);
      expect(why(chance(hers, profile, '2027-04-01')), NoChance.lapsed);
      final irregular = cycles('2026-08-01', [24, 35]);
      expect(why(chance(irregular, profile, addDays(irregular.last.start, 7))), NoChance.irregular);
    });

    test('still answers between the likely day and the end of the range', () {
      expect(shown(chance(hers, profile, '2027-01-15')).on('2027-01-15'), DayLevel.low);
    });
  });
}
