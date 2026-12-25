/// The answers of the welcome steps, and what is saved from them at the end.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/ids.dart';
import '../../data/crypto.dart';
import '../../data/store.dart';
import '../../domain/age.dart';
import '../../domain/contra.dart';
import '../../domain/cycle/periods.dart';
import '../../domain/models.dart';
import '../../domain/profile.dart';
import '../shared/profile_fields.dart' show When, noWhen, whenAnswered;

const welcomeSteps = 6;

/// What the optional questions collect (components/welcome.ts).
class Extra extends Equatable {
  const Extra({this.pcos = false, this.peri = false, this.method, this.since = '', this.products = const [], this.medicine = '', this.time = ''});
  final bool pcos;
  final bool peri;
  final MethodId? method;
  final String since;
  final List<ProductId> products;
  final String medicine;
  final String time;

  Extra copyWith({bool? pcos, bool? peri, MethodId? Function()? method, String? since, List<ProductId>? products, String? medicine, String? time}) => Extra(
    pcos: pcos ?? this.pcos,
    peri: peri ?? this.peri,
    method: method == null ? this.method : method(),
    since: since ?? this.since,
    products: products ?? this.products,
    medicine: medicine ?? this.medicine,
    time: time ?? this.time,
  );

  @override
  List<Object?> get props => [pcos, peri, method, since, products, medicine, time];
}

class WelcomeState extends Equatable {
  const WelcomeState({
    this.step = 1,
    this.name = '',
    this.month,
    this.year,
    this.stage = Stage.cycling,
    this.when = noWhen,
    this.end = '',
    this.cycle,
    this.length,
    this.extra = const Extra(),
    this.pin = '',
    this.again = '',
    this.code = '',
    this.busy = false,
    this.missing = false,
    this.error,
    this.restoring = false,
  });
  final int step;
  final String name;
  final int? month;
  final int? year;
  final Stage stage;
  final When when;
  final String end;
  final int? cycle;
  final int? length;
  final Extra extra;
  final String pin;
  final String again;

  /// The recovery code, while it is shown.
  final String code;
  final bool busy;

  /// A mandatory answer was left out.
  final bool missing;

  /// A translation key.
  final String? error;
  final bool restoring;

  WelcomeState copyWith({
    int? step,
    String? name,
    int? Function()? month,
    int? Function()? year,
    Stage? stage,
    When? when,
    String? end,
    int? Function()? cycle,
    int? Function()? length,
    Extra? extra,
    String? pin,
    String? again,
    String? code,
    bool? busy,
    bool? missing,
    String? Function()? error,
    bool? restoring,
  }) => WelcomeState(
    step: step ?? this.step,
    name: name ?? this.name,
    month: month == null ? this.month : month(),
    year: year == null ? this.year : year(),
    stage: stage ?? this.stage,
    when: when ?? this.when,
    end: end ?? this.end,
    cycle: cycle == null ? this.cycle : cycle(),
    length: length == null ? this.length : length(),
    extra: extra ?? this.extra,
    pin: pin ?? this.pin,
    again: again ?? this.again,
    code: code ?? this.code,
    busy: busy ?? this.busy,
    missing: missing ?? this.missing,
    error: error == null ? this.error : error(),
    restoring: restoring ?? this.restoring,
  );

  @override
  List<Object?> get props => [step, name, month, year, stage, when, end, cycle, length, extra, pin, again, code, busy, missing, error, restoring];
}

class WelcomeCubit extends Cubit<WelcomeState> {
  WelcomeCubit(this._store, {required this._today}) : super(const WelcomeState());
  final LunaStore _store;
  final ISODate Function() _today;

  ISODate get today => _today();

  /// Questions that are for adults only are asked when the birth date says she is one.
  bool get adult {
    final s = state;
    if (s.month == null || s.year == null || s.stage == Stage.firstPeriods) return false;
    return !isMinor(newProfile('', s.stage).copyWith(birthMonth: () => s.month, birthYear: () => s.year), today);
  }

  void chooseLanguage(Lang lang) {
    _store.setPrefs((p) => p.copyWith(lang: lang));
    emit(state.copyWith(step: 2));
  }

  void restore() => emit(state.copyWith(restoring: true));
  void typeName(String v) => emit(state.copyWith(name: v));
  void setMonth(int? v) => emit(state.copyWith(month: () => v));
  void setYear(int? v) => emit(state.copyWith(year: () => v));
  void setStage(Stage v) => emit(state.copyWith(stage: v, when: noWhen));
  void setWhen(When v) => emit(state.copyWith(when: v, error: () => null));
  void setEnd(String v) => emit(state.copyWith(end: v));
  void setCycle(int? v) => emit(state.copyWith(cycle: () => v));
  void setLength(int? v) => emit(state.copyWith(length: () => v));
  void setExtra(Extra v) => emit(state.copyWith(extra: v));
  void typePin(String v) => emit(state.copyWith(pin: v));
  void typeAgain(String v) => emit(state.copyWith(again: v));
  void hideCode() => emit(state.copyWith(code: ''));

  void back() => emit(state.copyWith(missing: false, error: () => null, code: '', step: state.step - 1));

  SavePlan _plan(String profileId) => planSave(
    const [],
    Period(id: newId(), profileId: profileId, start: state.when.start, end: state.end.isEmpty ? null : state.end),
    today: today,
    periodLength: state.length ?? 5,
  );

  void next() {
    final s = state;
    final ok = switch (s.step) {
      3 => s.name.trim().isNotEmpty && s.month != null && s.year != null,
      4 => whenAnswered(s.stage, s.when, today),
      _ => true,
    };
    emit(s.copyWith(missing: !ok));
    if (!ok) return;
    if (s.step == 4 && s.stage != Stage.pregnant && s.when.start.isNotEmpty) {
      if (_plan('check') case SaveRefused(:final reason)) {
        return emit(state.copyWith(error: () => 'period.${reason.name}'));
      }
    }
    emit(state.copyWith(error: () => null, step: s.step + 1));
  }

  /// The last button: saves at once without a PIN, else shows the recovery code first.
  Future<void> start() async {
    if (state.pin.isEmpty && state.again.isEmpty) return finish();
    if (!isValidPin(state.pin)) return emit(state.copyWith(error: () => 'lock.sixDigits'));
    if (state.pin != state.again) return emit(state.copyWith(error: () => 'lock.mismatch'));
    emit(state.copyWith(error: () => null, code: generateRecoveryCode()));
  }

  Future<void> finish([String? recovery]) async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    final s = state;
    final today = this.today;
    final adult = this.adult;
    final extra = s.extra;
    var profile = newProfile(s.name.trim(), s.stage).copyWith(birthMonth: () => s.month, birthYear: () => s.year);
    final ops = <Op>[];
    if (s.stage == Stage.pregnant) {
      if (!s.when.unknown) {
        profile = profile.copyWith(
          pregnancy: () => PregnancyInfo(basis: s.when.basis, date: s.when.pregDate, startedOn: today),
        );
      }
    } else {
      final cycle = s.cycle;
      final length = s.length;
      if (cycle != null && cycle >= 15 && cycle <= 90) profile = profile.copyWith(typicalCycle: () => cycle);
      if (length != null && length >= 1 && length <= 14) profile = profile.copyWith(typicalPeriod: () => length);
      if (s.when.start.isNotEmpty) {
        if (_plan(profile.id) case PeriodSave(:final period)) {
          ops.add(Put(period));
        }
      }
      if (extra.pcos) {
        profile = profile.copyWith(
          bodySigns: () => BodySigns(
            enabled: true,
            adult: adult,
            track: adult ? SignId.values : const [SignId.acne, SignId.hairGrowth],
            showWeight: false,
            showWaist: false,
            hideFood: false,
            level: PlanLevel.beginner,
          ),
        );
      }
      if (extra.products.isNotEmpty) {
        profile = profile.copyWith(
          products: () => Products(using: extra.products, adult: adult ? true : null),
        );
      }
    }
    if (s.stage == Stage.cycling && adult) {
      if (extra.peri) profile = profile.copyWith(peri: () => Peri(on: true, since: today));
      if (extra.method case final method?) {
        profile = setMethod(withContra(profile, adult: true), MethodUse(id: newId(), method: method, start: extra.since.isEmpty ? today : extra.since));
      }
    }
    if (extra.medicine.trim().isNotEmpty) {
      ops.add(
        Put(
          KitItem(
            id: newId(),
            profileId: profile.id,
            kind: ItemKind.medicine,
            name: extra.medicine.trim(),
            times: extra.time.isEmpty ? const [] : [extra.time],
            when: Schedule.daily,
          ),
        ),
      );
    }
    ops.insert(0, Put(profile));
    if (!await _store.commit(ops)) {
      if (!isClosed) emit(state.copyWith(busy: false));
      return;
    }
    if (recovery != null) {
      try {
        await _store.enablePin(s.pin, recovery);
      } on Object {
        // As the web app: she goes on without a PIN and can set one in Settings.
      }
    }
    await _store.setPrefs((p) => p.copyWith(onboarded: true, activeProfileId: () => profile.id));
  }
}
