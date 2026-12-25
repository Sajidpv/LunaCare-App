/// What the daily list page shows, from her data: the history of one item, and the list as she
/// arranges it. The rules of src/app/daily/page.tsx.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/ids.dart';
import '../../core/sort.dart';
import '../../domain/daily.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';

enum DailyView { history, edit }

/// When an item may be shown, as chosen in its sheet.
enum ShowOn { daily, period, weekdays }

/// One date of the history, with the times noted on it.
class HistoryDay extends Equatable {
  const HistoryDay(this.date, this.times);
  final ISODate date;
  final List<String> times;

  @override
  List<Object?> get props => [date, times];
}

class DailyState extends Equatable {
  const DailyState({
    required this.view,
    required this.days,
    required this.chosen,
    required this.all,
    required this.medicines,
    required this.history,
    required this.usual,
    required this.items,
    required this.removed,
    required this.pregnant,
    required this.full,
  });

  final DailyView view;

  /// 7 or 30.
  final int days;

  /// The item whose history is shown; '' when there is none.
  final String chosen;

  /// Every list item of hers, removed ones too: old entries stay readable.
  final List<RoutineItem> all;
  final List<KitItem> medicines;
  final List<HistoryDay> history;
  final ({int from, int to})? usual;

  /// The list as she edits it.
  final List<RoutineItem> items;
  final List<RoutineItem> removed;
  final bool pregnant;

  /// No more items of her own can be added.
  final bool full;

  @override
  List<Object?> get props => [view, days, chosen, all, medicines, history, usual, items, removed, pregnant, full];
}

DailyState _read(AppSession s, DailyView view, int days, String picked) {
  final AppSession(:data, :profile, :today) = s;
  final all = stableSorted(data.routines.where((r) => r.profileId == profile.id), (a, b) => a.order - b.order);
  final medicines = data.items.where((m) => m.profileId == profile.id && m.kind == ItemKind.medicine).toList();
  final chosen = picked.isNotEmpty ? picked : all.firstOrNull?.id ?? '';
  final from = addDays(today, 1 - days);

  final entries = stableSorted(
    [
      for (final x in data.ticks)
        if (x.itemId == chosen) (date: x.date, time: x.time),
      for (final l in data.logs)
        if (l.profileId == profile.id)
          for (final d in l.doses)
            if (d.itemId == chosen && !(d.skipped ?? false)) (date: l.date, time: d.at ?? d.time),
    ].where((e) => e.date.compareTo(from) >= 0 && e.date.compareTo(today) <= 0),
    (a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : a.time.compareTo(b.time);
    },
  );

  final pregnant = profile.stage == Stage.pregnant;
  final items = activeItems(data, profile.id).where((i) => !(pregnant && i.kind == RoutineKind.change)).toList();
  return DailyState(
    view: view,
    days: days,
    chosen: chosen,
    all: all,
    medicines: medicines,
    history: [
      for (final date in {for (final e in entries) e.date})
        HistoryDay(date, [
          for (final e in entries)
            if (e.date == date) e.time,
        ]),
    ],
    usual: usualTime([for (final e in entries) e.time]),
    items: items,
    removed: data.routines.where((r) => r.profileId == profile.id && (r.archived ?? false)).toList(),
    pregnant: pregnant,
    full: items.where((i) => i.kind == RoutineKind.custom).length >= maxCustomItems,
  );
}

class DailyViewModel extends SessionViewModel<DailyState> {
  DailyViewModel(SessionCubit session, {required bool edit}) : super(session, (s) => _read(s, edit ? DailyView.edit : DailyView.history, 7, ''));

  /// The item she picked; empty until she picks one, so the first of the list is shown.
  String _picked = '';

  @override
  void onSession(AppSession session) => emit(_read(session, state.view, state.days, _picked));

  void show(DailyView view) => emit(_read(session, view, state.days, _picked));
  void setDays(int days) => emit(_read(session, state.view, days, _picked));
  void choose(String id) => emit(_read(session, state.view, state.days, _picked = id));

  /// Moves the item at [index] up (-1) or down (1).
  List<Op> swapOps(int index, int by) {
    final next = [...state.items];
    final other = index + by;
    final moved = next[index];
    next[index] = next[other];
    next[other] = moved;
    return [
      for (final (order, value) in next.indexed)
        if (value.order != order) Put(value.copyWith(order: order)),
    ];
  }

  Op removeOp(RoutineItem item) => Put(item.copyWith(archived: () => true));
  Op restoreOp(RoutineItem item) => Put(item.copyWith(archived: () => false));

  /// Saves the item sheet. [builtInName] is the app's own word for the kind of the item.
  Op saveOp(RoutineItem? item, {required String title, required String builtInName, required ShowOn show, required List<int> weekdays, required bool repeat}) {
    final profileId = session.profile.id;
    final base =
        item ??
        RoutineItem(
          id: newId(),
          profileId: profileId,
          kind: RoutineKind.custom,
          repeat: repeat,
          show: RoutineShow.daily,
          order: activeItems(session.data, profileId).fold(0, (n, i) => i.order > n ? i.order : n) + 1,
        );
    final name = title.trim();
    // A built-in keeps following the language until she renames it.
    final own = name != builtInName || base.kind == RoutineKind.custom;
    return Put(
      base.copyWith(
        repeat: repeat,
        show: switch (show) {
          ShowOn.daily => RoutineShow.daily,
          ShowOn.period => RoutineShow.period,
          ShowOn.weekdays => RoutineShow.weekdays([...weekdays]..sort()),
        },
        name: () => own ? name : null,
      ),
    );
  }
}
