/// The engine part of tests/unit/contra.test.ts. The rest (contra.ts, backup, summary,
/// family, words) belongs to the packages that port those.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/cycle/chance.dart';
import 'package:lunacare/domain/cycle/clash.dart';
import 'package:lunacare/domain/cycle/estimate.dart';
import 'package:lunacare/domain/cycle/flags.dart';
import 'package:lunacare/domain/cycle/method.dart';
import 'package:lunacare/domain/cycle/pregnancy.dart';
import 'package:lunacare/domain/cycle/status.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';
final history = cycles('2026-08-01', [28, 28, 28, 28, 28]); // last start 2026-12-19

MethodUse mk(MethodId method, [String start = '2026-01-01']) => MethodUse(id: method.name, method: method, start: start);

Profile using(MethodUse u, {Map<String, String> dismissed = const {}}) => profile.copyWith(
  dismissed: dismissed,
  contra: () => Contra(uses: [u], show: true),
  hormonal: hormonalMethods.contains(u.method),
);

KitItem pack(PackType type, [int? inactive]) => KitItem(
  id: 'pk',
  profileId: 'p1',
  kind: ItemKind.medicine,
  name: 'Pill',
  times: const ['09:00'],
  when: Schedule.pack,
  purpose: Purpose.contraception,
  start: '2026-12-01',
  pack: Pack(type: type, inactive: inactive),
);

Object why(Profile p, [List<Period>? periods]) {
  final c = chance(periods ?? history, p, today);
  return switch (c) {
    ChanceShown(:final cycleOnly) => cycleOnly ? 'cycleOnly' : 'levels',
    ChanceHidden(:final reason) => reason.name,
  };
}

void main() {
  group('method table (§2)', () {
    const table = {
      MethodId.none: ('cycle', 'levels'),
      MethodId.withdrawal: ('cycle', 'levels'),
      MethodId.condom: ('cycle', 'levels'),
      MethodId.pillCombined: ('none', 'line'),
      MethodId.pillPop: ('none', 'line'),
      MethodId.pillUnsure: ('none', 'line'),
      MethodId.chhaya: ('cycle', 'hidden'),
      MethodId.injection: ('none', 'hidden'),
      MethodId.implant: ('none', 'line'),
      MethodId.ius: ('none', 'line'),
      MethodId.copper: ('cycle', 'cycleOnly'),
      MethodId.patch: ('withBreak', 'line'),
      MethodId.ring: ('withBreak', 'line'),
      MethodId.sterilF: ('cycle', 'levels'),
      MethodId.sterilM: ('cycle', 'levels'),
      MethodId.fertilityAware: ('cycle', 'levels'),
      MethodId.lam: ('cycle', 'levels'),
      MethodId.other: ('cycle', 'hidden'),
    };
    for (final id in MethodId.values) {
      test(id.name, () {
        final u = id == MethodId.lam ? mk(id, '2026-07-01').copyWith(birth: () => '2026-07-01') : mk(id);
        final now = methodState(using(u), history, today)!;
        // An injection long past due (start used as the last shot) is hidden; lam has ended at a period.
        expect((now.period.name, now.chance.name), table[id]);
      });
    }

    test('no method with no history changes nothing', () {
      final p = using(mk(MethodId.none));
      expect(estimate(history, p), estimate(history, profile));
      expect(status(history, p, today), status(history, profile, today));
      expect(chance(history, p, today), chance(history, profile, today));
    });

    test('gives no date, no late state and no clash date with a method that hides them', () {
      final p = using(mk(MethodId.implant));
      final old = cycles('2025-10-01', [28, 28]);
      expect(forecast(estimate(old, p), today), isNull);
      expect(status(old, p, today).kind, 'noDates');
      expect(flags(p, old, [], today), isEmpty);
      expect(clash((start: '2027-01-01', end: '2027-01-02'), old, p, today).result, ClashResult.noData);
    });

    test('keeps hormonal: true without a method as before', () {
      final p = profile.copyWith(hormonal: true);
      expect(why(p), 'hormonal');
      expect(forecast(estimate(history, p), today), isNotNull);
    });

    test('confirmed sterilisation leaves the method out of the levels', () {
      expect(why(using(mk(MethodId.sterilF).copyWith(confirmed: () => '2026-02-01'))), 'cycleOnly');
    });

    test('gives Chhaya a half width of at least 7', () {
      expect(estimate(history, using(mk(MethodId.chhaya))).h, 7);
    });
  });

  group('injection (§3)', () {
    MethodNow at(String day, [MethodKind? kind = MethodKind.antara]) => methodState(
      using(mk(MethodId.injection).copyWith(kind: () => kind, shots: () => ['2026-09-01'])),
      [],
      day,
    )!;

    test('is on, then late, then lapsed', () {
      expect(at('2026-11-17').state, MethodPhase.on);
      expect(at('2026-12-01').state, MethodPhase.on);
      expect(at('2026-12-29').state, MethodPhase.late);
      expect(at('2026-12-30').state, MethodPhase.lapsed);
    });

    test('hides the line once lapsed and gives another brand no grace', () {
      expect(at('2026-12-29').chance, ChanceKind.line);
      expect(at('2026-12-30').chance, ChanceKind.hidden);
      expect(at('2026-12-02', null).state, MethodPhase.lapsed);
    });
  });

  group('expiry, breaks, breastfeeding (§3)', () {
    test('lapses the day after the replace-by date', () {
      final u = mk(MethodId.copper, '2020-01-01').copyWith(replaceBy: () => today);
      expect(methodState(using(u), [], today)!.chance, ChanceKind.cycleOnly);
      final after = methodState(using(u), [], addDays(today, 1))!;
      expect((after.state, after.chance), (MethodPhase.lapsed, ChanceKind.hidden));
    });

    test('pill packs break by their inactive days', () {
      for (final (type, inactive, window) in [
        (PackType.p21, null, (from: '2026-12-22', to: '2026-12-28')),
        (PackType.p28, 7, (from: '2026-12-22', to: '2026-12-28')),
        (PackType.p28, 4, (from: '2026-12-25', to: '2026-12-28')),
        (PackType.p28, 2, (from: '2026-12-27', to: '2026-12-28')),
        (PackType.p28, 0, null),
        (PackType.continuous, null, null),
      ]) {
        final now = methodState(using(mk(MethodId.pillCombined, '2026-12-01')), [], today, [pack(type, inactive)])!;
        expect(now.breakWindow, window, reason: '$type $inactive');
        expect(now.period, window != null ? PeriodKind.withBreak : PeriodKind.none);
      }
    });

    test('patch and ring break on days 22 to 28', () {
      for (final id in [MethodId.patch, MethodId.ring]) {
        final p = using(mk(id, '2026-12-01'));
        expect(methodState(p, [], today)!.breakWindow, (from: '2026-12-22', to: '2026-12-28'));
        expect(status([], p, today).kind, 'break');
        expect(status([], p, '2026-12-21').kind, 'noDates');
      }
    });

    test('ends breastfeeding at 6 months, at a period and at an untrue condition', () {
      MethodPhase state({String? checked, List<Period> periods = const [], String day = today}) => methodState(
        using(mk(MethodId.lam, '2026-09-01').copyWith(birth: () => '2026-09-01', checked: () => checked)),
        periods,
        day,
      )!.state;
      expect(state(), MethodPhase.on);
      expect(state(day: '2027-02-28'), MethodPhase.on);
      expect(state(day: '2027-03-01'), MethodPhase.lapsed);
      expect(state(periods: [period('2026-12-01')]), MethodPhase.lapsed);
      expect(state(checked: today), MethodPhase.lapsed);
    });
  });

  group('stopping (§6)', () {
    Profile stopped(MethodUse u) => profile.copyWith(contra: () => Contra(uses: [u], show: true));

    test('never uses intervals that touch a hormonal method, to 7 days after it', () {
      final p = stopped(mk(MethodId.pillPop, '2026-09-10').copyWith(end: () => '2026-10-15'));
      // Starts: 08-29, 09-26, 10-22 (day 7 after), 11-19, 12-17.
      final list = [for (final s in ['2026-08-01', '2026-08-29', '2026-09-26', '2026-10-22', '2026-11-19']) period(s)];
      expect(usableLengths(list, p), [28]);
      expect(usableLengths([period('2026-10-23'), period('2026-11-20')], p), [28]);
    });

    test('gives no dates or levels until a period after day 7', () {
      final p = stopped(mk(MethodId.implant).copyWith(end: () => '2026-12-01'));
      expect(why(p, [period('2026-12-08')]), 'afterStop');
      expect(status([period('2026-12-08')], p, today).kind, 'noDates');
      expect(why(p, [period('2026-12-09')]), 'levels');
    });

    test('ends the method with a pregnancy', () {
      final p = using(mk(MethodId.implant)).copyWith(
        stage: Stage.pregnant,
        pregnancy: () => const PregnancyInfo(basis: PregnancyBasis.lmp, date: '2026-09-01', startedOn: '2026-10-01'),
      );
      expect(flags(p, [], [], today).map((f) => f.id), contains(FlagId.device));
      final after = stopPregnancy(p, today);
      expect(currentUse(after), isNull);
      expect(after.hormonal, isFalse);
    });
  });

  test('hides levels for the cycle of an emergency pill', () {
    final c = chance(history, profile, today, [log('2026-12-20').copyWith(ec: () => EcKind.pill)]);
    expect(c, const ChanceHidden(NoChance.ec));
  });

  group('flags (§4)', () {
    List<String> ids(Profile p, List<DayLog> logs, [List<Period>? periods]) =>
        [for (final f in flags(p, periods ?? history, logs, today)) '${f.id.name}:${f.level.name}'];
    DayLog effect(String date, EffectId e) => log(date).copyWith(effects: () => [e]);
    DayLog pain(int n) => log('2026-12-20').copyWith(pain: () => n);

    test('counts IUD signs within their days', () {
      final p = using(mk(MethodId.copper));
      expect(ids(p, [effect('2026-10-24', EffectId.strings)]), ['strings:soon']);
      expect(ids(p, [effect('2026-10-23', EffectId.cameOut)]), isEmpty);
      expect(ids(p, [effect('2026-12-16', EffectId.fever)]), ['coilSigns:now']);
      expect(ids(p, [effect('2026-12-15', EffectId.fever)]), isEmpty);
      expect(ids(p, [pain(2)]), isEmpty);
      expect(ids(p, [pain(3)]), ['coilSigns:now']);
    });

    test('warns of a pregnancy outside the womb only with a late period, or her yes', () {
      final sore = [pain(2)];
      final late = cycles('2026-08-01', [28, 28, 28]); // last start 2026-10-24
      expect(ids(using(mk(MethodId.copper)), sore, late), ['ectopic:now']);
      expect(ids(using(mk(MethodId.implant)), sore), isEmpty);
      expect(ids(using(mk(MethodId.implant), dismissed: {'couldPregnant': '2026-12-20'}), sore), ['ectopic:now']);
    });

    test('asks for bleeding after sex to be checked, once logged', () {
      expect(ids(profile, [effect('2026-12-01', EffectId.bleedAfterSex)]), ['bleedAfterSex:mention']);
    });

    test('allows spotting while a method settles, and never lowers soaking', () {
      final spots = [for (final d in ['2026-12-08', '2026-12-10', '2026-12-12']) log(d).copyWith(flow: () => Flow.spotting)];
      final list = [period('2026-11-01'), period('2026-11-29')];
      expect(ids(using(mk(MethodId.ius, '2026-07-01')), spots, list), isEmpty);
      expect(ids(using(mk(MethodId.ius, '2026-05-01')), spots, list), ['spotting:mention']);
      expect(ids(using(mk(MethodId.implant, '2026-09-01')), spots, list), ['spotting:mention']);
      expect(ids(using(mk(MethodId.implant, '2026-12-01')), [log('2026-12-20').copyWith(soaking: () => true)]), ['soaking:soon']);
    });

    test('uses the 15-day rule for Chhaya', () {
      final p = using(mk(MethodId.chhaya));
      expect(ids(p, [], [period(addDays(today, -43))]), isEmpty);
      expect(ids(p, [], [period(addDays(today, -44))]), ['chhayaLate:soon']);
    });
  });
}
