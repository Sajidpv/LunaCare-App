/// What the Body signs page shows. It never combines signs into a verdict.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../domain/bodysigns.dart';

class SignsState extends Equatable {
  const SignsState({required this.content, this.weeks = const [], this.facts, this.table = false});
  final BodyContent content;

  /// The last 12 weeks, oldest first. Empty when off or pregnant.
  final List<BodyWeek> weeks;
  final CycleFacts? facts;

  /// The 12 weeks as tables, not as bars.
  final bool table;

  @override
  List<Object?> get props => [content, weeks, facts, table];
}

class SignsViewModel extends SessionViewModel<SignsState> {
  SignsViewModel(SessionCubit session) : super(session, _read);

  static SignsState _read(AppSession s, {bool table = false}) {
    final content = visibleContent(s.profile, s.today);
    if (content.mode == BodyMode.off || content.mode == BodyMode.pregnant) return SignsState(content: content, table: table);
    return SignsState(
      content: content,
      weeks: summary(s.data, s.profile.id, s.today),
      facts: cycleFacts(s.data.periods.where((p) => p.profileId == s.profile.id).toList(), s.profile, s.today),
      table: table,
    );
  }

  @override
  void onSession(AppSession session) => emit(_read(session, table: state.table));

  void toggleTable() => emit(SignsState(content: state.content, weeks: state.weeks, facts: state.facts, table: !state.table));
}
