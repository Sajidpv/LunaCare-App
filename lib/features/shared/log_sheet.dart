/// Port of src/components/LogSheet.tsx: the form for one day, and its view model.
library;

import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart' hide Flow;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/navigation.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../data/store.dart';
import '../../domain/age.dart';
import '../../domain/contra.dart';
import '../../domain/cycle/method.dart';
import '../../domain/gates.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import 'day_log.dart';
import 'faces.dart';
import 'sex_fields.dart';
import 'symptom_field.dart';

Future<void> showLogSheet(BuildContext context, ISODate date) => showLcSheet<void>(
  context,
  title: context.t('log.title', {'date': formatDate(date, context.lang)}),
  body: (_) => BlocProvider(create: (context) => LogViewModel(context.read<SessionCubit>(), context.store, date), child: const _LogForm()),
);

/// `Math.round(x * p) / p`, without a ".0" on whole numbers.
num _round(num x, int places) => _tidy((x * places + 0.5).floor() / places);
num _tidy(num x) => x is double && x.isFinite && x == x.truncateToDouble() ? x.toInt() : x;
String _shown(num? x) => x == null ? '' : '${_tidy(x)}';

// Waking temperatures keep two decimals: the usual rise is very small.
num _toF(num c, bool basal) => _round(c * 9 / 5 + 32, basal ? 100 : 10);
num _fromF(num f) => _round((f - 32) * 5 / 9, 100);

/// What she has chosen and typed, not saved yet.
class LogForm extends Equatable {
  const LogForm({
    this.flow,
    this.soaking = false,
    this.pain,
    this.symptoms = const [],
    this.moods = const [],
    this.sex = const SexValue(),
    this.effects = const [],
    this.leave,
    this.energy,
    this.custom = const [],
    this.own = '',
    this.mucus,
    this.basal = false,
    this.note = '',
    this.sleep = '',
    this.temp = '',
    this.weight = '',
    this.errors = const {},
  });

  factory LogForm.of(DayLog? saved, TempUnit unit) => LogForm(
    flow: saved?.flow,
    soaking: saved?.soaking ?? false,
    pain: saved?.pain,
    symptoms: saved?.symptoms ?? const [],
    moods: saved?.moods ?? const [],
    sex: SexValue(intimacy: saved?.intimacy, sex: saved?.sex, ec: saved?.ec),
    effects: saved?.effects ?? const [],
    leave: saved?.leave,
    energy: saved?.energy,
    custom: saved?.custom ?? const [],
    mucus: saved?.mucus,
    basal: saved?.basal ?? false,
    note: saved?.note ?? '',
    sleep: _shown(saved?.sleepH),
    temp: _shown(saved?.tempC == null || unit != TempUnit.f ? saved?.tempC : _toF(saved!.tempC!, saved.basal ?? false)),
    weight: _shown(saved?.weightKg),
  );

  final Flow? flow;
  final bool soaking;
  final int? pain;
  final List<SymptomId> symptoms;
  final List<MoodId> moods;
  final SexValue sex;
  final List<EffectId> effects;
  final Leave? leave;
  final int? energy;
  final List<String> custom;
  final String own;
  final Mucus? mucus;
  final bool basal;
  final String note;
  final String sleep;
  final String temp;
  final String weight;

  /// The range a number had to be in, by field.
  final Map<String, (num, num)> errors;

  LogForm copyWith({
    Flow? Function()? flow,
    bool? soaking,
    int? Function()? pain,
    List<SymptomId>? symptoms,
    List<MoodId>? moods,
    SexValue? sex,
    List<EffectId>? effects,
    Leave? Function()? leave,
    int? Function()? energy,
    List<String>? custom,
    String? own,
    Mucus? Function()? mucus,
    bool? basal,
    String? note,
    String? sleep,
    String? temp,
    String? weight,
    Map<String, (num, num)>? errors,
  }) => LogForm(
    flow: flow == null ? this.flow : flow(),
    soaking: soaking ?? this.soaking,
    pain: pain == null ? this.pain : pain(),
    symptoms: symptoms ?? this.symptoms,
    moods: moods ?? this.moods,
    sex: sex ?? this.sex,
    effects: effects ?? this.effects,
    leave: leave == null ? this.leave : leave(),
    energy: energy == null ? this.energy : energy(),
    custom: custom ?? this.custom,
    own: own ?? this.own,
    mucus: mucus == null ? this.mucus : mucus(),
    basal: basal ?? this.basal,
    note: note ?? this.note,
    sleep: sleep ?? this.sleep,
    temp: temp ?? this.temp,
    weight: weight ?? this.weight,
    errors: errors ?? this.errors,
  );

  @override
  List<Object?> get props => [
    flow, soaking, pain, symptoms, moods, sex, effects, leave, energy, custom, own, mucus, basal, note, sleep, temp, weight, errors, //
  ];
}

/// Which parts of the form her profile and settings ask for.
class LogShows extends Equatable {
  const LogShows({
    required this.ownList,
    required this.unit,
    required this.cup,
    required this.peri,
    required this.weight,
    required this.private,
    required this.intimacy,
    required this.effects,
    required this.sexOffer,
    required this.mucus,
    required this.basal,
  });

  factory LogShows.of(AppSession s) {
    final AppSession(:profile, :prefs, :today) = s;
    final method = currentUse(profile);
    // TODO(D2): isTeen is src/lib/bodysigns.ts.
    final bodySigns = profile.bodySigns;
    final teen = profile.stage == Stage.firstPeriods || isMinor(profile, today) || (bodySigns != null && bodySigns.adult != true);
    final private = !prefs.discreet && profile.stage != Stage.firstPeriods && !isMinor(profile, today);
    return LogShows(
      ownList: profile.customSymptoms ?? const [],
      unit: prefs.tempUnit,
      cup: profile.products?.using.contains(ProductId.cup) ?? false,
      peri: (profile.peri?.on ?? false) && profile.stage == Stage.cycling,
      weight: !teen && profile.stage != Stage.pregnant,
      private: private,
      intimacy: private && profile.showIntimacy,
      effects: private && profile.stage == Stage.cycling && method != null && (profile.contra?.show ?? false),
      sexOffer: private && sexOfferShown(profile, today),
      mucus: (profile.bodyNotes?.mucus ?? false) && bodyGate(profile, today),
      basal: (profile.bodyNotes?.basal ?? false) && bodyGate(profile, today),
    );
  }

  final List<String> ownList;
  final TempUnit unit;
  final bool cup, peri, weight, private, intimacy, effects, sexOffer, mucus, basal;

  @override
  List<Object?> get props => [ownList, unit, cup, peri, weight, private, intimacy, effects, sexOffer, mucus, basal];
}

class LogState extends Equatable {
  const LogState(this.form, this.shows);
  final LogForm form;
  final LogShows shows;

  @override
  List<Object?> get props => [form, shows];
}

/// The numbers of a form that may be saved.
typedef LogNumbers = ({num? sleepH, num? tempC, num? weightKg});

class LogViewModel extends SessionViewModel<LogState> implements SymptomModel {
  LogViewModel(SessionCubit session, this.store, this.date)
    : super(session, (s) => LogState(LogForm.of(s.logs.where((l) => l.date == date).firstOrNull, s.prefs.tempUnit), LogShows.of(s)));

  final LunaStore store;
  final ISODate date;

  /// Her choices stay; only what is shown follows the profile.
  @override
  void onSession(AppSession session) => emit(LogState(state.form, LogShows.of(session)));

  void change(LogForm Function(LogForm form) edit) => emit(LogState(edit(state.form), state.shows));

  DayLog? get saved => session.logs.where((l) => l.date == date).firstOrNull;

  @override
  List<SymptomId> get symptoms => state.form.symptoms;
  @override
  List<String> get custom => state.form.custom;
  @override
  List<String> get ownList => <String>{...state.shows.ownList, ...state.form.custom}.toList();
  @override
  bool get intimacy => state.shows.intimacy;
  @override
  void setSymptoms(List<SymptomId> value) => change((f) => f.copyWith(symptoms: value));
  @override
  void setCustom(List<String> value) => change((f) => f.copyWith(custom: value));

  /// Her word is kept with the profile, so it is one tap next time.
  @override
  void addOwn(String word) {
    final name = word.trim();
    if (name.isEmpty) return;
    final all = ownList;
    if (!custom.contains(name)) setCustom([...custom, name]);
    change((f) => f.copyWith(own: ''));
    if (!all.contains(name)) {
      unawaited(
        store.commit([
          Put(session.profile.copyWith(customSymptoms: () => [...all, name])),
        ]),
      );
    }
  }

  /// Checks the numbers. Null if one is out of range, which the form then says.
  LogNumbers? check() {
    final form = state.form;
    final bad = <String, (num, num)>{};
    num? read(String key, String value, (num, num) range) {
      if (value.trim().isEmpty) return null;
      final n = double.tryParse(value.trim());
      if (n == null || !n.isFinite || n < range.$1 || n > range.$2) bad[key] = range;
      return n == null ? null : _tidy(n);
    }

    final sleepH = read('sleep', form.sleep, Limits.sleepH);
    final temp = read('temp', form.temp, state.shows.unit == TempUnit.f ? (93.2, 109.4) : Limits.tempC);
    final weightKg = read('weight', form.weight, Limits.weightKg);
    change((f) => f.copyWith(errors: bad));
    if (bad.isNotEmpty) return null;
    final tempC = temp == null || state.shows.unit != TempUnit.f ? temp : _fromF(temp);
    return (sleepH: sleepH, tempC: tempC, weightKg: weightKg);
  }

  /// After the emergency pill this cycle says nothing about her usual one.
  void excludeCycleAfterPill() {
    if (!state.shows.intimacy || state.form.sex.ec != EcKind.pill) return;
    final before = session.periods.where((p) => p.start.compareTo(date) <= 0).toList()..sort((a, b) => a.start.compareTo(b.start));
    final current = before.lastOrNull;
    if (current != null && !(current.excludeCycle ?? false)) unawaited(store.commit([Put(current.copyWith(excludeCycle: () => true))]));
  }

  /// The day as it will be saved. Parts that are not shown are left as they were.
  DayLog apply(DayLog log, LogNumbers numbers) {
    final f = state.form;
    final shows = state.shows;
    final method = currentUse(session.profile)?.method;
    final by = f.sex.sex?.by;
    // Withdrawal alone is not protection.
    final withdrawalOnly = method == MethodId.withdrawal && by?.length == 1 && by!.single == SexBy.method;
    final note = f.note.trim();
    return log.copyWith(
      flow: () => f.flow,
      soaking: () => f.soaking ? true : null,
      pain: () => f.pain,
      symptoms: f.symptoms,
      moods: f.moods,
      sleepH: () => numbers.sleepH,
      tempC: () => numbers.tempC,
      weightKg: shows.weight ? () => numbers.weightKg : null,
      intimacy: shows.intimacy ? () => withdrawalOnly ? Intimacy.unprotected : f.sex.intimacy : null,
      sex: shows.intimacy ? () => f.sex.sex : null,
      ec: shows.intimacy ? () => f.sex.ec : null,
      effects: shows.effects ? () => f.effects.isEmpty ? null : f.effects : null,
      leave: () => f.leave,
      energy: () => f.energy,
      custom: () => f.custom.isEmpty ? null : f.custom,
      note: () => note.isEmpty ? null : note,
      mucus: shows.mucus ? () => f.mucus : null,
      basal: shows.basal ? () => f.basal && numbers.tempC != null ? true : null : null,
    );
  }

  /// Copper IUD used as emergency contraception can become her method.
  bool offersCopper(EcKind? before) =>
      state.shows.intimacy && state.form.sex.ec == EcKind.iud && before != EcKind.iud && currentUse(session.profile)?.method != MethodId.copper;

  void useCopper() => unawaited(store.commit([Put(setMethod(session.profile, MethodUse(id: newId(), method: MethodId.copper, start: date)))]));
}

class _LogForm extends StatefulWidget {
  const _LogForm();

  @override
  State<_LogForm> createState() => _LogFormState();
}

class _LogFormState extends State<_LogForm> {
  /// One save at a time, however often she taps.
  bool _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    final model = context.read<LogViewModel>();
    final numbers = model.check();
    if (numbers == null) return;
    _busy = true;
    final before = model.saved?.ec;
    model.excludeCycleAfterPill();
    await saveDayLogAsked(context, model.date, (log) => model.apply(log, numbers));
    if (!mounted) return;
    if (model.offersCopper(before)) {
      final yes = await askLc(context, title: context.t('ec.iud'), body: context.t('ec.saveIud'), confirm: context.t('action.yes'));
      if (!mounted) return;
      if (yes) model.useCopper();
    }
    Navigator.pop(context);
  }

  void _openVisits() {
    final root = Navigator.of(context, rootNavigator: true).context;
    Navigator.pop(context);
    root.open(Routes.visits);
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<LogViewModel, LogState>(builder: _view);

  Widget _view(BuildContext context, LogState state) {
    final model = context.read<LogViewModel>();
    final LogState(:form, :shows) = state;
    final change = model.change;
    String? error(String key) => switch (form.errors[key]) {
      (final min, final max) => context.t('log.range', {'min': min, 'max': max}),
      null => null,
    };

    final symptomFields = [
      SymptomField(model: model),
      if (model.ownList.isNotEmpty)
        Multi<String>(label: context.t('log.ownList'), value: form.custom, onChanged: model.setCustom, options: [for (final s in model.ownList) (s, s)]),
      LcField(
        label: context.t('log.own'),
        value: form.own,
        maxLength: Limits.name,
        onChanged: (v) => change((f) => f.copyWith(own: v)),
      ),
      LcButton(context.t('log.ownAdd'), wide: true, onTap: form.own.trim().isEmpty || model.ownList.length >= 20 ? null : () => model.addOwn(form.own)),
    ];
    final moodField = Multi<MoodId>(
      label: context.t('log.mood'),
      value: form.moods,
      onChanged: (v) => change((f) => f.copyWith(moods: v)),
      options: moodOptions(context),
    );
    final sleepField = LcField(
      label: context.t('log.sleep'),
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      value: form.sleep,
      error: error('sleep'),
      onChanged: (v) => change((f) => f.copyWith(sleep: v)),
    );

    return FormColumn(
      children: [
        // Perimenopause notes ask the symptoms, sleep and mood first.
        if (shows.peri) ...[...symptomFields, sleepField, moodField],
        Choice<Flow>(
          label: context.t('log.flow'),
          clearable: true,
          value: form.flow,
          onChanged: (v) => change((f) => f.copyWith(flow: () => v)),
          options: [for (final x in Flow.values) (x, context.t('flow.${x.name}'))],
        ),
        LcSwitch(
          label: context.t(shows.cup ? 'log.soakingCup' : 'log.soaking'),
          value: form.soaking,
          onChanged: (v) => change((f) => f.copyWith(soaking: v)),
        ),
        Choice<int>(
          label: context.t('log.pain'),
          clearable: true,
          value: form.pain,
          onChanged: (v) => change((f) => f.copyWith(pain: () => v)),
          options: painOptions(context),
        ),
        Choice<int>(
          label: context.t('log.energy'),
          clearable: true,
          value: form.energy,
          onChanged: (v) => change((f) => f.copyWith(energy: () => v)),
          options: energyOptions(context),
        ),
        if (!shows.peri) ...[...symptomFields, moodField, sleepField],
        if (shows.mucus) ...[
          Choice<Mucus>(
            label: context.t('body.mucus'),
            hint: context.t('body.caution'),
            clearable: true,
            value: form.mucus,
            onChanged: (v) => change((f) => f.copyWith(mucus: () => v)),
            options: [for (final m in Mucus.values) (m, context.t('mucus.${m.name}'))],
          ),
          Text(context.t('body.discharge'), style: context.type.small),
        ],
        LcField(
          label: context.t('log.temp', {'unit': wireOf(shows.unit)}),
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          value: form.temp,
          error: error('temp'),
          onChanged: (v) => change((f) => f.copyWith(temp: v)),
        ),
        if (shows.basal)
          LcSwitch(
            label: context.t('body.basal'),
            hint: context.t('body.caution'),
            value: form.basal,
            onChanged: (v) => change((f) => f.copyWith(basal: v)),
          ),
        if (shows.weight)
          LcField(
            label: context.t('log.weight'),
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            value: form.weight,
            error: error('weight'),
            onChanged: (v) => change((f) => f.copyWith(weight: v)),
          ),
        if (shows.intimacy)
          SexFields(
            value: form.sex,
            onChanged: (v) => change((f) => f.copyWith(sex: v)),
          ),
        if (shows.sexOffer) const SexOffer(),
        if (shows.effects)
          Effects(
            value: form.effects,
            onChanged: (v) => change((f) => f.copyWith(effects: v)),
            symptoms: form.symptoms,
            onSymptoms: model.setSymptoms,
          ),
        Choice<Leave>(
          label: context.t('log.leave'),
          clearable: true,
          value: form.leave,
          onChanged: (v) => change((f) => f.copyWith(leave: () => v)),
          options: [for (final l in Leave.values) (l, context.t('leave.${l.name}'))],
        ),
        LcField(
          label: context.t('log.note'),
          lines: 3,
          value: form.note,
          maxLength: Limits.note,
          onChanged: (v) => change((f) => f.copyWith(note: v)),
        ),
        LcButton(context.t('log.asks'), kind: ButtonKind.plain, wide: true, href: Routes.visits, onTap: _openVisits),
        ActionRow(
          children: [
            LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: _submit),
          ],
        ),
      ],
    );
  }
}
