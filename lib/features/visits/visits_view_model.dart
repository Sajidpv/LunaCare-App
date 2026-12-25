/// Her visits, searched and filtered. Part of src/app/visits/page.tsx.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../domain/models.dart';
import '../../domain/visits.dart';

class VisitRow extends Equatable {
  const VisitRow(this.visit, {required this.open, this.next});
  final Visit visit;

  /// Tests still to do.
  final int open;

  /// The day of the linked appointment.
  final ISODate? next;

  @override
  List<Object?> get props => [visit, open, next];
}

class VisitsState extends Equatable {
  const VisitsState({required this.query, required this.openOnly, required this.any, required this.rows});
  final String query;
  final bool openOnly;

  /// There is at least one visit, shown or not.
  final bool any;
  final List<VisitRow> rows;

  @override
  List<Object?> get props => [query, openOnly, any, rows];
}

VisitsState _read(AppSession session, String query, bool openOnly) {
  final data = session.data;
  final mine = [
    for (final v in data.visits)
      if (v.profileId == session.profile.id) v,
  ];
  return VisitsState(
    query: query,
    openOnly: openOnly,
    any: mine.isNotEmpty,
    rows: [
      for (final v in searchVisits(mine, query, openOnly))
        VisitRow(v, open: openTests(v).length, next: data.plans.where((p) => p.id == v.planId).firstOrNull?.start),
    ],
  );
}

class VisitsViewModel extends SessionViewModel<VisitsState> {
  VisitsViewModel(SessionCubit session) : super(session, (s) => _read(s, '', false));

  @override
  void onSession(AppSession session) => emit(_read(session, state.query, state.openOnly));

  void search(String query) => emit(_read(session, query, state.openOnly));
  void showOpenOnly(bool on) => emit(_read(session, state.query, on));
}
