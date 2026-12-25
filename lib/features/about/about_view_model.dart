library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../domain/models.dart';

class AboutState extends Equatable {
  const AboutState({required this.pregnant, required this.discreet});
  final bool pregnant;
  final bool discreet;

  @override
  List<Object?> get props => [pregnant, discreet];
}

class AboutViewModel extends SessionViewModel<AboutState> {
  AboutViewModel(SessionCubit session) : super(session, (s) => AboutState(pregnant: s.profile.stage == Stage.pregnant, discreet: s.prefs.discreet));
}
