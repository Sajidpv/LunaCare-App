library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/ids.dart';
import '../../domain/daily.dart';
import '../../domain/models.dart';
import '../../domain/movement.dart';
import '../../domain/ops.dart';

class MovementState extends Equatable {
  const MovementState({required this.level, required this.todayIndex, required this.noted});

  final PlanLevel level;

  /// 0 is Monday.
  final int todayIndex;

  /// The notes of today's ticks: a plan's day is done when its own words are among them.
  final List<String> noted;

  List<PlanDay> get days => plans[level]!;

  @override
  List<Object?> get props => [level, todayIndex, noted];
}

MovementState _read(AppSession s) => MovementState(
  level: s.profile.bodySigns?.level ?? PlanLevel.beginner,
  todayIndex: (weekday(s.today) + 6) % 7,
  noted: [
    for (final t in s.data.ticks)
      if (t.profileId == s.profile.id && t.date == s.today) ?t.note,
  ],
);

class MovementViewModel extends SessionViewModel<MovementState> {
  MovementViewModel(SessionCubit session) : super(session, _read);

  List<Op> setLevel(PlanLevel level) {
    final profile = session.profile;
    final signs = profile.bodySigns;
    if (signs == null) return const [];
    return [Put(profile.copyWith(bodySigns: () => signs.copyWith(level: level)))];
  }

  /// Ticks today's plan in the daily list, adding (or bringing back) the exercise entry.
  /// [data] is her data at the moment of the tap.
  List<Op> done(AppData data, PlanDay day, {required String note, required String time}) {
    final profile = session.profile;
    var item = activeItems(data, profile.id).where((i) => i.kind == RoutineKind.exercise).firstOrNull;
    final ops = <Op>[];
    if (item == null) {
      final old = data.routines.where((r) => r.profileId == profile.id && r.kind == RoutineKind.exercise).firstOrNull;
      item =
          old?.copyWith(archived: () => false) ??
          RoutineItem(
            id: newId(),
            profileId: profile.id,
            kind: RoutineKind.exercise,
            repeat: true,
            show: RoutineShow.daily,
            order: activeItems(data, profile.id).length + 1,
          );
      ops.add(Put(item));
    }
    ops.add(Put(RoutineTick(id: newId(), profileId: profile.id, itemId: item.id, date: session.today, time: time, minutes: day.minutes, note: note)));
    return ops;
  }
}
