/// Tightening times. It can only raise concern; it cannot say whether this is labour.
library;

import 'dart:async';
import 'dart:math';

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/ids.dart';
import '../../core/sort.dart';
import '../../data/store.dart';
import '../../domain/models.dart';
import '../../domain/pregnancy/tightenings.dart';
import 'weeks_view_model.dart' show pregnancyNow;

class TimerState extends Equatable {
  const TimerState({required this.run, required this.ageDays, required this.at, this.open = false});

  /// An empty run is a new session; otherwise the one tapped last.
  final TighteningRun? run;

  /// Null when the dates are missing or do not describe a current pregnancy.
  final int? ageDays;

  /// The time the screen shows, in milliseconds.
  final int at;

  /// She opened the timer although it is early.
  final bool open;

  List<TighteningRow> get rows => run?.rows ?? const [];
  bool get on => running(rows);
  bool get gated => isPreterm(ageDays) && !open;
  bool get full => rows.length >= maxRows;
  Alert? get alert => contractionAlert(rows, at, ageDays, Alert.of(run?.alert));

  /// How long the running one has lasted.
  String get elapsed => on ? span(at - rows.last.s) : '';

  @override
  List<Object?> get props => [run, ageDays, at, open];
}

class TimerViewModel extends SessionViewModel<TimerState> {
  TimerViewModel(SessionCubit session, this._store, {int Function()? now}) : _now = now ?? _clock, super(session, (s) => _read(s, (now ?? _clock)())) {
    _changed();
  }
  final LunaStore _store;
  final int Function() _now;
  Timer? _tick;

  static int _clock() => DateTime.now().millisecondsSinceEpoch;

  static TimerState _read(AppSession s, int now, {bool open = false}) {
    final progress = pregnancyNow(s);
    int last(TighteningRun run) => run.rows.lastOrNull?.s ?? 1 << 52;
    final run = stableSorted(s.data.tightenings.where((x) => x.profileId == s.profile.id), (a, b) => last(b).compareTo(last(a))).firstOrNull;
    return TimerState(run: run, ageDays: progress?.ageDays, at: max(now, run?.rows.lastOrNull?.s ?? 0), open: open);
  }

  @override
  void onSession(AppSession session) {
    emit(_read(session, _now(), open: state.open));
    _changed();
  }

  /// A second has passed while one is running.
  void tick() {
    emit(TimerState(run: state.run, ageDays: state.ageDays, at: max(_now(), state.rows.lastOrNull?.s ?? 0), open: state.open));
    _keep();
  }

  void _changed() {
    if (state.on) {
      _tick ??= Timer.periodic(const Duration(seconds: 1), (_) => tick());
    } else {
      _tick?.cancel();
      _tick = null;
    }
    _keep();
  }

  /// An alert the times have shown is stored, so that it stays.
  void _keep() {
    final run = state.run;
    if (run == null) return;
    final seen = higherAlert(Alert.of(run.alert), rowsAlert(run.rows, state.at))?.stored;
    if (seen != null && seen != run.alert) _store.commit([Put(run.copyWith(alert: () => seen))]);
  }

  void openAnyway() => emit(TimerState(run: state.run, ageDays: state.ageDays, at: state.at, open: true));

  void _save(List<TighteningRow> next) {
    final base = state.run ?? TighteningRun(id: newId(), profileId: session.profile.id, date: session.today);
    final alert = higherAlert(Alert.of(base.alert), rowsAlert(next, _now()))?.stored;
    _store.commit([Put(base.copyWith(date: session.today, rows: next, alert: alert == null ? null : () => alert))]);
  }

  /// Start, or stop the one running.
  void tap() {
    if (state.on) {
      _save(stopRow(state.rows, _now()));
    } else if (!state.full) {
      _save(startRow(state.rows, _now()));
    }
  }

  void undo() => _save(undoTap(state.rows));
  void delete(int index) => _save([
    for (final (i, row) in state.rows.indexed)
      if (i != index) row,
  ]);
  void startNew() => _store.commit([Put(TighteningRun(id: newId(), profileId: session.profile.id, date: session.today))]);

  /// A time of day as stored, to be written in her language.
  String clock(int ms) => timeLocal(DateTime.fromMillisecondsSinceEpoch(ms));

  @override
  Future<void> close() {
    _tick?.cancel();
    return super.close();
  }
}
