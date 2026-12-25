/// What every signed-in screen reads: useApp() of the web app.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/dates.dart';
import '../data/store.dart';
import '../domain/models.dart';

/// Her data as it is now, for the chosen profile. Compared by identity: a new one is made on
/// every change.
@immutable
class AppSession {
  const AppSession({required this.data, required this.prefs, required this.profile, required this.today});
  final AppData data;
  final Prefs prefs;
  final Profile profile;
  final ISODate today;

  Iterable<Period> get periods => data.periods.where((p) => p.profileId == profile.id);
  Iterable<DayLog> get logs => data.logs.where((l) => l.profileId == profile.id);
}

@immutable
class SessionState {
  const SessionState(this.store, this.today);
  final StoreState store;
  final ISODate today;

  Prefs get prefs => store.prefs;

  /// The chosen profile, or the first one.
  Profile? get profile {
    if (store.status != StoreStatus.ready) return null;
    final all = store.data.profiles;
    return all.where((p) => p.id == prefs.activeProfileId).firstOrNull ?? all.firstOrNull;
  }

  bool get ready => store.status == StoreStatus.ready;
  bool get onboarded => ready && prefs.onboarded && profile != null;

  /// Null while loading, locked, or before the welcome steps are done.
  AppSession? get session => onboarded ? AppSession(data: store.data, prefs: prefs, profile: profile!, today: today) : null;
}

class SessionCubit extends Cubit<SessionState> {
  SessionCubit(this.store, {DateTime Function() now = DateTime.now}) : _now = now, super(SessionState(store.state, todayLocal(now()))) {
    store.listenable.addListener(_changed);
    _lifecycle = AppLifecycleListener(onResume: refreshToday);
    refreshToday();
  }

  final LunaStore store;
  final DateTime Function() _now;
  late final AppLifecycleListener _lifecycle;
  Timer? _midnight;

  AppSession? _session;
  SessionState? _for;

  /// One object per state, so that view models can compare it by identity.
  AppSession? get session {
    if (!identical(_for, state)) {
      _for = state;
      _session = state.session;
    }
    return _session;
  }

  void _changed() => emit(SessionState(store.state, state.today));

  /// Also run on coming back to the app and at local midnight.
  void refreshToday() {
    final now = _now();
    final today = todayLocal(now);
    if (today != state.today) emit(SessionState(state.store, today));
    _midnight?.cancel();
    _midnight = Timer(Duration(milliseconds: msUntilLocalMidnight(now) + 500), refreshToday);
  }

  @override
  Future<void> close() {
    store.listenable.removeListener(_changed);
    _lifecycle.dispose();
    _midnight?.cancel();
    return super.close();
  }
}

extension SessionContext on BuildContext {
  /// Redraws on every change of her data. Use in small cards; a page has a view model.
  AppSession get session {
    watch<SessionCubit>();
    return read<SessionCubit>().session!;
  }
}
