/// Port of src/lib/cycle/estimate.ts.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import '../../core/dates.dart';
import '../models.dart';
import 'common.dart';
import 'method.dart';

enum Confidence { none, rough, irregular, steady }

class Estimate extends Equatable {
  const Estimate({
    required this.n,
    required this.lengths,
    required this.m,
    required this.h,
    required this.p,
    required this.spread,
    required this.confidence,
    this.lastStart,
    this.noDates = false,
  });

  /// Usable cycles, at most 6.
  final int n;

  /// The lengths used, oldest first.
  final List<int> lengths;

  /// Expected cycle length.
  final int m;

  /// Half width of the first window.
  final int h;

  /// Expected period length.
  final int p;
  final int spread;
  final Confidence confidence;
  final ISODate? lastStart;

  /// The method, or a recent stop, means no date can be given.
  final bool noDates;

  Estimate copyWith({int? m}) => Estimate(
    n: n,
    lengths: lengths,
    m: m ?? this.m,
    h: h,
    p: p,
    spread: spread,
    confidence: confidence,
    lastStart: lastStart,
    noDates: noDates,
  );

  @override
  List<Object?> get props => [n, lengths, m, h, p, spread, confidence, lastStart, noDates];
}

List<int> usableLengths(List<Period> periods, Profile profile) {
  final sorted = periodsSinceRestart(periods, profile);
  final lengths = <int>[];
  for (var i = 0; i + 1 < sorted.length; i++) {
    final length = diffDays(sorted[i + 1].start, sorted[i].start);
    if (length < 15 || length > 90 || (sorted[i].excludeCycle ?? false)) continue;
    if (touchesPregnancy(sorted[i].start, sorted[i + 1].start, profile.pastPregnancies)) continue;
    if (touchesMethod(profile, sorted[i].start, sorted[i + 1].start)) continue;
    lengths.add(length);
  }
  return lengths;
}

List<int> _lastSix(List<int> list) => list.sublist(max(0, list.length - 6));

int periodLength(List<Period> periods, Profile profile) {
  final recorded = _lastSix([
    for (final p in byStart(periods))
      // A bleed on a hormonal method is not her period.
      if (p.end case final end? when !isMethodBleed(profile, p.start))
        if (diffDays(end, p.start) + 1 case final len when len >= 1 && len <= 14) len,
  ]);
  final value = recorded.isNotEmpty ? roundHalfUp(median(recorded)) : (profile.typicalPeriod ?? 5);
  return value.clamp(2, 10);
}

Estimate estimate(List<Period> periods, Profile profile) {
  final current = periodsSinceRestart(periods, profile);
  final lengths = _lastSix(usableLengths(periods, profile));
  final n = lengths.length;
  final typical = profile.typicalCycle;
  final prior = typical ?? (profile.stage == Stage.firstPeriods ? 32 : 28);
  final total = lengths.fold(0, (a, b) => a + b);

  final int m;
  if (profile.alwaysUseTypical && typical != null) {
    m = typical;
  } else if (n == 0) {
    m = prior;
  } else if (n <= 2) {
    m = roundHalfUp((total + prior * (3 - n)) / 3);
  } else {
    m = roundHalfUp(median(lengths));
  }

  int h;
  if (n >= 3) {
    final meanDeviation = lengths.fold(0, (a, l) => a + (l - m).abs()) / n;
    h = (1.5 * meanDeviation).ceil().clamp(2, 10);
  } else if (n >= 1) {
    h = 4;
  } else {
    h = typical != null ? 5 : 7;
  }
  if (profile.stage == Stage.firstPeriods) h = max(h, 5);

  final use = currentUse(profile);
  if (use?.method == MethodId.chhaya) h = max(h, 7);

  final spread = n > 0 ? lengths.reduce(max) - lengths.reduce(min) : 0;
  final confidence = current.isEmpty
      ? Confidence.none
      : n < 3
      ? Confidence.rough
      : spread > 9
      ? Confidence.irregular
      : Confidence.steady;

  return Estimate(
    n: n,
    lengths: lengths,
    m: m,
    h: h,
    p: periodLength(periods, profile),
    spread: spread,
    confidence: confidence,
    lastStart: current.lastOrNull?.start,
    noDates: periodKind(use, periods) != PeriodKind.cycle || afterStop(profile, periods),
  );
}

/// A window for the first day of a future period.
class ForecastWindow extends Equatable {
  const ForecastWindow({required this.k, required this.center, required this.h, required this.from, required this.to});

  final int k;
  final ISODate center;
  final int h;
  final ISODate from;
  final ISODate to;

  @override
  List<Object?> get props => [k, center, h, from, to];
}

class Forecast extends Equatable {
  const Forecast({required this.late, required this.windows});

  final bool late;
  final List<ForecastWindow> windows;

  @override
  List<Object?> get props => [late, windows];
}

const lapsedAfterDays = 90;

int _halfWidth(int h, int k) => min(14, (h * sqrt(k)).ceil());

Forecast? forecast(Estimate est, ISODate today) {
  final start = est.lastStart;
  if (start == null || est.noDates) return null;
  final last = toDay(start);
  final now = toDay(today);
  if (now - last > lapsedAfterDays) return null;

  final Estimate(:m, :h, :p) = est;
  final late = now > last + m + h;
  final center1 = late ? now : last + m;

  var count = 1;
  for (var k = 2; k <= 6; k++) {
    if (2 * _halfWidth(h, k) + p < m) count = k;
  }

  final windows = <ForecastWindow>[];
  for (var k = 1; k <= count; k++) {
    final center = center1 + (k - 1) * m;
    final hk = _halfWidth(h, k);
    var from = center - hk;
    if (k == 1) from = late ? now : max(from, last + 15);
    windows.add(ForecastWindow(k: k, center: fromDay(center), h: hk, from: fromDay(from), to: fromDay(center + hk)));
  }
  return Forecast(late: late, windows: windows);
}
