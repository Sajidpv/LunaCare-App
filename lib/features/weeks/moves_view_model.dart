/// Counting movements. A note of what she felt, never a test: no goal, chart or comparison.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/ids.dart';
import '../../core/sort.dart';
import '../../data/store.dart';
import '../../domain/models.dart';
import '../../domain/pregnancy/movements.dart';
import 'weeks_view_model.dart' show pregnancyNow;

enum MovesStep { home, ask, counter, saved, contact }

/// The count now running; [from] in milliseconds.
class Count extends Equatable {
  const Count({required this.id, required this.date, required this.time, required this.from, this.taps = 0});
  final String id;
  final ISODate date;
  final String time;
  final int from;
  final int taps;

  Count withTaps(int taps) => Count(id: id, date: date, time: time, from: from, taps: taps);

  @override
  List<Object?> get props => [id, date, time, from, taps];
}

class MovesState extends Equatable {
  const MovesState({required this.stage, required this.history, this.step = MovesStep.home, this.count, this.note = ''});
  final MovementStage stage;

  /// Newest first.
  final List<MovementNote> history;
  final MovesStep step;
  final Count? count;
  final String note;

  MovesState copyWith({MovementStage? stage, List<MovementNote>? history, MovesStep? step, Count? count, String? note}) =>
      MovesState(stage: stage ?? this.stage, history: history ?? this.history, step: step ?? this.step, count: count ?? this.count, note: note ?? this.note);

  @override
  List<Object?> get props => [stage, history, step, count, note];
}

class MovesViewModel extends SessionViewModel<MovesState> {
  MovesViewModel(SessionCubit session, this._store, {this._now = DateTime.now}) : super(session, _read);
  final LunaStore _store;
  final DateTime Function() _now;

  static MovesState _read(AppSession s) {
    final progress = pregnancyNow(s);
    return MovesState(
      stage: movementStage(progress?.ageDays),
      history: stableSorted(s.data.movements.where((m) => m.profileId == s.profile.id), (a, b) {
        final day = b.date.compareTo(a.date);
        return day != 0 ? day : b.time.compareTo(a.time);
      }),
    );
  }

  @override
  void onSession(AppSession session) {
    final read = _read(session);
    emit(state.copyWith(stage: read.stage, history: read.history));
  }

  void contact() => emit(state.copyWith(step: MovesStep.contact));
  void home() => emit(state.copyWith(step: MovesStep.home));
  void ask() => emit(state.copyWith(step: MovesStep.ask));
  void typeNote(String v) => emit(state.copyWith(note: v));

  void answer(Usual usual) {
    if (afterQuestion(usual) != MovementStep.counter) return contact();
    final now = _now();
    emit(
      state.copyWith(
        step: MovesStep.counter,
        count: Count(id: newId(), date: session.today, time: timeLocal(now), from: now.millisecondsSinceEpoch),
        note: '',
      ),
    );
  }

  /// Each tap is saved at once, so a reload or a lock loses nothing.
  void record(int taps) {
    final count = state.count!.withTaps(taps);
    emit(state.copyWith(count: count));
    if (taps == 0) {
      _store.commit([Remove(Kind.movements, count.id)]);
      return;
    }
    final minutes = min(1440, max(0, ((_now().millisecondsSinceEpoch - count.from) / 60000 + 0.5).floor()));
    _store.commit([Put(MovementNote(id: count.id, profileId: session.profile.id, date: count.date, time: count.time, minutes: minutes, taps: taps))]);
  }

  void felt() => record(min(999, state.count!.taps + 1));
  void undo() => record(state.count!.taps - 1);

  void finish() {
    final taps = state.count!.taps;
    if (afterFinish(taps) != MovementStep.saved) return contact();
    record(taps);
    emit(state.copyWith(step: MovesStep.saved));
  }

  void saveNote() {
    final saved = _store.state.data.movements.where((m) => m.id == state.count!.id).firstOrNull;
    final note = state.note.trim();
    if (saved != null && note.isNotEmpty) _store.commit([Put(saved.copyWith(note: () => note))]);
    home();
  }
}
