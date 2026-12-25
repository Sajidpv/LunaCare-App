/// What Today derives from her data: which page it is, the status behind the hero, the ring
/// and the Weave. No words and no widgets here.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/ids.dart';
import '../../domain/cycle/common.dart';
import '../../domain/cycle/estimate.dart';
import '../../domain/cycle/method.dart';
import '../../domain/cycle/pregnancy.dart';
import '../../domain/cycle/status.dart';
import '../../domain/family.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';

// The states below have members of these names.
const _statusOf = status;
const _awaitsFirst = awaitingFirst;

class TodayState extends Equatable {
  const TodayState({required this.pregnant, required this.awaitingFirst, required this.firstStage, required this.listShown});

  factory TodayState.of(AppSession s) => TodayState(
    pregnant: s.profile.stage == Stage.pregnant,
    awaitingFirst: _awaitsFirst(s.data, s.profile),
    firstStage: s.profile.stage == Stage.firstPeriods,
    listShown: !(s.profile.daily?.hidden ?? false),
  );

  final bool pregnant;
  final bool awaitingFirst;
  final bool firstStage;
  final bool listShown;

  bool get cycling => !pregnant && !awaitingFirst;

  @override
  List<Object?> get props => [pregnant, awaitingFirst, firstStage, listShown];
}

class TodayViewModel extends SessionViewModel<TodayState> {
  TodayViewModel(SessionCubit session) : super(session, TodayState.of);

  /// Stops pregnancy mode.
  List<Op> stopPregnancyOps() => [Put(stopPregnancy(session.profile, session.today))];
}

List<KitItem> _items(AppSession s) => s.data.items.where((i) => i.profileId == s.profile.id).toList();

/// The kinds of status that rest on a next period.
const _withNext = ['upcoming', 'due', 'bleeding', 'confirmEnd'];

class CycleHomeState extends Equatable {
  const CycleHomeState({
    required this.status,
    required this.next,
    required this.today,
    required this.periodDays,
    required this.confidence,
    required this.cycles,
    required this.methodBleed,
    required this.firstStage,
    required this.method,
    required this.bodySigns,
    required this.peri,
  });

  factory CycleHomeState.of(AppSession s) {
    final profile = s.profile;
    final periods = s.periods.toList();
    final state = _statusOf(periods, profile, s.today, _items(s));
    final est = estimate(periods, profile);
    return CycleHomeState(
      status: state,
      next: forecast(est, s.today)?.windows.firstOrNull,
      today: s.today,
      periodDays: est.p,
      confidence: est.confidence,
      cycles: est.n,
      methodBleed: state is BleedingStatus && isMethodBleed(profile, state.period.start),
      firstStage: profile.stage == Stage.firstPeriods,
      // There is a method or a private note to speak about.
      method: profile.contra != null || profile.hormonal || profile.showIntimacy,
      bodySigns: profile.bodySigns?.enabled ?? false,
      peri: (profile.peri?.on ?? false) && profile.stage == Stage.cycling,
    );
  }

  final Status status;

  /// The next period: one likely day and the range it could start in.
  final ForecastWindow? next;
  final ISODate today;
  final int periodDays;
  final Confidence confidence;

  /// How many full cycles the estimate rests on.
  final int cycles;
  final bool methodBleed;
  final bool firstStage;
  final bool method;
  final bool bodySigns;
  final bool peri;

  /// The estimate details, and the safety line under the hero, have something to say.
  bool get hasNext => next != null && _withNext.contains(status.kind);
  bool get showSafety => status is LateStatus || hasNext;

  /// The period the buttons are about, if one is open.
  Period? get open => switch (status) {
    BleedingStatus(:final period) || ConfirmEndStatus(:final period) => period,
    _ => null,
  };

  @override
  List<Object?> get props => [status, next, today, periodDays, confidence, cycles, methodBleed, firstStage, method, bodySigns, peri];
}

class CycleHomeViewModel extends SessionViewModel<CycleHomeState> {
  CycleHomeViewModel(SessionCubit session) : super(session, CycleHomeState.of);

  Period startedToday() => Period(id: newId(), profileId: session.profile.id, start: session.today);

  List<Op> endOps(Period period, ISODate date) => [Put(period.copyWith(end: () => date, bleedThrough: () => null))];

  /// Also reopens a period that was marked as ended.
  List<Op> stillOps(Period period) => [Put(period.copyWith(bleedThrough: () => session.today, end: () => null))];

  /// The last day an end can be given as: 30 days of bleeding, and not after today.
  ISODate lastEndDay(Period period) {
    final latest = addDays(period.start, 29);
    return session.today.compareTo(latest) < 0 ? session.today : latest;
  }
}

/// Where today falls in the current estimate.
class RingData {
  const RingData({required this.day, required this.length, required this.bled, required this.late, required this.rough});
  final int day;

  /// The estimated cycle length.
  final int length;

  /// Bleeding days, from day 1.
  final int bled;

  /// Days past the estimate; 0 when not late.
  final int late;
  final bool rough;
}

/// Null: no ring without an estimate.
RingData? ringOf(AppSession s) {
  final mine = s.periods.toList();
  final last = periodsSinceRestart(mine, s.profile).lastOrNull;
  final state = _statusOf(mine, s.profile, s.today, _items(s));
  if (last == null || const ['lapsed', 'pregnant', 'none', 'break', 'noDates'].contains(state.kind)) return null;
  final est = estimate(mine, s.profile);
  final day = diffDays(s.today, last.start) + 1;
  final end = last.end;
  return RingData(
    day: day,
    length: est.m,
    bled: min(day, end != null ? diffDays(end, last.start) + 1 : min(day, est.p)),
    late: state is LateStatus ? state.days : 0,
    rough: est.confidence != Confidence.steady,
  );
}

/// One cycle of the Weave. Columns are days, 0 based.
class WeaveRow {
  const WeaveRow({required this.period, required this.bleed, this.length, this.today, this.expected, this.possible});
  final Period period;

  /// Bleeding days from day 1.
  final int bleed;

  /// Completed cycles only.
  final int? length;
  final int? today;

  /// Likely period days.
  final (int, int)? expected;

  /// Where it could start.
  final (int, int)? possible;
}

class WeaveData {
  const WeaveData({required this.rows, required this.columns, this.window});
  final List<WeaveRow> rows;
  final int columns;

  /// The next period, for the words a screen reader says.
  final ForecastWindow? window;
}

/// The last [cycles] completed cycles and the current one. Null: nothing logged.
WeaveData? weaveOf(AppSession s, int cycles) {
  final mine = s.periods.toList();
  final periods = periodsSinceRestart(mine, s.profile);
  if (periods.isEmpty) return null;

  final est = estimate(mine, s.profile);
  final window = forecast(est, s.today)?.windows.firstOrNull;
  WeaveRow row(int i) {
    final period = periods[i];
    final bleed = drawnEndDay(period, est.p, s.today) - toDay(period.start) + 1;
    if (i + 1 < periods.length) return WeaveRow(period: period, bleed: bleed, length: diffDays(periods[i + 1].start, period.start));
    final today = diffDays(s.today, period.start);
    if (window == null) return WeaveRow(period: period, bleed: bleed, today: today);
    final likely = diffDays(window.center, period.start);
    return WeaveRow(
      period: period,
      bleed: bleed,
      today: today,
      expected: (likely, likely + est.p - 1),
      possible: (diffDays(window.from, period.start), diffDays(window.to, period.start)),
    );
  }

  final shown = [for (var i = max(0, periods.length - cycles - 1); i < periods.length; i++) row(i)];
  final longest = shown
      .map((r) => r.length ?? [r.bleed, (r.today ?? 0) + 1, if (r.expected case final e?) max(e.$2, r.possible!.$2) + 1].reduce(max))
      .reduce(max);
  return WeaveData(rows: shown, columns: min(45, max(28, longest)), window: window);
}
