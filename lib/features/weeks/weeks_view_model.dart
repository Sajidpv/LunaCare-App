/// What the pregnancy screens show: src/components/preg/*.tsx and src/app/weeks/.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/sort.dart';
import '../../domain/cycle/pregnancy.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/pregnancy/weeks.dart';
import '../shared/profile_fields.dart' show pregnancyRange;

PregView viewOf(Profile profile) => profile.pregView ?? const PregView();

/// Null when the dates are missing or do not describe a current pregnancy.
PregnancyProgress? pregnancyNow(AppSession s) {
  final info = s.profile.pregnancy;
  final progress = info == null ? null : pregnancyProgress(info, s.today);
  return (progress?.valid ?? false) ? progress : null;
}

Put _withView(Profile profile, PregView view) => Put(profile.copyWith(pregView: () => view));

/// The pregnancy part of Today.
class PregnancyHomeState extends Equatable {
  const PregnancyHomeState({
    required this.today,
    required this.progress,
    required this.view,
    required this.discreet,
    required this.hasDates,
    required this.appointments,
    this.basis = PregnancyBasis.lmp,
    this.date = '',
  });

  final ISODate today;
  final PregnancyProgress? progress;
  final PregView view;
  final bool discreet;

  /// Dates are stored, whether or not they are usable.
  final bool hasDates;
  final List<Plan> appointments;

  /// Chosen on the screen, while the dates are still to be given.
  final PregnancyBasis basis;
  final String date;

  PregnancyHomeState withDates(PregnancyBasis basis, String date) => PregnancyHomeState(
    today: today,
    progress: progress,
    view: view,
    discreet: discreet,
    hasDates: hasDates,
    appointments: appointments,
    basis: basis,
    date: date,
  );

  @override
  List<Object?> get props => [today, progress, view, discreet, hasDates, appointments, basis, date];
}

class PregnancyHomeViewModel extends SessionViewModel<PregnancyHomeState> {
  PregnancyHomeViewModel(SessionCubit session) : super(session, _read);

  static PregnancyHomeState _read(AppSession s) => PregnancyHomeState(
    today: s.today,
    progress: pregnancyNow(s),
    view: viewOf(s.profile),
    discreet: s.prefs.discreet,
    hasDates: s.profile.pregnancy != null,
    appointments: stableSorted(s.data.plans.where((p) => p.profileId == s.profile.id && p.end.compareTo(s.today) >= 0), (a, b) => a.start.compareTo(b.start)),
  );

  @override
  void onSession(AppSession session) => emit(_read(session).withDates(state.basis, state.date));

  void choose(PregnancyBasis basis, String date) => emit(state.withDates(basis, date));

  List<Op> hideWeekOps() => [_withView(session.profile, viewOf(session.profile).copyWith(week: false))];

  /// Null: the date is missing or cannot be right.
  List<Op>? dateOps() {
    final PregnancyHomeState(:basis, :date, :today) = state;
    final (:min, :max) = pregnancyRange(basis, today);
    if (date.compareTo(min) < 0 || date.compareTo(max) > 0) return null;
    return [
      Put(
        session.profile.copyWith(
          pregnancy: () => PregnancyInfo(basis: basis, date: date, startedOn: today),
        ),
      ),
    ];
  }
}

/// Week by week.
class WeekState extends Equatable {
  const WeekState({required this.baby, required this.sizes, required this.week});
  final bool baby;
  final bool sizes;
  final int week;

  WeekBand get band => weekBand(week);
  bool get showSize => sizes && hasSize(band);

  @override
  List<Object?> get props => [baby, sizes, week];
}

class WeekViewModel extends SessionViewModel<WeekState> {
  WeekViewModel(SessionCubit session) : super(session, _read);

  /// The week she turned to; null while her own is shown.
  int? _chosen;

  static WeekState _read(AppSession s, [int? chosen]) {
    final view = viewOf(s.profile);
    final own = pregnancyNow(s)?.week ?? 0;
    return WeekState(baby: view.baby, sizes: view.sizes, week: chosen ?? (own > 41 ? 41 : own));
  }

  @override
  void onSession(AppSession session) => emit(_read(session, _chosen));

  /// Weeks 0–3 share one page.
  void earlier() => _show(state.week <= 4 ? 3 : state.week - 1);
  void later() => _show(state.week < 4 ? 4 : state.week + 1);

  void _show(int week) => emit(_read(session, _chosen = week));

  List<Op> hideOps() => [_withView(session.profile, viewOf(session.profile).copyWith(baby: false))];
}

/// Food and moving.
class WeeksFoodViewModel extends SessionViewModel<({bool food, int day})> {
  WeeksFoodViewModel(SessionCubit session) : super(session, (s) => (food: viewOf(s.profile).food, day: (pregnancyNow(s)?.week ?? 0) % 7));
}

/// The pregnancy part of Settings.
class PregSettingsState extends Equatable {
  const PregSettingsState({required this.pregnant, required this.view, required this.hasNotes});
  final bool pregnant;
  final PregView view;

  /// Movement notes or tightening times of this profile.
  final bool hasNotes;

  @override
  List<Object?> get props => [pregnant, view, hasNotes];
}

class PregSettingsViewModel extends SessionViewModel<PregSettingsState> {
  PregSettingsViewModel(SessionCubit session) : super(session, _read);

  static PregSettingsState _read(AppSession s) =>
      PregSettingsState(pregnant: s.profile.stage == Stage.pregnant, view: viewOf(s.profile), hasNotes: _notes(s).isNotEmpty);

  static List<Op> _notes(AppSession s) => [
    for (final x in s.data.movements)
      if (x.profileId == s.profile.id) Remove(Kind.movements, x.id),
    for (final x in s.data.tightenings)
      if (x.profileId == s.profile.id) Remove(Kind.tightenings, x.id),
  ];

  List<Op> setOps(PregView Function(PregView view) change) => [_withView(session.profile, change(viewOf(session.profile)))];
  List<Op> deleteNotesOps() => _notes(session);
}
