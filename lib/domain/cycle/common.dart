/// Port of src/lib/cycle/common.ts.
library;

import 'dart:math';

import '../../core/dates.dart';
import '../../core/sort.dart';
import '../models.dart';

int roundHalfUp(num x) => (x + 0.5).floor();

num median(List<num> values) {
  final s = [...values]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

List<Period> byStart(Iterable<Period> periods) => stableSorted(periods, (a, b) => a.start.compareTo(b.start));

/// True if the interval between two period starts overlaps a past pregnancy.
bool touchesPregnancy(ISODate from, ISODate to, List<PastPregnancy> pregnancies) =>
    pregnancies.any((p) => from.compareTo(p.to) < 0 && to.compareTo(p.from) > 0);

/// Periods that count for the current estimate: estimates restart after a pregnancy.
List<Period> periodsSinceRestart(Iterable<Period> periods, Profile profile) {
  final restart = profile.pastPregnancies.fold('', (m, p) => p.to.compareTo(m) > 0 ? p.to : m);
  return byStart(periods).where((p) => p.start.compareTo(restart) >= 0).toList();
}

/// Last day (as a day number) to treat as bleeding. For an open period this is drawn, never
/// stored: max(bleedThrough, min(today, start + p - 1)).
int drawnEndDay(Period period, int p, ISODate today) {
  if (period.end case final end?) return toDay(end);
  final expected = min(toDay(today), toDay(period.start) + p - 1);
  return [toDay(period.start), expected, if (period.bleedThrough case final b?) toDay(b)].reduce(max);
}

/// An open period that is still plausibly going on.
bool isCurrentlyBleeding(Period period, ISODate today) {
  if (period.end != null) return false;
  final through = period.bleedThrough;
  return toDay(today) <= max(toDay(period.start) + 9, through == null ? 0 : toDay(through) + 1);
}
