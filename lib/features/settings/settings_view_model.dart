/// The view models of Settings: the list, and the two groups that are read until Edit is
/// tapped (port of useEditable and the views of src/app/settings/page.tsx).
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../data/store.dart';
import '../../domain/age.dart';
import '../../domain/cycle/pregnancy.dart';
import '../../domain/models.dart';
import '../shared/profile_fields.dart';

class SettingsState extends Equatable {
  const SettingsState({
    required this.name,
    required this.stage,
    required this.method,
    required this.pregnancy,
    required this.pinOn,
    required this.lang,
    this.lastBackup,
  });
  final String name;
  final Stage stage;

  /// The contraception row is shown.
  final bool method;

  /// The pregnancy pages row is shown.
  final bool pregnancy;
  final bool pinOn;
  final Lang lang;
  final ISODate? lastBackup;

  @override
  List<Object?> get props => [name, stage, method, pregnancy, pinOn, lang, lastBackup];
}

class SettingsViewModel extends SessionViewModel<SettingsState> {
  SettingsViewModel(SessionCubit session) : super(session, (s) => _read(s, session.store.state.pinEnabled));

  static SettingsState _read(AppSession s, bool pinOn) {
    final p = s.profile;
    final at = DateTime.tryParse(s.prefs.lastBackupAt ?? '');
    return SettingsState(
      name: p.name,
      stage: p.stage,
      method: p.stage == Stage.cycling && !isMinor(p, s.today),
      pregnancy: p.stage == Stage.pregnant || p.pastPregnancies.isNotEmpty || p.pregView != null,
      pinOn: pinOn,
      lang: s.prefs.lang,
      lastBackup: at == null ? null : todayLocal(at.toLocal()),
    );
  }
}

class EditState<D> extends Equatable {
  const EditState({required this.profile, required this.today, required this.current, this.draft, this.errors = const {}});
  final Profile profile;
  final ISODate today;

  /// The stored values.
  final D current;

  /// The unsaved ones; null while reading.
  final D? draft;

  /// Field to translation key.
  final Map<String, String> errors;

  bool get editing => draft != null;
  bool get dirty => draft != null && draft != current;

  @override
  List<Object?> get props => [profile, today, current, draft, errors];
}

/// A group that is read until Edit is tapped. An unfinished edit is kept (in [drafts], in
/// memory only) while the app stays open.
abstract class EditableViewModel<D extends Object> extends SessionViewModel<EditState<D>> {
  EditableViewModel(SessionCubit session, this.drafts, this.view, D Function(Profile profile) read)
    : store = session.store,
      key = '${session.session!.profile.id}:$view',
      super(session, (s) => EditState(profile: s.profile, today: s.today, current: read(s.profile), draft: drafts['${s.profile.id}:$view'] as D?));

  final LunaStore store;
  final Map<String, Object> drafts;
  final String view;
  final String key;

  @override
  void onSession(AppSession session) {
    final errors = state.errors;
    super.onSession(session);
    if (errors.isNotEmpty) _emit(state.draft, errors);
  }

  void _emit(D? draft, Map<String, String> errors) =>
      emit(EditState(profile: state.profile, today: state.today, current: state.current, draft: draft, errors: errors));

  /// Something typed and not saved is still waiting.
  bool get unsaved => !isClosed && state.dirty && drafts.containsKey(key);

  void start() => change(state.current);

  void change(D draft) {
    drafts[key] = draft;
    _emit(draft, state.errors);
  }

  void stop() {
    drafts.remove(key);
    _emit(null, const {});
  }

  void fail(Map<String, String> errors) => _emit(state.draft, errors);

  void put(Profile next) => store.commit([Put(next)]);
}

class ProfileDraft extends Equatable {
  const ProfileDraft({required this.name, required this.stage, required this.who, required this.basis, required this.pregDate});

  factory ProfileDraft.of(Profile p) =>
      ProfileDraft(name: p.name, stage: p.stage, who: whoOf(p), basis: p.pregnancy?.basis ?? PregnancyBasis.lmp, pregDate: p.pregnancy?.date ?? '');

  final String name;
  final Stage stage;
  final Who who;
  final PregnancyBasis basis;

  /// '' when not given.
  final String pregDate;

  ProfileDraft copyWith({String? name, Stage? stage, Who? who, PregnancyBasis? basis, String? pregDate}) =>
      ProfileDraft(name: name ?? this.name, stage: stage ?? this.stage, who: who ?? this.who, basis: basis ?? this.basis, pregDate: pregDate ?? this.pregDate);

  @override
  List<Object?> get props => [name, stage, who, basis, pregDate];
}

class ProfileViewModel extends EditableViewModel<ProfileDraft> {
  ProfileViewModel(SessionCubit session, Map<String, Object> drafts) : super(session, drafts, 'profile', ProfileDraft.of);

  /// `stopped`: a pregnancy was ended by this save.
  ({bool saved, bool stopped}) submit() {
    const no = (saved: false, stopped: false);
    final draft = state.draft;
    if (draft == null) return no;
    final profile = session.profile;
    final today = session.today;
    final name = draft.name.trim();
    if (name.isEmpty) {
      fail({'name': 'set.nameNeeded'});
      return no;
    }
    fail(const {});
    var next = profile;
    var stopped = false;
    if (draft.stage != profile.stage) {
      final pregnant = profile.stage == Stage.pregnant;
      stopped = pregnant;
      final base = pregnant && profile.pregnancy != null ? stopPregnancy(profile, today) : profile;
      next = base.copyWith(stage: draft.stage, showFertile: draft.stage == Stage.cycling && (profile.stage != Stage.cycling || base.showFertile));
    }
    final current = state.current;
    if (draft.stage == Stage.pregnant && draft.pregDate.isNotEmpty && (draft.pregDate != current.pregDate || draft.basis != current.basis)) {
      final (:min, :max) = pregnancyRange(draft.basis, today);
      if (draft.pregDate.compareTo(min) < 0 || draft.pregDate.compareTo(max) > 0) {
        fail({'name': 'set.badDate'});
        // As in the web app: the pregnancy that was stopped is not stored either.
        return (saved: false, stopped: stopped);
      }
      next = next.copyWith(
        pregnancy: () => PregnancyInfo(basis: draft.basis, date: draft.pregDate, startedOn: profile.pregnancy?.startedOn ?? today),
      );
    }
    put(withWho(next.copyWith(name: name), draft.who));
    stop();
    return (saved: true, stopped: stopped);
  }

  /// Deletes this profile and everything of hers, and opens another.
  Future<void> remove() async {
    final data = store.state.data;
    final id = session.profile.id;
    final other = data.profiles.where((p) => p.id != id).firstOrNull?.id;
    if (other == null) return;
    // A family event is everyone's, so it moves to someone who stays.
    final family = data.plans.where((p) => (p.family ?? false) && p.profileId == id).toList();
    final moved = {for (final p in family) p.id};
    final ops = <Op>[
      for (final kind in Kind.values)
        for (final x in data.of(kind))
          if (kind == Kind.profiles ? x.id == id : x.toJson()['profileId'] == id && !(kind == Kind.plans && moved.contains(x.id))) Remove(kind, x.id),
      for (final p in family) Put(p.copyWith(profileId: other)),
    ];
    drafts
      ..remove('$id:profile')
      ..remove('$id:cycle');
    final chosen = store.setPrefs((p) => p.copyWith(activeProfileId: () => other));
    final saved = store.commit(ops);
    await Future.wait([chosen, saved]);
  }
}

class CycleDraft extends Equatable {
  const CycleDraft({
    this.typicalCycle,
    this.typicalPeriod,
    required this.alwaysUseTypical,
    required this.hormonal,
    required this.showFertile,
    required this.showIntimacy,
    required this.showList,
  });

  factory CycleDraft.of(Profile p) => CycleDraft(
    typicalCycle: p.typicalCycle,
    typicalPeriod: p.typicalPeriod,
    alwaysUseTypical: p.alwaysUseTypical,
    hormonal: p.hormonal,
    showFertile: p.showFertile,
    showIntimacy: p.showIntimacy,
    showList: !(p.daily?.hidden ?? false),
  );

  final int? typicalCycle;
  final int? typicalPeriod;
  final bool alwaysUseTypical;
  final bool hormonal;
  final bool showFertile;
  final bool showIntimacy;
  final bool showList;

  /// The two numbers can be emptied, so they take a function.
  CycleDraft copyWith({
    int? Function()? typicalCycle,
    int? Function()? typicalPeriod,
    bool? alwaysUseTypical,
    bool? hormonal,
    bool? showFertile,
    bool? showIntimacy,
    bool? showList,
  }) => CycleDraft(
    typicalCycle: typicalCycle == null ? this.typicalCycle : typicalCycle(),
    typicalPeriod: typicalPeriod == null ? this.typicalPeriod : typicalPeriod(),
    alwaysUseTypical: alwaysUseTypical ?? this.alwaysUseTypical,
    hormonal: hormonal ?? this.hormonal,
    showFertile: showFertile ?? this.showFertile,
    showIntimacy: showIntimacy ?? this.showIntimacy,
    showList: showList ?? this.showList,
  );

  @override
  List<Object?> get props => [typicalCycle, typicalPeriod, alwaysUseTypical, hormonal, showFertile, showIntimacy, showList];
}

class CycleViewModel extends EditableViewModel<CycleDraft> {
  CycleViewModel(SessionCubit session, Map<String, Object> drafts) : super(session, drafts, 'cycle', CycleDraft.of);

  /// `askPin`: sex notes were just turned on for the first time without a PIN.
  ({bool saved, bool askPin}) submit() {
    const no = (saved: false, askPin: false);
    final draft = state.draft;
    if (draft == null) return no;
    final profile = session.profile;
    bool within(int? n, int min, int max) => n == null || (n >= min && n <= max);
    final errors = {if (!within(draft.typicalCycle, 15, 90)) 'cycle': 'set.cycleRange', if (!within(draft.typicalPeriod, 1, 14)) 'period': 'set.periodRange'};
    fail(errors);
    if (errors.isNotEmpty) return no;
    var next = profile.copyWith(
      typicalCycle: () => draft.typicalCycle,
      typicalPeriod: () => draft.typicalPeriod,
      alwaysUseTypical: draft.alwaysUseTypical,
      hormonal: draft.hormonal,
      showFertile: draft.showFertile,
      showIntimacy: draft.showIntimacy,
    );
    if (draft.showList != state.current.showList) {
      next = next.copyWith(
        daily: () => DailyPrefs(hidden: !draft.showList, presetOffered: profile.daily?.presetOffered ?? false),
      );
    }
    // Asked once, when sex notes are first turned on without a PIN.
    final askPin = next.showIntimacy && !profile.showIntimacy && !store.state.pinEnabled && (profile.dismissed['pinAsk'] ?? '').isEmpty;
    if (askPin) next = next.copyWith(dismissed: {...next.dismissed, 'pinAsk': '1'});
    put(next);
    stop();
    return (saved: true, askPin: askPin);
  }
}
