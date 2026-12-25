/// The four check-ups, the birth plan, and what she changes on them.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/ids.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/pregnancy/checks.dart';
import 'weeks_view_model.dart' show pregnancyNow;

/// One check-up. [from] is '' when there are no dates to count from.
class CheckRow extends Equatable {
  const CheckRow({required this.slot, this.from = '', this.to = '', this.plan, this.passed = false});
  final PlanSlot slot;
  final ISODate from;
  final ISODate to;
  final Plan? plan;
  final bool passed;

  @override
  List<Object?> get props => [slot, from, to, plan, passed];
}

class ChecksState extends Equatable {
  const ChecksState({required this.rows, required this.ticked, required this.today});
  final List<CheckRow> rows;

  /// The things of the birth plan she has.
  final List<String> ticked;
  final ISODate today;

  /// The latest date the sheet takes.
  ISODate get lastDate => '${int.parse(today.substring(0, 4)) + 5}-12-31';

  @override
  List<Object?> get props => [rows, ticked, today];
}

class ChecksViewModel extends SessionViewModel<ChecksState> {
  ChecksViewModel(SessionCubit session) : super(session, _read);

  static ChecksState _read(AppSession s) {
    final progress = pregnancyNow(s);
    final mine = s.data.plans.where((p) => p.profileId == s.profile.id).toList();
    return ChecksState(
      // Without dates there are no windows, but a date can still be added.
      rows: progress != null
          ? [for (final w in checkWindows(progress.lmp, mine, s.today)) CheckRow(slot: w.slot, from: w.from, to: w.to, plan: w.plan, passed: w.passed)]
          : [for (final v in checkVisits) CheckRow(slot: v.slot, plan: mine.where((p) => p.slot == v.slot).firstOrNull)],
      ticked: s.profile.birthPlan ?? const [],
      today: s.today,
    );
  }

  /// The date of check-up [n] (from 1) as a plan. [title] names a new one.
  List<Op> dated(int n, ISODate date, String title) {
    final old = state.rows[n - 1].plan;
    return [
      Put(
        Plan(
          id: old?.id ?? newId(),
          profileId: session.profile.id,
          title: old?.title ?? title,
          start: date,
          end: date,
          kind: PlanKind.appointment,
          slot: checkVisits[n - 1].slot,
          done: old?.done == true ? true : null,
        ),
      ),
    ];
  }

  List<Op> done(Plan plan, bool done) => [Put(plan.copyWith(done: () => done))];

  List<Op> birth(String item, bool on) => [
    Put(session.profile.copyWith(birthPlan: () => on ? [...state.ticked, item] : [...state.ticked.where((x) => x != item)])),
  ];
}
