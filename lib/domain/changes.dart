/// The facts of the "Changes" section (SPEC-EXTRA §2): counts only, no verdict on a trend.
/// Port of src/lib/changes.ts.
library;

import 'package:equatable/equatable.dart';

import '../core/dates.dart';
import '../core/sort.dart';
import 'cycle/common.dart';
import 'cycle/gap.dart';
import 'insights.dart';
import 'models.dart';

/// `Value` in the web app. [date] is a day, or a month 'YYYY-MM'.
typedef DatedValue = ({String date, int value});

class SymptomChange extends Equatable {
  const SymptomChange({required this.id, required this.total, required this.rows});

  /// The stored name of a symptom, or one in her own words.
  final String id;
  final int total;

  /// Days noted in each of the last months with any log.
  final List<DatedValue> rows;

  @override
  List<Object?> get props => [id, total, rows];
}

class PeriChanges extends Equatable {
  const PeriChanges({required this.gaps, required this.bleed, required this.symptoms, this.sleep, this.lastBleed});

  final List<DatedValue> gaps;
  final List<DatedValue> bleed;
  final List<SymptomChange> symptoms;

  /// Average hours, to one decimal.
  final num? sleep;
  final ISODate? lastBleed;

  @override
  List<Object?> get props => [gaps, bleed, symptoms, sleep, lastBleed];
}

PeriChanges periChanges(AppData data, Profile profile, ISODate today) {
  final since = addDays(today, -364);
  final periods = byStart(data.periods.where((p) => p.profileId == profile.id && p.start.compareTo(today) <= 0));
  final logs = [
    for (final l in data.logs)
      if (l.profileId == profile.id && l.date.compareTo(since) >= 0 && l.date.compareTo(today) <= 0) l,
  ];
  // Hormones make the gaps say little, so they are left out.
  final gaps = <DatedValue>[
    if (!profile.hormonal)
      for (var i = 0; i + 1 < periods.length; i++)
        if (periods[i + 1].start.compareTo(since) >= 0 && !touchesPregnancy(periods[i].start, periods[i + 1].start, profile.pastPregnancies))
          (date: periods[i + 1].start, value: diffDays(periods[i + 1].start, periods[i].start)),
  ];
  final bleed = <DatedValue>[
    for (final p in periods)
      if (p.start.compareTo(since) >= 0)
        if (p.end ?? p.bleedThrough case final end?) (date: p.start, value: diffDays(end, p.start) + 1),
  ];
  List<String> noted(DayLog l) => [...l.symptoms.map(wireOf), ...?l.custom];
  final ids = <String>{for (final l in logs) ...noted(l)};
  final allMonths = <String>{for (final l in logs) l.date.substring(0, 7)}.toList()..sort();
  final months = allMonths.length > 6 ? allMonths.sublist(allMonths.length - 6) : allMonths;
  final symptoms = [
    for (final id in ids)
      if (logs.where((l) => noted(l).contains(id)).toList() case final with_)
        SymptomChange(id: id, total: with_.length, rows: [for (final m in months) (date: m, value: with_.where((l) => l.date.startsWith(m)).length)]),
  ];
  return PeriChanges(
    gaps: gaps,
    bleed: bleed,
    symptoms: stableSorted(symptoms, (a, b) => b.total - a.total),
    sleep: average([for (final l in logs) ?l.sleepH]),
    lastBleed: bleedingDays(profile, data.periods, data.logs).where((d) => d.compareTo(today) <= 0).lastOrNull,
  );
}
