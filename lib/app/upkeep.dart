library;

import 'dart:async';

import '../core/ids.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../domain/routine_defaults.dart';
import 'session.dart';

/// Every profile has the built-in list items, including ones restored from an older backup.
class Upkeep {
  Upkeep(this._store, SessionCubit session) {
    _watch = session.stream.listen((_) => _look(session));
    _look(session);
  }

  final LunaStore _store;
  late final StreamSubscription<SessionState> _watch;

  void _look(SessionCubit session) {
    final data = session.session?.data;
    if (data == null) return;
    final have = {for (final r in data.routines) r.profileId};
    final ops = [
      for (final p in data.profiles)
        if (!have.contains(p.id))
          for (final item in defaultItems(p.id, newId)) Put(item),
    ];
    // Not from inside the listener: a commit tells its listeners at once.
    if (ops.isNotEmpty) scheduleMicrotask(() => _commit(session, ops));
  }

  void _commit(SessionCubit session, List<Op> ops) {
    final have = {for (final r in _store.state.data.routines) r.profileId};
    final still = [
      for (final op in ops)
        if (op is Put && !have.contains((op.value as RoutineItem).profileId)) op,
    ];
    if (still.isNotEmpty) unawaited(_store.commit(still));
  }

  void close() => _watch.cancel();
}
