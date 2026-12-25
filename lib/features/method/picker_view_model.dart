/// The choices of "Which method do you use now?".
library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/dates.dart';
import '../../core/ids.dart';
import '../../domain/contra.dart';
import '../../domain/cycle/method.dart';
import '../../domain/models.dart';

/// Dates are '' while empty, as in a date field.
class PickerState extends Equatable {
  const PickerState({
    required this.today,
    this.method,
    required this.start,
    this.kind,
    this.shot = '',
    this.due = '',
    this.replaceBy,
    this.afterBirth = false,
    this.birth = '',
  });
  final ISODate today;
  final MethodId? method;
  final String start;
  final MethodKind? kind;
  final String shot;
  final String due;

  /// Null: she has not touched it, and the usual date is offered.
  final String? replaceBy;
  final bool afterBirth;
  final String birth;

  /// The latest date that can be in the future.
  ISODate get ahead => '${int.parse(today.substring(0, 4)) + 15}-12-31';
  MethodKind get copperKind => kind == MethodKind.cu375 ? MethodKind.cu375 : MethodKind.cu380a;
  bool get dated => method == MethodId.implant || method == MethodId.ius || method == MethodId.copper;

  String get replace {
    if (replaceBy case final chosen?) return chosen;
    if (start.isEmpty) return '';
    return switch (method) {
      MethodId.implant => addMonths(start, 36),
      MethodId.copper => addMonths(start, copperKind == MethodKind.cu375 ? 60 : 120),
      _ => '',
    };
  }

  bool _upTo(String date, ISODate max) => date.isEmpty || date.compareTo(max) <= 0;

  bool get valid =>
      method != null &&
      start.isNotEmpty &&
      _upTo(start, today) &&
      (method != MethodId.ius || replace.isNotEmpty) &&
      _upTo(replace, ahead) &&
      _upTo(due, ahead) &&
      _upTo(shot, today) &&
      _upTo(birth, today) &&
      (method != MethodId.lam || birth.isNotEmpty);

  PickerState copyWith({
    MethodId? Function()? method,
    String? start,
    MethodKind? Function()? kind,
    String? shot,
    String? due,
    String? Function()? replaceBy,
    bool? afterBirth,
    String? birth,
  }) => PickerState(
    today: today,
    method: method == null ? this.method : method(),
    start: start ?? this.start,
    kind: kind == null ? this.kind : kind(),
    shot: shot ?? this.shot,
    due: due ?? this.due,
    replaceBy: replaceBy == null ? this.replaceBy : replaceBy(),
    afterBirth: afterBirth ?? this.afterBirth,
    birth: birth ?? this.birth,
  );

  @override
  List<Object?> get props => [today, method, start, kind, shot, due, replaceBy, afterBirth, birth];
}

class PickerViewModel extends Cubit<PickerState> {
  PickerViewModel(ISODate today) : super(PickerState(today: today, start: today));

  void method(MethodId? value) => emit(state.copyWith(method: () => value, kind: () => null, replaceBy: () => null));
  void start(String value) => emit(state.copyWith(start: value));
  void brand(bool antara) => emit(state.copyWith(kind: () => antara ? MethodKind.antara : null));
  void copper(MethodKind value) => emit(state.copyWith(kind: () => value, replaceBy: () => null));
  void shot(String value) => emit(state.copyWith(shot: value));
  void due(String value) => emit(state.copyWith(due: value));
  void replaceBy(String value) => emit(state.copyWith(replaceBy: () => value));
  void afterBirth(bool value) => emit(state.copyWith(afterBirth: value));
  void birth(String value) => emit(state.copyWith(birth: value));

  /// [profile] with the chosen method; only while [PickerState.valid].
  Profile apply(AppData data, Profile profile) {
    final s = state;
    final method = s.method!;
    final injection = method == MethodId.injection;
    final copper = method == MethodId.copper;
    final pack = data.items.where((i) => i.profileId == profile.id && i.when == Schedule.pack && !(i.archived ?? false)).firstOrNull;
    return setMethod(
      profile,
      MethodUse(
        id: newId(),
        method: method,
        start: s.start,
        kind: injection && s.kind == MethodKind.antara
            ? MethodKind.antara
            : copper
            ? s.copperKind
            : null,
        shots: injection ? [s.shot.isEmpty ? s.start : s.shot] : null,
        due: injection && s.due.isNotEmpty ? s.due : null,
        afterBirth: copper && s.afterBirth ? true : null,
        replaceBy: s.dated && s.replace.isNotEmpty ? s.replace : null,
        birth: method == MethodId.lam ? s.birth : null,
        itemIds: pillMethods.contains(method) && pack != null ? [pack.id] : null,
      ),
    );
  }
}
