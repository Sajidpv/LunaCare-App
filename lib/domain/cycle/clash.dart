/// Port of src/lib/cycle/clash.ts.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import '../../core/dates.dart';
import '../models.dart';
import 'common.dart';
import 'estimate.dart';

enum ClashResult { likely, possible, unlikely, tooFar, noData, invalid }

/// The expected range (for the start of a period) that an answer refers to.
typedef ClashRange = ({ISODate from, ISODate to, ISODate? center});

class Clash extends Equatable {
  const Clash(this.result, [this.range]);

  final ClashResult result;
  final ClashRange? range;

  @override
  List<Object?> get props => [result, range];
}

Clash clash(({ISODate start, ISODate end}) plan, List<Period> periods, Profile profile, ISODate today) {
  if (plan.end.compareTo(plan.start) < 0 || plan.end.compareTo(today) < 0) return const Clash(ClashResult.invalid);
  if (profile.stage == Stage.pregnant) return const Clash(ClashResult.noData);

  final start = toDay(plan.start);
  final end = toDay(plan.end);
  bool hits(int from, int to) => start <= to && end >= from;

  final est = estimate(periods, profile);
  final windows = forecast(est, today)?.windows ?? const [];

  final last = periodsSinceRestart(periods, profile).lastOrNull;
  if (last != null && (isCurrentlyBleeding(last, today) || (last.end != null && last.end!.compareTo(today) >= 0))) {
    final from = toDay(last.start);
    final to = [drawnEndDay(last, est.p, today), toDay(today), from + est.p - 1].reduce(max);
    if (hits(from, to)) return Clash(ClashResult.likely, (from: last.start, to: fromDay(to), center: null));
  }
  if (windows.isEmpty) return const Clash(ClashResult.noData);

  ClashRange range(ForecastWindow w) => (from: w.from, to: w.to, center: w.center);
  for (final w in windows) {
    if (hits(toDay(w.center), toDay(w.center) + est.p - 1)) return Clash(ClashResult.likely, range(w));
  }
  for (final w in windows) {
    if (hits(toDay(w.from), toDay(w.to) + est.p - 1)) return Clash(ClashResult.possible, range(w));
  }

  final lastWindow = windows.last;
  if (end > toDay(lastWindow.to) + est.p - 1) return Clash(ClashResult.tooFar, range(lastWindow));
  return Clash(ClashResult.unlikely, range(windows.firstWhere((w) => toDay(w.from) > end, orElse: () => windows.first)));
}
