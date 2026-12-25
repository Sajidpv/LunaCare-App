/// Port of src/lib/cycle/patterns.ts.
library;

import 'package:equatable/equatable.dart';

import '../../core/dates.dart';
import '../../core/sort.dart';
import '../models.dart';
import 'common.dart';

class SymptomPattern extends Equatable {
  const SymptomPattern({required this.symptom, required this.fromDay, required this.toDay, required this.inCycles, required this.ofCycles});

  final SymptomId symptom;
  final int fromDay;
  final int toDay;
  final int inCycles;
  final int ofCycles;

  @override
  List<Object?> get props => [symptom, fromDay, toDay, inCycles, ofCycles];
}

/// The densest run of days (gaps of up to 2 allowed); earliest wins a tie.
(int, int) _mainRun(List<int> days) {
  final runs = <List<int>>[];
  for (final day in days) {
    final run = runs.lastOrNull;
    if (run != null && day - run.last <= 2) {
      run.add(day);
    } else {
      runs.add([day]);
    }
  }
  final best = runs.reduce((a, b) => b.length > a.length ? b : a);
  return (best.first, best.last);
}

/// Symptoms seen in at least 2 of the last 6 completed cycles, by cycle day.
List<SymptomPattern> symptomPatterns(Profile profile, List<Period> periods, List<DayLog> logs) {
  final sorted = byStart(periods.where((p) => p.profileId == profile.id));
  final cycles = <({ISODate from, ISODate before})>[];
  for (var i = 0; i + 1 < sorted.length; i++) {
    final from = sorted[i].start, before = sorted[i + 1].start;
    if (diffDays(before, from) > 90 || touchesPregnancy(from, before, profile.pastPregnancies)) continue;
    cycles.add((from: from, before: before));
  }
  final recent = cycles.length > 6 ? cycles.sublist(cycles.length - 6) : cycles;
  final mine = stableSorted(logs.where((l) => l.profileId == profile.id), (a, b) => a.date.compareTo(b.date));

  final patterns = <SymptomPattern>[];
  for (final symptom in SymptomId.values) {
    final runs = <(int, int)>[];
    for (final c in recent) {
      final days = [
        for (final l in mine)
          if (l.date.compareTo(c.from) >= 0 && l.date.compareTo(c.before) < 0 && l.symptoms.contains(symptom)) diffDays(l.date, c.from) + 1,
      ];
      if (days.isNotEmpty) runs.add(_mainRun(days));
    }
    if (runs.length < 2) continue;
    patterns.add(
      SymptomPattern(
        symptom: symptom,
        fromDay: roundHalfUp(median([for (final r in runs) r.$1])),
        toDay: roundHalfUp(median([for (final r in runs) r.$2])),
        inCycles: runs.length,
        ofCycles: recent.length,
      ),
    );
  }
  return stableSorted(patterns, (a, b) => b.inCycles - a.inCycles);
}
