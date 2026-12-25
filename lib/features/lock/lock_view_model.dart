library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/crypto.dart';
import '../../data/store.dart';

enum LockView { pin, forgot, code }

class LockScreenState extends Equatable {
  const LockScreenState({
    this.view = LockView.pin,
    this.pin = '',
    this.error,
    this.retryAt = 0,
    this.busy = false,
    this.code = '',
    this.next = '',
    this.again = '',
    this.fresh = '',
  });
  final LockView view;
  final String pin;

  /// A translation key.
  final String? error;

  /// Epoch ms; the PIN is not tried before this.
  final int retryAt;
  final bool busy;
  final String code;
  final String next;
  final String again;

  /// The new recovery code, shown before anything is changed.
  final String fresh;

  LockScreenState copyWith({
    LockView? view,
    String? pin,
    String? Function()? error,
    int? retryAt,
    bool? busy,
    String? code,
    String? next,
    String? again,
    String? fresh,
  }) => LockScreenState(
    view: view ?? this.view,
    pin: pin ?? this.pin,
    error: error == null ? this.error : error(),
    retryAt: retryAt ?? this.retryAt,
    busy: busy ?? this.busy,
    code: code ?? this.code,
    next: next ?? this.next,
    again: again ?? this.again,
    fresh: fresh ?? this.fresh,
  );

  @override
  List<Object?> get props => [view, pin, error, retryAt, busy, code, next, again, fresh];
}

class LockCubit extends Cubit<LockScreenState> {
  LockCubit(this._store) : super(const LockScreenState());
  final LunaStore _store;

  void typePin(String pin) {
    emit(state.copyWith(pin: pin));
    if (pin.length == 6) unlock();
  }

  Future<void> unlock() async {
    if (!isValidPin(state.pin) || state.busy) return;
    emit(state.copyWith(busy: true));
    final result = await _store.unlock(state.pin);
    // On success the whole screen goes away.
    if (result case Refused(:final wait, :final retryAt) when !isClosed) {
      emit(state.copyWith(retryAt: retryAt, error: () => wait ? null : 'lock.wrong', pin: '', busy: false));
    }
  }

  void show(LockView view) => emit(state.copyWith(view: view, error: () => null));
  void typeCode(String v) => emit(state.copyWith(code: v));
  void typeNext(String v) => emit(state.copyWith(next: v));
  void typeAgain(String v) => emit(state.copyWith(again: v));

  void chooseCode() {
    final error = !isValidPin(state.next)
        ? 'lock.sixDigits'
        : state.next != state.again
        ? 'lock.mismatch'
        : null;
    if (error != null) return emit(state.copyWith(error: () => error));
    emit(state.copyWith(error: () => null, fresh: generateRecoveryCode(), view: LockView.code));
  }

  Future<void> recover() async {
    emit(state.copyWith(busy: true));
    final code = await _store.recover(state.code, state.next, state.fresh);
    if (code == null && !isClosed) emit(state.copyWith(busy: false, error: () => 'lock.badCode', view: LockView.forgot));
  }

  Future<void> erase() => _store.eraseAll();
}
