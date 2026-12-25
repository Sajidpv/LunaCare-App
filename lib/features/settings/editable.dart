/// The parts of a group that is read until Edit is tapped: the list of values, Cancel and
/// Save, and what happens when an edit is left unfinished.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app/actions.dart';
import '../../app/routes.dart';
import '../../core/i18n.dart';
import '../../platform/browser.dart';
import '../../ui/controls.dart';
import '../../ui/local_state.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';
import 'settings_view_model.dart';

/// Shows [read] or [edit] for the view model [V] above it. Leaving with an unsaved change
/// says so, so nothing is lost without a word; focus follows the change between the two.
class Editable<V extends EditableViewModel<D>, D extends Object> extends StatefulWidget {
  const Editable({super.key, required this.read, required this.edit});

  /// The values; [editButton] is put where the Edit button goes.
  final Widget Function(BuildContext context, EditState<D> state, Widget editButton) read;
  final Widget Function(BuildContext context, EditState<D> state, D draft) edit;

  @override
  State<Editable<V, D>> createState() => _EditableState<V, D>();
}

class _EditableState<V extends EditableViewModel<D>, D extends Object> extends LocalState<Editable<V, D>> {
  late final V _model = context.read<V>();
  late final _root = own(FocusNode(skipTraversal: true, canRequestFocus: false));
  late final _button = own(FocusNode(skipTraversal: true, canRequestFocus: false));
  GoRouter? _router;
  late ToastCubit _toasts;
  late String _text;
  late String _resume;
  bool _said = false;

  @override
  void initState() {
    super.initState();
    Browser.instance.unsaved = _model.state.dirty;
    // Back with a draft: straight to the field.
    if (_model.state.editing) _focus(_root);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _toasts = context.read<ToastCubit>();
    _text = context.t('set.unsaved');
    _resume = context.t('set.resume');
    if (_router == null) {
      _router = GoRouter.of(context);
      _router!.routerDelegate.addListener(_moved);
    }
  }

  void _moved() {
    final at = _router!.state.uri;
    if (at.path == Routes.settings && at.fragment == _model.view) {
      _said = false;
      Browser.instance.unsaved = _model.state.dirty;
    } else {
      _leave();
    }
  }

  void _leave() {
    Browser.instance.unsaved = false;
    if (_said || !_model.unsaved) return;
    _said = true;
    final router = _router!;
    final to = Routes.settingsView(_model.view);
    final toasts = _toasts;
    final text = _text;
    final action = ToastAction(_resume, () => router.push(to));
    // Not during a build: the page may be going away as part of one.
    Future.microtask(() {
      if (!toasts.isClosed) toasts.show(text, actions: [action]);
    });
  }

  void _focus(FocusNode group) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) group.traversalDescendants.firstOrNull?.requestFocus();
  });

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_moved);
    _leave();
    super.dispose();
  }

  @override
  Widget view(BuildContext context) => BlocConsumer<V, EditState<D>>(
    listener: (context, state) => Browser.instance.unsaved = state.dirty,
    builder: (context, state) => _Modes(
      editing: state.editing,
      onSwitch: (editing) => _focus(editing ? _root : _button),
      child: Focus(
        focusNode: _root,
        child: Reveal(
          key: ValueKey(state.editing),
          child: switch (state.draft) {
            final draft? => widget.edit(context, state, draft),
            null => widget.read(
              context,
              state,
              Focus(
                focusNode: _button,
                child: LcButton(context.t('action.edit'), kind: ButtonKind.primary, onTap: _model.start),
              ),
            ),
          },
        ),
      ),
    ),
  );
}

/// Calls [onSwitch] after a change between reading and editing.
class _Modes extends StatefulWidget {
  const _Modes({required this.editing, required this.onSwitch, required this.child});
  final bool editing;
  final ValueChanged<bool> onSwitch;
  final Widget child;

  @override
  State<_Modes> createState() => _ModesState();
}

class _ModesState extends State<_Modes> {
  @override
  void didUpdateWidget(_Modes old) {
    super.didUpdateWidget(old);
    if (old.editing != widget.editing) widget.onSwitch(widget.editing);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// `<dl className={css.values}>`
class Values extends StatelessWidget {
  const Values(this.rows, {super.key});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (label, value) in rows)
        MergeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.colors.line)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(label, style: context.type.sub.copyWith(color: context.colors.muted)),
                  Text(value),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

class EditActions extends StatelessWidget {
  const EditActions({super.key, required this.onCancel, required this.onSave});
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => ActionRow(
    children: [
      LcButton(context.t('action.cancel'), onTap: onCancel),
      LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: onSave),
    ],
  );
}
