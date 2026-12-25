/// Saving and messages from a widget: `run`, `toast` and `getStore()` of the web app.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/i18n.dart';
import '../data/store.dart';
import '../domain/models.dart';
import 'actions.dart';

extension ActionsContext on BuildContext {
  AppActions get actions => read<AppActions>();
  LunaStore get store => read<LunaStore>();

  /// Her data at this moment, for a change made in a callback (it may be newer than what the
  /// widget was drawn with).
  AppData get fresh => store.state.data;

  /// Saves with a message and Undo.
  Future<bool> run(List<Op> ops, String message, {List<ToastAction> more = const []}) => actions.run(ops, message, undo: t('action.undo'), more: more);

  /// Saves without a message.
  Future<bool> save(List<Op> ops) => store.commit(ops);

  /// A getter, so that `final toast = context.toast;` holds on to the messages themselves: it
  /// is then still good after the sheet or card that asked has gone.
  void Function(String text, {List<ToastAction> actions}) get toast => read<ToastCubit>().show;
}
