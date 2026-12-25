/// Counts and averages of what was logged. Nothing is related to anything else.
/// Port of src/lib/insights.ts.
library;

import '../core/dates.dart';
import '../core/sort.dart';
import 'cycle/common.dart';
import 'models.dart';

/// To one decimal. A whole number is an int, so that it prints as "2", not "2.0".
num? average(List<num> values) {
  if (values.isEmpty) return null;
  final tenths = (values.fold<num>(0, (a, b) => a + b) / values.length * 10 + 0.5).floor();
  return tenths % 10 == 0 ? tenths ~/ 10 : tenths / 10;
}

List<DayLog> _logsOf(AppData data, String profileId, ISODate today) =>
    [for (final l in data.logs) if (l.profileId == profileId && l.date.compareTo(today) <= 0) l];

typedef Length = ({ISODate date, int value});

/// The last 12 completed cycles and recorded period lengths, oldest first.
({List<Length> cycle, List<Length> period}) lengths(AppData data, Profile profile) {
  final periods = periodsSinceRestart(data.periods.where((p) => p.profileId == profile.id), profile);
  final cycle = <Length>[];
  for (var i = 0; i + 1 < periods.length; i++) {
    final p = periods[i], next = periods[i + 1];
    if ((p.excludeCycle ?? false) || touchesPregnancy(p.start, next.start, profile.pastPregnancies)) continue;
    final value = diffDays(next.start, p.start);
    if (value >= 15 && value <= 90) cycle.add((date: p.start, value: value));
  }
  final period = <Length>[
    for (final p in periods)
      if (p.end case final end?) (date: p.start, value: diffDays(end, p.start) + 1),
  ];
  List<Length> lastTwelve(List<Length> list) => list.length > 12 ? list.sublist(list.length - 12) : list;
  return (cycle: lastTwelve(cycle), period: lastTwelve(period));
}

enum CycleRead { pain, flow }

/// Average noted pain (0–3) or flow (0–4) on each of the first [days] days of a cycle.
List<({int day, num? value, int count})> byCycleDay(AppData data, Profile profile, ISODate today, CycleRead read, [int days = 8]) {
  final periods = byStart(data.periods.where((p) => p.profileId == profile.id));
  final logs = _logsOf(data, profile.id, today);
  return List.generate(days, (i) {
    final values = <num>[];
    for (var n = 0; n < periods.length; n++) {
      final date = addDays(periods[n].start, i);
      if (n + 1 < periods.length && date.compareTo(periods[n + 1].start) >= 0) continue;
      final log = logs.where((l) => l.date == date).firstOrNull;
      // The order of [Flow] is its level: none 0 to heavy 4.
      final value = read == CycleRead.pain ? log?.pain : log?.flow?.index;
      if (value != null) values.add(value);
    }
    return (day: i + 1, value: average(values), count: values.length);
  });
}

typedef Count = ({String id, int value});

enum FrequencyRead { moods, symptoms }

List<Count> _mostFirst(Iterable<Count> counts) => stableSorted(counts.where((x) => x.value > 0), (a, b) => b.value - a.value);

/// How many of the last 90 days each mood or symptom was noted on, most first.
/// An id is the stored name of a mood or symptom, or a symptom in her own words.
List<Count> frequency(AppData data, Profile profile, ISODate today, FrequencyRead read) {
  final since = addDays(today, -89);
  final logs = [for (final l in _logsOf(data, profile.id, today)) if (l.date.compareTo(since) >= 0) l];
  final ids = read == FrequencyRead.moods ? MoodId.values.map(wireOf) : SymptomId.values.map(wireOf);
  List<String> noted(DayLog l) =>
      read == FrequencyRead.symptoms ? [...l.symptoms.map(wireOf), ...?l.custom] : [...l.moods.map(wireOf)];
  final all = <String>{...ids, for (final l in logs) ...noted(l)};
  return _mostFirst([for (final id in all) (id: id, value: logs.where((l) => noted(l).contains(id)).length)]);
}

List<ISODate> _lastDays(ISODate today, int n) => List.generate(n, (i) => addDays(today, i + 1 - n));

List<({ISODate date, num? value})> sleep(AppData data, Profile profile, ISODate today) {
  final logs = _logsOf(data, profile.id, today);
  return [for (final date in _lastDays(today, 14)) (date: date, value: logs.where((l) => l.date == date).firstOrNull?.sleepH)];
}

/// Doses marked taken or skipped, and list entries, on each of the last 14 days.
List<({ISODate date, int taken, int skipped, int list})> habits(AppData data, Profile profile, ISODate today) {
  final logs = _logsOf(data, profile.id, today);
  return [
    for (final date in _lastDays(today, 14))
      if (logs.where((l) => l.date == date).firstOrNull?.doses ?? const <Dose>[] case final doses)
        (
          date: date,
          taken: doses.where((d) => !(d.skipped ?? false)).length,
          skipped: doses.where((d) => d.skipped ?? false).length,
          list: data.ticks.where((x) => x.profileId == profile.id && x.date == date).length,
        ),
  ];
}

List<Count> energy(AppData data, Profile profile, ISODate today) {
  final since = addDays(today, -89);
  final logs = [for (final l in _logsOf(data, profile.id, today)) if (l.date.compareTo(since) >= 0) l];
  return _mostFirst([for (final level in const [1, 2, 3]) (id: '$level', value: logs.where((l) => l.energy == level).length)]);
}
