/// The rules of the visit sheet (`VisitSheet` of src/app/visits/page.tsx).
library;

import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/session.dart';
import '../../core/ids.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/visits.dart';

class VisitForm extends Equatable {
  const VisitForm({
    required this.date,
    required this.doctor,
    required this.place,
    required this.reason,
    required this.said,
    required this.tests,
    required this.next,
    this.moved = const [],
  });

  /// '' when cleared.
  final String date;
  final String doctor;
  final String place;
  final String reason;
  final String said;
  final List<VisitTest> tests;
  final String next;

  /// Questions copied into [said]: marked done when the visit is saved.
  final List<String> moved;

  /// The last day a next visit may be on.
  static ISODate maxDate(ISODate today) => '${int.parse(today.substring(0, 4)) + 5}-12-31';

  bool valid(ISODate today) => date.isNotEmpty && date.compareTo(today) <= 0 && (next.isEmpty || next.compareTo(maxDate(today)) <= 0);

  VisitForm copyWith({String? date, String? doctor, String? place, String? reason, String? said, List<VisitTest>? tests, String? next, List<String>? moved}) =>
      VisitForm(
        date: date ?? this.date,
        doctor: doctor ?? this.doctor,
        place: place ?? this.place,
        reason: reason ?? this.reason,
        said: said ?? this.said,
        tests: tests ?? this.tests,
        next: next ?? this.next,
        moved: moved ?? this.moved,
      );

  @override
  List<Object?> get props => [date, doctor, place, reason, said, tests, next, moved];
}

class VisitViewModel extends Cubit<VisitForm> {
  VisitViewModel(AppSession session, {this.visit})
    : super(
        VisitForm(
          date: visit?.date ?? session.today,
          doctor: visit?.doctor ?? '',
          place: visit?.place ?? '',
          reason: visit?.reason ?? '',
          said: visit?.said ?? '',
          tests: visit?.tests ?? const [],
          next: session.data.plans.where((p) => p.id == visit?.planId).firstOrNull?.start ?? '',
        ),
      );

  final Visit? visit;

  void set(VisitForm Function(VisitForm f) edit) => emit(edit(state));

  void changeTest(int i, VisitTest Function(VisitTest t) edit) => set((f) => f.copyWith(tests: [for (final (j, t) in f.tests.indexed) j == i ? edit(t) : t]));

  void addTest() => set(
    (f) => f.copyWith(
      tests: [
        ...f.tests,
        const VisitTest(name: '', done: false),
      ],
    ),
  );

  void addToSaid(AskItem ask) {
    final said = [state.said, ask.text].where((s) => s.isNotEmpty).join('\n');
    set((f) => f.copyWith(said: said.substring(0, min(said.length, Limits.note)), moved: [...f.moved, ask.id]));
  }

  /// The visit, its appointment and the questions that were answered.
  List<Op> save(AppSession session, {required String appointment}) {
    final f = state;
    final data = session.data;
    final profileId = session.profile.id;
    final link = linkedPlan(data.plans, visit?.planId, f.next.isEmpty ? null : (date: f.next, title: appointment, profileId: profileId), newId);
    String? text(String s) => s.trim().isEmpty ? null : s.trim();
    final value = Visit(
      id: visit?.id ?? newId(),
      profileId: profileId,
      date: f.date,
      tests: [
        for (final t in f.tests)
          if (t.name.trim().isNotEmpty) VisitTest(name: t.name.trim(), done: t.done, note: text(t.note ?? '')),
      ],
      doctor: text(f.doctor),
      place: text(f.place),
      reason: text(f.reason),
      said: text(f.said),
      planId: link.planId,
    );
    return [
      Put(value),
      ...link.ops,
      for (final a in data.asks)
        if (f.moved.contains(a.id)) Put(a.copyWith(done: true)),
    ];
  }

  List<Op> remove(AppData data, {required bool alsoPlan}) {
    final plan = data.plans.where((p) => p.id == visit!.planId).firstOrNull;
    return [Remove(Kind.visits, visit!.id), if (plan != null && alsoPlan) Remove(Kind.plans, plan.id)];
  }
}
