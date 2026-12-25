/// What she has ticked for the doctor summary, and the facts that go with it.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../domain/age.dart';
import '../../domain/bodysigns.dart';
import '../../domain/care_summary.dart';
import '../../domain/models.dart';
import '../../domain/summary.dart';

/// Which switches this profile is offered.
typedef DoctorOffers = ({
  bool noWeight,
  bool intimacy,
  bool contra,
  bool pill,
  bool peri,
  bool cup,
  bool signs,
  bool signWeight,
  bool signWaist,
  bool preg,
  bool asha,
});

class DoctorChoices extends Equatable {
  const DoctorChoices({
    required this.lang,
    this.withName = false,
    this.told = false,
    this.options = noExtras,
    this.care = noCare,
    this.questions,
    this.allSymptoms = false,
  });

  /// The language of the page for the doctor.
  final Lang lang;
  final bool withName;
  final bool told;
  final SummaryOptions options;
  final CareOptions care;

  /// Null: the three it starts with, in [lang].
  final List<String>? questions;
  final bool allSymptoms;

  DoctorChoices copyWith({
    Lang? lang,
    bool? withName,
    bool? told,
    SummaryOptions? options,
    CareOptions? care,
    List<String>? Function()? questions,
    bool? allSymptoms,
  }) => DoctorChoices(
    lang: lang ?? this.lang,
    withName: withName ?? this.withName,
    told: told ?? this.told,
    options: options ?? this.options,
    care: care ?? this.care,
    questions: questions == null ? this.questions : questions(),
    allSymptoms: allSymptoms ?? this.allSymptoms,
  );

  @override
  List<Object?> get props => [lang, withName, told, options, care, questions, allSymptoms];
}

class DoctorState extends Equatable {
  const DoctorState({required this.choices, required this.profile, required this.today, required this.offers, required this.facts, required this.care});
  final DoctorChoices choices;
  final Profile profile;
  final String today;
  final DoctorOffers offers;
  final DoctorSummary facts;
  final CareSummary care;

  @override
  List<Object?> get props => [choices, profile, today, offers, facts, care];
}

class DoctorViewModel extends SessionViewModel<DoctorState> {
  DoctorViewModel(SessionCubit session) : super(session, (s) => _read(s, DoctorChoices(lang: s.prefs.lang)));

  static DoctorState _read(AppSession s, DoctorChoices choices) {
    final AppSession(:data, :profile, :today) = s;
    final content = visibleContent(profile, today);
    final signs = content.mode == BodyMode.adult || content.mode == BodyMode.teen;
    final adult = profile.stage != Stage.firstPeriods && !isMinor(profile, today);
    return DoctorState(
      choices: choices,
      profile: profile,
      today: today,
      offers: (
        noWeight: isTeen(profile, today) || profile.stage == Stage.pregnant,
        intimacy: profile.showIntimacy && adult,
        contra: profile.contra != null && adult,
        pill: data.items.any((i) => i.profileId == profile.id && i.when == Schedule.pack),
        peri: (profile.peri?.on ?? false) && profile.stage == Stage.cycling,
        cup: data.ticks.any((x) => x.profileId == profile.id && x.amountMl != null),
        signs: signs,
        signWeight: content.weight,
        signWaist: content.waist,
        preg: profile.stage == Stage.pregnant,
        asha: data.ashaLog.any((a) => a.profileId == profile.id),
      ),
      facts: doctorSummary(data, profile, today, choices.options),
      care: careSummary(data, profile, today, choices.care),
    );
  }

  @override
  void onSession(AppSession session) => emit(_read(session, state.choices));

  void _choose(DoctorChoices choices) => emit(_read(session, choices));

  void change(DoctorChoices Function(DoctorChoices c) edit) => _choose(edit(state.choices));

  /// Another language starts the questions again.
  void setLang(Lang lang) => _choose(state.choices.copyWith(lang: lang, questions: () => null));

  void setOptions(SummaryOptions options) => _choose(state.choices.copyWith(options: options));

  void setCare(CareOptions care) => _choose(state.choices.copyWith(care: care));

  /// Leaves one visit out of the summary.
  void hideVisit(String id) => setCare(state.choices.care.copyWith(hidden: [...state.choices.care.hidden, id]));
}
