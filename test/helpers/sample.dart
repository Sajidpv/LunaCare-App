/// Port of tests/unit/helpers.ts, shared by every test.
library;

import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/models.dart';

/// Change it with [Profile.copyWith].
const profile = Profile(id: 'p1', name: 'Anju', createdAt: '2026-01-01T00:00:00.000Z', stage: Stage.cycling, showFertile: true);

/// [days] null: still going.
Period period(ISODate start, [int? days = 5]) => Period(id: 'per-$start', profileId: 'p1', start: start, end: days == null ? null : addDays(start, days - 1));

/// Periods from a first start followed by the given cycle lengths.
List<Period> cycles(ISODate first, List<int> lengths, [int days = 5]) {
  var start = first;
  final out = [period(start, days)];
  for (final length in lengths) {
    start = addDays(start, length);
    out.add(period(start, days));
  }
  return out;
}

DayLog log(ISODate date) => DayLog(id: 'log-$date', profileId: 'p1', date: date);

AppData sample() => AppData(
  profiles: const [profile],
  periods: cycles('2026-09-01', [28, 29]),
  logs: [
    log('2026-09-02').copyWith(note: () => 'secret note അഞ്ജു', symptoms: [SymptomId.cramps], pain: () => 2),
  ],
  items: const [
    KitItem(id: 'i1', profileId: 'p1', kind: ItemKind.medicine, name: 'Iron tablet', times: ['09:00'], when: Schedule.daily),
  ],
  purchases: const [Purchase(id: 'b1', profileId: 'p1', date: '2026-10-01', label: 'Pads', paise: 24000)],
  plans: const [Plan(id: 'pl1', profileId: 'p1', title: 'Kochi trip', start: '2027-01-07', end: '2027-01-09', kind: PlanKind.plan)],
);
