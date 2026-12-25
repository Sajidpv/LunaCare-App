/// A level of pregnancy chance for each day up to the next likely period (SPEC §4.2).
/// A calendar estimate only: ovulation is taken as 14 days before the next likely start.
/// Port of src/lib/cycle/chance.ts.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import '../../core/dates.dart';
import '../age.dart';
import '../models.dart';
import 'common.dart';
import 'estimate.dart';
import 'method.dart';
import 'status.dart';

enum DayLevel { period, low, medium, high, ovulation }

enum NoChance { off, young, pregnant, hormonal, peri, noData, lapsed, late, irregular, method, chhaya, lam, other, ec, afterStop, methodLate }

/// Reasons whose words come with the contraception strings.
const methodReasons = {
  NoChance.method,
  NoChance.chhaya,
  NoChance.lam,
  NoChance.other,
  NoChance.ec,
  NoChance.afterStop,
  NoChance.methodLate,
};

sealed class Chance extends Equatable {
  const Chance();
}

class ChanceHidden extends Chance {
  const ChanceHidden(this.reason);
  final NoChance reason;
  @override
  List<Object?> get props => [reason];
}

class ChanceShown extends Chance {
  const ChanceShown({
    required this.ovulation,
    required this.from,
    required this.to,
    required this.rough,
    required this.m,
    required this.cycleOnly,
    required this._periodEnd,
  });

  final ISODate ovulation;
  final ISODate from;
  final ISODate to;

  /// Fewer than 3 full cycles: the length [m] is assumed.
  final bool rough;
  final int m;

  /// The levels leave her method out, so they are not named as a chance of pregnancy.
  final bool cycleOnly;
  final int _periodEnd;

  DayLevel? on(ISODate date) {
    if (date.compareTo(from) < 0 || date.compareTo(to) > 0) return null;
    if (toDay(date) <= _periodEnd) return DayLevel.period;
    final d = diffDays(date, ovulation);
    if (d == 0) return DayLevel.ovulation;
    if (d == -1 || d == -2) return DayLevel.high;
    if ((d >= -5 && d <= -3) || d == 1) return DayLevel.medium;
    return DayLevel.low;
  }

  @override
  List<Object?> get props => [ovulation, from, to, rough, m, cycleOnly, _periodEnd];
}

Chance chance(List<Period> periods, Profile profile, ISODate today, [List<DayLog> logs = const []]) {
  Chance no(NoChance reason) => ChanceHidden(reason);
  if (profile.stage == Stage.pregnant) return no(NoChance.pregnant);
  if (profile.stage != Stage.cycling || isMinor(profile, today)) return no(NoChance.young);
  final method = methodState(profile, periods, today);
  if (method?.chance == ChanceKind.line) return no(NoChance.method);
  if (method?.chance == ChanceKind.hidden) {
    if (method!.state == MethodPhase.lapsed || method.state == MethodPhase.late) return no(NoChance.methodLate);
    return no(switch (method.use.method) {
      MethodId.chhaya => NoChance.chhaya,
      MethodId.lam => NoChance.lam,
      _ => NoChance.other,
    });
  }
  if (method == null && profile.hormonal) return no(NoChance.hormonal);
  if (afterStop(profile, periods)) return no(NoChance.afterStop);
  if (profile.peri?.on ?? false) return no(NoChance.peri);
  if (!profile.showFertile) return no(NoChance.off);

  final last = periodsSinceRestart(periods, profile).lastOrNull;
  if (last == null) return no(NoChance.noData);
  if (logs.any((l) => l.profileId == profile.id && l.ec == EcKind.pill && l.date.compareTo(last.start) >= 0 && l.date.compareTo(today) <= 0)) {
    return no(NoChance.ec);
  }
  final est = estimate(periods, profile);
  final next = forecast(est, today);
  if (next == null) return no(NoChance.lapsed);
  if (next.late) return no(NoChance.late);
  if (est.spread > 9) return no(NoChance.irregular);

  final window = next.windows[0];
  final ovulation = addDays(window.center, -14);
  // Past the likely day but not yet late: go on answering to the end of the range.
  final to = today.compareTo(window.center) < 0 ? addDays(window.center, -1) : window.to;
  var periodEnd = drawnEndDay(last, est.p, today);
  if (last.end == null) {
    periodEnd = max(periodEnd, toDay(last.start) + est.p - 1);
    if (status(periods, profile, today) is BleedingStatus) periodEnd = max(periodEnd, toDay(today));
  }

  return ChanceShown(
    ovulation: ovulation,
    from: today,
    to: to,
    rough: est.n < 3,
    m: est.m,
    cycleOnly: method?.chance == ChanceKind.cycleOnly,
    periodEnd: periodEnd,
  );
}
