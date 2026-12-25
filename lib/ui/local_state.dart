/// The app's replacement for setState: small values that belong to one widget.
library;

import 'package:material_ui/material_ui.dart';

/// ```dart
/// class _CardState extends LocalState<Card> {
///   late final open = local(false);
///   @override
///   Widget view(BuildContext context) => LcChip(on: open.value, onTap: () => open.value = !open.value, ...);
/// }
/// ```
/// Changing any [local] value redraws [view]. For a value that changes often (typing, a
/// timer), use [quiet] and put a ValueListenableBuilder around just the part that shows it.
/// All are disposed with the widget.
abstract class LocalState<W extends StatefulWidget> extends State<W> {
  final _Tick _tick = _Tick();
  final List<ChangeNotifier> _owned = [];

  ValueNotifier<T> local<T>(T value) => quiet(value)..addListener(_tick.fire);

  ValueNotifier<T> quiet<T>(T value) => own(ValueNotifier<T>(value));

  /// Disposes [notifier] (a TextEditingController, FocusNode...) with the widget.
  N own<N extends ChangeNotifier>(N notifier) {
    _owned.add(notifier);
    return notifier;
  }

  /// Drawn again when a [local] value changes.
  Widget view(BuildContext context);

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _tick, builder: (context, _) => view(context));

  @override
  void dispose() {
    for (final n in _owned) {
      n.dispose();
    }
    _tick.dispose();
    super.dispose();
  }
}

class _Tick extends ChangeNotifier {
  void fire() => notifyListeners();
}
