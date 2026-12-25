/// Port of src/components/PinSettings.tsx.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../data/crypto.dart';
import '../../../data/store.dart';
import '../../../ui/controls.dart';
import '../../../ui/icons.g.dart';
import '../../../ui/layout.dart';
import '../../../ui/sheet.dart';
import '../../lock/code_step.dart';

/// Whether the browser lets the app encrypt: WebCrypto is only there on a secure address
/// (https, or this computer itself). Phones always can.
bool cryptoAvailable({bool web = kIsWeb, Uri? address}) {
  if (!web) return true;
  final at = address ?? Uri.base;
  final host = at.host;
  return at.scheme != 'http' || host == 'localhost' || host.endsWith('.localhost') || host.startsWith('127.') || host == '::1';
}

class PinSettings extends StatelessWidget {
  const PinSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final on = context.select((SessionCubit s) => s.state.store.pinEnabled);
    final available = cryptoAvailable();
    return FormColumn(
      children: [
        Text(context.t(on ? 'set.pinShared' : 'privacy.open')),
        if (on) ...[
          LcButton(context.t('set.pinChange'), onTap: () => _current(context, PinChange.change)),
          LcButton(context.t('set.pinOff'), onTap: () => _current(context, PinChange.off)),
        ] else ...[
          LcButton(context.t('set.pinOn'), onTap: available ? () => _turnOn(context) : null),
          if (!available) Muted(context.t('set.pinUnavailable')),
        ],
      ],
    );
  }

  Future<void> _turnOn(BuildContext context) => showLcSheet<void>(
    context,
    title: context.t('set.pinOn'),
    body: (context) {
      // Read now: a cubit may not start listening for the words while it is being made.
      final words = context.strings.t;
      return BlocProvider(create: (context) => TurnOnPinCubit(context.store, context.read<ToastCubit>(), words), child: const _TurnOn());
    },
  );

  Future<void> _current(BuildContext context, PinChange mode) => showLcSheet<void>(
    context,
    title: context.t(mode == PinChange.change ? 'set.pinChange' : 'set.pinOff'),
    body: (context) {
      // Read now: a cubit may not start listening for the words while it is being made.
      final words = context.strings.t;
      return BlocProvider(create: (context) => CurrentPinCubit(context.store, context.read<ToastCubit>(), words, mode), child: const _Current());
    },
  );
}

enum TurnOnStep { limits, pin, code }

class TurnOnPinState extends Equatable {
  const TurnOnPinState({this.step = TurnOnStep.limits, this.pin = '', this.again = '', this.code = '', this.error, this.busy = false, this.finished = false});
  final TurnOnStep step;
  final String pin;
  final String again;

  /// The recovery code, shown before anything is changed.
  final String code;

  /// A translation key.
  final String? error;
  final bool busy;

  /// The sheet is to be closed.
  final bool finished;

  TurnOnPinState copyWith({TurnOnStep? step, String? pin, String? again, String? code, String? Function()? error, bool? busy, bool? finished}) =>
      TurnOnPinState(
        step: step ?? this.step,
        pin: pin ?? this.pin,
        again: again ?? this.again,
        code: code ?? this.code,
        error: error == null ? this.error : error(),
        busy: busy ?? this.busy,
        finished: finished ?? this.finished,
      );

  @override
  List<Object?> get props => [step, pin, again, code, error, busy, finished];
}

class TurnOnPinCubit extends Cubit<TurnOnPinState> {
  TurnOnPinCubit(this._store, this._toasts, this._words) : super(const TurnOnPinState());
  final LunaStore _store;
  final ToastCubit _toasts;
  final String Function(String key) _words;

  void next() => emit(state.copyWith(step: TurnOnStep.pin));
  void typePin(String v) => emit(state.copyWith(pin: v));
  void typeAgain(String v) => emit(state.copyWith(again: v));

  void choose() {
    final error = !isValidPin(state.pin)
        ? 'lock.sixDigits'
        : state.pin != state.again
        ? 'lock.mismatch'
        : null;
    if (error != null) return emit(state.copyWith(error: () => error));
    emit(state.copyWith(error: () => null, code: generateRecoveryCode(), step: TurnOnStep.code));
  }

  Future<void> enable() async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    try {
      await _store.enablePin(state.pin, state.code);
      _toasts.show(_words('pin.done'));
    } on Object {
      _toasts.show(_words('pin.failed'));
    }
    if (!isClosed) emit(state.copyWith(finished: true));
  }
}

class _TurnOn extends StatelessWidget {
  const _TurnOn();

  @override
  Widget build(BuildContext context) => BlocConsumer<TurnOnPinCubit, TurnOnPinState>(
    listenWhen: (a, b) => !a.finished && b.finished,
    listener: (context, _) => Navigator.pop(context),
    builder: (context, s) {
      final cubit = context.read<TurnOnPinCubit>();
      void cancel() => Navigator.pop(context);
      return switch (s.step) {
        TurnOnStep.limits => FormColumn(
          children: [
            Panel(warn: true, children: [Text(context.t('pin.forgetWarning'))]),
            Points([context.t('pin.limits'), context.t('set.pinShared')], icon: LcIcons.circleAlert),
            ActionRow(
              children: [
                LcButton(context.t('action.cancel'), onTap: cancel),
                LcButton(context.t('action.next'), kind: ButtonKind.primary, onTap: cubit.next),
              ],
            ),
          ],
        ),
        TurnOnStep.pin => FormColumn(
          children: [
            LcField.pin(key: const Key('new-pin'), label: context.t('lock.newPin'), value: s.pin, onChanged: cubit.typePin),
            LcField.pin(
              key: const Key('repeat-pin'),
              label: context.t('lock.repeatPin'),
              value: s.again,
              error: s.error == null ? null : context.t(s.error!),
              onChanged: cubit.typeAgain,
            ),
            ActionRow(
              children: [
                LcButton(context.t('action.cancel'), onTap: cancel),
                LcButton(context.t('action.next'), kind: ButtonKind.primary, onTap: cubit.choose),
              ],
            ),
          ],
        ),
        TurnOnStep.code => CodeStep(code: s.code, busy: s.busy, onDone: cubit.enable, onCancel: cancel),
      };
    },
  );
}

/// Change or turn off: both need the current PIN.
enum PinChange { change, off }

class CurrentPinState extends Equatable {
  const CurrentPinState({this.current = '', this.pin = '', this.again = '', this.error, this.wait = 0, this.busy = false, this.finished = false});
  final String current;
  final String pin;
  final String again;

  /// A translation key; [wait] is the number of seconds in it.
  final String? error;
  final int wait;
  final bool busy;
  final bool finished;

  CurrentPinState copyWith({String? current, String? pin, String? again, String? Function()? error, int? wait, bool? busy, bool? finished}) => CurrentPinState(
    current: current ?? this.current,
    pin: pin ?? this.pin,
    again: again ?? this.again,
    error: error == null ? this.error : error(),
    wait: wait ?? this.wait,
    busy: busy ?? this.busy,
    finished: finished ?? this.finished,
  );

  @override
  List<Object?> get props => [current, pin, again, error, wait, busy, finished];
}

class CurrentPinCubit extends Cubit<CurrentPinState> {
  CurrentPinCubit(this._store, this._toasts, this._words, this.mode, {this._now = DateTime.now}) : super(const CurrentPinState());
  final LunaStore _store;
  final ToastCubit _toasts;
  final String Function(String key) _words;
  final PinChange mode;
  final DateTime Function() _now;

  void typeCurrent(String v) => emit(state.copyWith(current: v));
  void typePin(String v) => emit(state.copyWith(pin: v));
  void typeAgain(String v) => emit(state.copyWith(again: v));

  Future<void> submit() async {
    if (state.busy || !isValidPin(state.current)) return;
    if (mode == PinChange.change) {
      if (!isValidPin(state.pin)) return emit(state.copyWith(error: () => 'lock.sixDigits'));
      if (state.pin != state.again) return emit(state.copyWith(error: () => 'lock.mismatch'));
    }
    emit(state.copyWith(busy: true));
    try {
      final result = mode == PinChange.change ? await _store.changePin(state.current, state.pin) : await _store.disablePin(state.current);
      if (result case Refused(:final wait, :final retryAt)) {
        if (isClosed) return;
        return emit(
          state.copyWith(
            busy: false,
            current: '',
            error: () => wait ? 'lock.wait' : 'lock.wrong',
            wait: ((retryAt - _now().millisecondsSinceEpoch) / 1000).ceil(),
          ),
        );
      }
      _toasts.show(_words(mode == PinChange.change ? 'pin.changed' : 'pin.off'));
    } on Object {
      _toasts.show(_words('pin.failed'));
    }
    if (!isClosed) emit(state.copyWith(finished: true));
  }
}

class _Current extends StatelessWidget {
  const _Current();

  @override
  Widget build(BuildContext context) => BlocConsumer<CurrentPinCubit, CurrentPinState>(
    listenWhen: (a, b) => !a.finished && b.finished,
    listener: (context, _) => Navigator.pop(context),
    builder: (context, s) {
      final cubit = context.read<CurrentPinCubit>();
      return FormColumn(
        children: [
          LcField.pin(key: const Key('current-pin'), label: context.t('pin.current'), value: s.current, onChanged: cubit.typeCurrent),
          if (cubit.mode == PinChange.change) ...[
            LcField.pin(key: const Key('new-pin'), label: context.t('lock.newPin'), value: s.pin, onChanged: cubit.typePin),
            LcField.pin(key: const Key('repeat-pin'), label: context.t('lock.repeatPin'), value: s.again, onChanged: cubit.typeAgain),
          ],
          if (s.error != null) FormError(context.t(s.error!, {'seconds': s.wait})),
          if (s.busy) Semantics(liveRegion: true, child: Text(context.t('lock.working'))),
          ActionRow(
            children: [
              LcButton(context.t('action.cancel'), onTap: () => Navigator.pop(context)),
              LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: s.busy || !isValidPin(s.current) ? null : cubit.submit),
            ],
          ),
        ],
      );
    },
  );
}
