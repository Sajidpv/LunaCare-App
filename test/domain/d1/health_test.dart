/// Port of "health notes" in tests/unit/ux.test.ts, and the perimenopause, 12-months and
/// body-notes parts of modes.test.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/cycle/chance.dart';
import 'package:lunacare/domain/cycle/clash.dart';
import 'package:lunacare/domain/cycle/estimate.dart';
import 'package:lunacare/domain/cycle/flags.dart';
import 'package:lunacare/domain/cycle/gap.dart';
import 'package:lunacare/domain/cycle/status.dart';
import 'package:lunacare/domain/gates.dart';
import 'package:lunacare/domain/health.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';
const on = Peri(on: true, since: '2025-01-01');

Profile peri([Peri p = on]) => profile.copyWith(birthYear: () => 1978, peri: () => p);

List<String> ids(Profile p, {List<Period>? periods, List<DayLog>? logs, String day = '2026-07-20'}) => [
  for (final f in flags(p, periods ?? cycles('2026-01-01', [40, 20, 45, 22, 60]), logs ?? [log('2026-01-02')], day))
    '${f.id.name}:${f.level.name}',
];

void main() {
  group('health notes', () {
    AppData data([List<Period>? periods, List<DayLog> logs = const []]) =>
        sample().copyWith(periods: periods ?? cycles('2026-09-01', [28, 28, 28]), logs: logs);

    test('asks for more before it says anything', () {
      expect(health(data([period('2026-12-01')]), profile, today).level, HealthLevel.unknown);
    });

    test('only says that nothing is flagged', () {
      final found = health(data(), profile, today);
      expect(found.level, HealthLevel.clear);
      expect(found.reasons, isEmpty);
    });

    test('takes the most urgent rule and keeps the entries behind it', () {
      final logs = [
        log('2026-12-01').copyWith(soaking: () => true),
        for (final d in ['2026-12-03', '2026-12-05', '2026-12-09']) log(d).copyWith(flow: () => Flow.spotting),
      ];
      final found = health(data(null, logs), profile, today);
      expect(found.level, HealthLevel.soon);
      expect(found.reasons.firstWhere((r) => r.id == ReasonId.soaking).dates, ['2026-12-01']);
    });

    test('says to make contact now for bleeding in pregnancy', () {
      final p = profile.copyWith(
        stage: Stage.pregnant,
        pregnancy: () => const PregnancyInfo(basis: PregnancyBasis.lmp, date: '2026-09-15', startedOn: '2026-12-01'),
      );
      expect(health(data([], [log('2026-12-20').copyWith(flow: () => Flow.light)]), p, today).level, HealthLevel.now);
    });

    test('every flag is a reason under the same name', () {
      for (final id in FlagId.values) {
        expect(ReasonId.values.byName(id.name).name, id.name);
      }
    });
  });

  group('perimenopause notes', () {
    test('are for adults who have periods, and an unknown age is asked', () {
      Gate gate(Profile p) => periGate(p, today);
      expect(
        [
          gate(profile.copyWith(birthYear: () => 2012)),
          gate(profile.copyWith(stage: Stage.firstPeriods)),
          gate(profile.copyWith(stage: Stage.pregnant, birthYear: () => 1980)),
          gate(profile),
          gate(profile.copyWith(birthYear: () => 1980)),
        ],
        [Gate.hidden, Gate.hidden, Gate.hidden, Gate.ask, Gate.ok],
      );
    });

    test('change the rules only while on', () {
      expect(ids(peri(const Peri(on: false, since: '2025-01-01'))), contains('variation:mention'));
      expect(ids(peri()).where((x) => x.contains('variation') || x.contains('cycleLength')), isEmpty);
      expect(ids(peri(), periods: [period('2026-01-01')]), contains('noPeriod:mention'));
      expect(checkedRules(peri()), isNot(contains(ReasonId.variation)));
      expect(checkedRules(profile), isNot(contains(ReasonId.afterTwelve)));
      expect(chance(cycles('2026-01-01', [28, 28, 28]), peri(), '2026-04-01'), const ChanceHidden(NoChance.peri));
    });
  });

  group('bleeding after 12 months without', () {
    Profile confirmed(String date) => peri(on.copyWith(confirmedGap: () => date));
    List<String> after(String date, [Profile? p]) => ids(
      p ?? confirmed(date),
      periods: [period('2025-03-01', 5)],
      logs: [log(date).copyWith(flow: () => Flow.spotting)],
      day: date,
    ).where((x) => x.startsWith('afterTwelve')).toList();

    test('counts calendar months from the last bleeding day', () {
      expect(after('2026-03-04'), isEmpty);
      expect(after('2026-03-05'), ['afterTwelve:soon']);
      expect(yearAfter('2028-02-29'), '2029-02-28');
    });

    test('waits for her answer, is milder on hormones and stops at a pregnancy', () {
      expect(after('2026-03-05', peri()), isEmpty);
      expect(after('2026-03-05', confirmed('2026-03-05').copyWith(hormonal: true)), ['afterTwelve:mention']);
      final logs = [log('2026-04-01').copyWith(flow: () => Flow.light)];
      expect(longGap(peri(), [period('2025-03-01')], logs, '2026-04-01'), (from: '2025-03-06', to: '2026-04-01'));
      final pregnant = peri().copyWith(pastPregnancies: const [PastPregnancy(from: '2025-05-01', to: '2026-01-01')]);
      expect(longGap(pregnant, [period('2025-03-01')], logs, '2026-04-01'), isNull);
      expect(yearWithout(peri(), [period('2025-03-01')], [], '2026-03-05'), isTrue);
    });
  });

  test('body notes change no estimate, fertile day, status, overlap or flag', () {
    final periods = cycles('2026-06-01', [28, 28, 28, 28]);
    List<Object?> run(DayLog entry, Profile p) => [
      estimate(periods, p),
      chance(periods, p, '2026-09-30'),
      status(periods, p, '2026-09-30'),
      clash((start: '2026-10-19', end: '2026-10-20'), periods, p, '2026-09-30'),
      flags(p, periods, [entry], '2026-09-30'),
    ];
    final noted = log('2026-09-25').copyWith(mucus: () => Mucus.stretchy, basal: () => true, tempC: () => 36.95);
    expect(
      run(noted, profile.copyWith(bodyNotes: () => const BodyNotes(mucus: true, basal: true))),
      run(log('2026-09-25'), profile),
    );
  });
}
