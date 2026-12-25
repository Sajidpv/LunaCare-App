/// Saving with a message and Undo: `run` and `toast` of the web app's shell.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/store.dart';
import '../domain/models.dart';

class ToastAction {
  const ToastAction(this.label, this.run);
  final String label;
  final VoidCallback run;
}

@immutable
class ToastMessage {
  const ToastMessage(this.text, this.actions, {this.saved = false});
  final String text;
  final List<ToastAction> actions;

  /// Something was written: the toast shows a small tick being drawn.
  final bool saved;
}

/// The one message at the bottom of the screen; null when there is none.
class ToastCubit extends Cubit<ToastMessage?> {
  ToastCubit() : super(null);
  static const time = Duration(seconds: 8);
  Timer? _timer;

  void show(String text, {List<ToastAction> actions = const [], bool saved = false}) {
    _timer?.cancel();
    emit(ToastMessage(text, actions, saved: saved));
    _timer = Timer(time, hide);
  }

  void hide() {
    _timer?.cancel();
    if (!isClosed) emit(null);
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}

/// The operations that put everything [ops] changes back as it is now.
List<Op> invert(AppData data, List<Op> ops) => [
  for (final op in ops)
    switch (data.of(op.kind).where((x) => x.id == op.id).firstOrNull) {
      null => Remove(op.kind, op.id),
      final before => Put(before),
    },
];

/// Every change to her data goes through here or straight to [store].
class AppActions {
  AppActions(this.store, this.toasts);
  final LunaStore store;
  final ToastCubit toasts;

  /// Unsaved settings forms, in memory only: gone on lock or reload.
  final Map<String, Object> drafts = {};

  /// Saves without a message.
  Future<bool> save(List<Op> ops) => store.commit(ops);

  /// Saves a batch and shows [message] with Undo. "Saved" is only said once it is on the
  /// phone, so closing the app after it loses nothing.
  Future<bool> run(List<Op> ops, String message, {required String undo, List<ToastAction> more = const []}) async {
    if (ops.isEmpty) return true;
    final back = invert(store.state.data, ops);
    final saved = await store.commit(ops);
    if (saved) toasts.show(message, saved: true, actions: [ToastAction(undo, () => store.commit(back)), ...more]);
    return saved;
  }
}
