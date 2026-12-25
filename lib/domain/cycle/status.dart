/// Port of src/lib/cycle/status.ts.
library;

import 'package:equatable/equatable.dart';

import '../../core/dates.dart';
import '../models.dart';
import 'common.dart';
import 'estimate.dart';
import 'method.dart';
import 'pregnancy.dart';

sealed class Status extends Equatable {
  const Status();

  /// The web app's name for this case.
  String get kind;

  @override
  List<Object?> get props => [];
}

class PregnantStatus extends Status {
  const PregnantStatus(this.progress);
  final PregnancyProgress? progress;
  @override
  String get kind => 'pregnant';
  @override
  List<Object?> get props => [progress];
}

class NoPeriodsStatus extends Status {
  const NoPeriodsStatus();
  @override
  String get kind => 'none';
}

/// The method means no date: a bleed is likely now.
class BreakStatus extends Status {
  const BreakStatus();
  @override
  String get kind => 'break';
}

/// Nothing can be said.
class NoDatesStatus extends Status {
  const NoDatesStatus();
  @override
  String get kind => 'noDates';
}

class BleedingStatus extends Status {
  const BleedingStatus({required this.day, required this.period});
  final int day;
  final Period period;
  @override
  String get kind => 'bleeding';
  @override
  List<Object?> get props => [day, period];
}

class ConfirmEndStatus extends Status {
  const ConfirmEndStatus(this.period);
  final Period period;
  @override
  String get kind => 'confirmEnd';
  @override
  List<Object?> get props => [period];
}

class LapsedStatus extends Status {
  const LapsedStatus(this.days);
  final int days;
  @override
  String get kind => 'lapsed';
  @override
  List<Object?> get props => [days];
}

class LateStatus extends Status {
  const LateStatus({required this.days, required this.rough});
  final int days;
  final bool rough;
  @override
  String get kind => 'late';
  @override
  List<Object?> get props => [days, rough];
}

class DueStatus extends Status {
  const DueStatus({required this.window, required this.rough});
  final ForecastWindow window;
  final bool rough;
  @override
  String get kind => 'due';
  @override
  List<Object?> get props => [window, rough];
}

class UpcomingStatus extends Status {
  const UpcomingStatus({required this.window, required this.daysUntil, required this.rough});
  final ForecastWindow window;
  final int daysUntil;
  final bool rough;
  @override
  String get kind => 'upcoming';
  @override
  List<Object?> get props => [window, daysUntil, rough];
}

/// First match wins, in the order of the table in spec §4.4.
Status status(List<Period> periods, Profile profile, ISODate today, [List<KitItem> items = const []]) {
  if (profile.stage == Stage.pregnant) {
    final pregnancy = profile.pregnancy;
    return PregnantStatus(pregnancy != null ? pregnancyProgress(pregnancy, today) : null);
  }
  final last = periodsSinceRestart(periods, profile).lastOrNull;
  final est = estimate(periods, profile);
  final method = methodState(profile, periods, today, items);
  final window_ = method?.breakWindow;
  final inBreak = window_ != null && today.compareTo(window_.from) >= 0 && today.compareTo(window_.to) <= 0;
  final Status noDate = inBreak ? const BreakStatus() : const NoDatesStatus();
  if (last == null) {
    return est.noDates || (method != null && method.period != PeriodKind.cycle) ? noDate : const NoPeriodsStatus();
  }

  final end = last.end;
  if (end == null && !(est.noDates && !isCurrentlyBleeding(last, today))) {
    return isCurrentlyBleeding(last, today)
        ? BleedingStatus(day: diffDays(today, last.start) + 1, period: last)
        : ConfirmEndStatus(last);
  }

  // A logged end of today or later: still a period day, so starting again is never offered.
  if (end != null && end.compareTo(today) >= 0 && last.start.compareTo(today) <= 0) {
    return BleedingStatus(day: diffDays(today, last.start) + 1, period: last);
  }

  if (est.noDates) return noDate;

  final since = diffDays(today, last.start);
  if (since > lapsedAfterDays) return LapsedStatus(since);

  final rough = est.n < 3;
  if (since > est.m + est.h) return LateStatus(days: since - est.m, rough: rough);

  final window = forecast(est, today)!.windows[0];
  if (toDay(today) >= toDay(window.from) && toDay(today) <= toDay(window.to)) {
    return DueStatus(window: window, rough: rough);
  }
  return UpcomingStatus(window: window, daysUntil: diffDays(window.from, today), rough: rough);
}
