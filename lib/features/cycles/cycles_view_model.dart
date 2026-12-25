/// What the Cycles page derives from her data. Port of the reading part of
/// src/app/cycles/page.tsx.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/sort.dart';
import '../../domain/bodysigns.dart';
import '../../domain/cycle/common.dart';
import '../../domain/cycle/estimate.dart';
import '../../domain/cycle/patterns.dart';
import '../../domain/gates.dart';
import '../../domain/models.dart';

typedef Reading = ({ISODate date, num value});

class CyclesState extends Equatable {
  const CyclesState({
    required this.has,
    required this.usually,
    required this.periodLength,
    required this.counted,
    required this.confidence,
    required this.range,
    required this.patterns,
    required this.temps,
    required this.weights,
    required this.leave,
    required this.leaveTotal,
    required this.changes,
    required this.basal,
    required this.productChart,
    required this.signsOn,
    this.allPatterns = false,
  });

  /// A period has been logged since the last restart.
  final bool has;
  final int usually;
  final int periodLength;

  /// Cycles the estimate is made from.
  final int counted;
  final Confidence confidence;

  /// Shortest and longest of the last 12.
  final ({int min, int max})? range;
  final List<SymptomPattern> patterns;

  /// Readings of the last 90 days, in her unit.
  final List<Reading> temps;
  final List<Reading> weights;

  /// Days of leave this year, by month ('YYYY-MM').
  final List<({String month, num days})> leave;
  final num leaveTotal;

  final bool changes;
  final bool basal;
  final bool productChart;
  final bool signsOn;

  /// Chosen on the screen.
  final bool allPatterns;

  CyclesState showing({required bool allPatterns}) => CyclesState(
    has: has,
    usually: usually,
    periodLength: periodLength,
    counted: counted,
    confidence: confidence,
    range: range,
    patterns: patterns,
    temps: temps,
    weights: weights,
    leave: leave,
    leaveTotal: leaveTotal,
    changes: changes,
    basal: basal,
    productChart: productChart,
    signsOn: signsOn,
    allPatterns: allPatterns,
  );

  @override
  List<Object?> get props => [
    has,
    usually,
    periodLength,
    counted,
    confidence,
    range,
    patterns,
    temps,
    weights,
    leave,
    leaveTotal,
    changes,
    basal,
    productChart,
    signsOn,
    allPatterns,
  ];
}

/// A whole number as an int, so that it prints as the web app prints it.
num _tidy(num x) => x == x.truncateToDouble() ? x.toInt() : x;

CyclesState _read(AppSession s) {
  final AppSession(:data, :prefs, :profile, :today) = s;
  final periods = s.periods.toList();
  final logs = stableSorted(s.logs.where((l) => l.date.compareTo(today) <= 0), (a, b) => a.date.compareTo(b.date));
  final est = estimate(periods, profile);
  final all = usableLengths(periods, profile);
  final lengths = all.length > 12 ? all.sublist(all.length - 12) : all;

  final since = addDays(today, -90);
  List<Reading> series(num? Function(DayLog l) read) => [
    for (final l in logs)
      if (l.date.compareTo(since) >= 0)
        if (read(l) case final value?) (date: l.date, value: value),
  ];
  final temps = series((l) {
    final c = l.tempC;
    if (c == null || prefs.tempUnit == TempUnit.c) return c;
    final places = l.basal == true ? 100 : 10;
    return _tidy(((c * 9 / 5 + 32) * places + 0.5).floor() / places);
  });
  final weights = isTeen(profile, today) || profile.stage == Stage.pregnant ? <Reading>[] : series((l) => l.weightKg);

  final year = today.substring(0, 4);
  // Counted in half days, so that nothing is lost in fractions.
  final halves = <String, int>{};
  for (final l in logs) {
    if (l.leave case final leave? when l.date.startsWith(year)) {
      final month = l.date.substring(0, 7);
      halves[month] = (halves[month] ?? 0) + (leave == Leave.half ? 1 : 2);
    }
  }

  return CyclesState(
    has: periodsSinceRestart(periods, profile).isNotEmpty,
    usually: est.m,
    periodLength: est.p,
    counted: est.n,
    confidence: est.confidence,
    range: lengths.isEmpty ? null : (min: lengths.reduce((a, b) => b < a ? b : a), max: lengths.reduce((a, b) => b > a ? b : a)),
    patterns: symptomPatterns(profile, periods, logs),
    temps: temps,
    weights: weights,
    leave: [for (final e in halves.entries) (month: e.key, days: _tidy(e.value / 2))],
    leaveTotal: _tidy(halves.values.fold(0, (a, b) => a + b) / 2),
    changes: (profile.peri?.on ?? false) && profile.stage == Stage.cycling,
    basal: ((profile.bodyNotes?.mucus ?? false) || (profile.bodyNotes?.basal ?? false)) && bodyGate(profile, today),
    productChart: data.ticks.any((x) => x.profileId == profile.id && x.product != null),
    signsOn: profile.bodySigns?.enabled ?? false,
  );
}

class CyclesViewModel extends SessionViewModel<CyclesState> {
  CyclesViewModel(SessionCubit session) : super(session, _read);

  void togglePatterns() => emit(state.showing(allPatterns: !state.allPatterns));

  @override
  void onSession(AppSession session) => emit(_read(session).showing(allPatterns: state.allPatterns));
}
