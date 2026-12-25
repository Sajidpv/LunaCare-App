/// The rules of src/components/EntrySheet.tsx: one entry of the list being edited.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/ids.dart';
import '../../domain/daily.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';

/// What is being edited.
sealed class Editing {
  const Editing();
}

class TickEditing extends Editing {
  const TickEditing(this.tick, this.item);
  final RoutineTick tick;
  final RoutineItem? item;
}

class DoseEditing extends Editing {
  const DoseEditing(this.medicine, {required this.scheduled, required this.at, required this.date, required this.skipped});
  final KitItem medicine;
  final String scheduled;
  final String at;
  final ISODate date;
  final bool skipped;
}

class EntryState extends Equatable {
  const EntryState({required this.time, required this.date, this.meal, this.minutes = '', this.note = '', this.amount = '', this.future = false});
  final String time;
  final ISODate date;
  final MealId? meal;
  final String minutes;
  final String note;
  final String amount;

  /// The chosen moment has not come yet.
  final bool future;

  EntryState copyWith({String? time, ISODate? date, MealId? Function()? meal, String? minutes, String? note, String? amount, bool? future}) => EntryState(
    time: time ?? this.time,
    date: date ?? this.date,
    meal: meal == null ? this.meal : meal(),
    minutes: minutes ?? this.minutes,
    note: note ?? this.note,
    amount: amount ?? this.amount,
    future: future ?? this.future,
  );

  @override
  List<Object?> get props => [time, date, meal, minutes, note, amount, future];
}

class EntryViewModel extends Cubit<EntryState> {
  EntryViewModel(this.entry)
    : super(switch (entry) {
        TickEditing(:final tick) => EntryState(
          time: tick.time,
          date: tick.date,
          meal: tick.meal,
          minutes: '${tick.minutes ?? ''}',
          note: tick.note ?? '',
          amount: '${tick.amountMl ?? ''}',
        ),
        DoseEditing(:final at, :final date) => EntryState(time: at, date: date),
      });

  final Editing entry;

  RoutineKind? get kind => switch (entry) {
    TickEditing(:final item) => item?.kind,
    DoseEditing() => null,
  };

  bool get timed => kind == RoutineKind.exercise || kind == RoutineKind.rest || kind == RoutineKind.sleep;

  void change(EntryState Function(EntryState s) edit) => emit(edit(state));

  /// The changes to save. Null when nothing may be saved yet.
  List<Op>? save(AppData data, {required ISODate today, required String now, required bool asksAmount}) {
    final s = state;
    if (s.time.isEmpty || s.date.isEmpty) return null;
    if (s.date.compareTo(today) > 0 || (s.date == today && s.time.compareTo(now) > 0)) {
      emit(s.copyWith(future: true));
      return null;
    }
    switch (entry) {
      case DoseEditing(:final medicine, :final date, :final scheduled, :final skipped):
        return setDose(data, medicine, date, scheduled, s.time, newId, skipped: skipped);
      case TickEditing(:final tick):
        final minutes = _whole(s.minutes, 1440);
        final note = s.note.trim();
        return [
          Put(
            tick.copyWith(
              date: s.date,
              time: s.time,
              meal: () => s.meal,
              minutes: () => timed ? minutes : null,
              note: () => note.isEmpty ? null : note,
              amountMl: asksAmount ? () => _whole(s.amount, 100) : null,
            ),
          ),
        ];
    }
  }

  List<Op> remove(AppData data) => switch (entry) {
    TickEditing(:final tick) => removeTicks(data, [tick]),
    DoseEditing(:final medicine, :final date, :final scheduled) => setDose(data, medicine, date, scheduled, null, newId),
  };

  /// `Math.round(Number(text))`, kept only from 0 to [max].
  static int? _whole(String text, int max) {
    final x = double.tryParse(text.trim());
    if (x == null || !x.isFinite) return null;
    final n = (x + 0.5).floor();
    return n >= 0 && n <= max ? n : null;
  }
}
