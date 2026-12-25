/// The ViewModel of MVVM here is a Cubit that turns her data into what one screen shows.
///
/// View: a widget in `features/NAME/NAME_page.dart`. Draws the state and calls methods.
/// ViewModel: `features/NAME/NAME_view_model.dart`. No BuildContext, no widgets, no words:
///   it gives translation keys and numbers.
/// Model: lib/domain (pure rules) and lib/data (storage).
library;

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'session.dart';

/// [S] must have value equality (Equatable or a record): the screen redraws only when what
/// it shows has changed.
abstract class SessionViewModel<S> extends Cubit<S> {
  SessionViewModel(this._session, S Function(AppSession session) read) : super(read(_session.session!)) {
    _watch = _session.stream.listen((_) {
      // Null while she is locked out: the page is about to be removed.
      if (_session.session case final session?) onSession(session);
    });
    _read = read;
  }

  final SessionCubit _session;
  late final S Function(AppSession session) _read;
  late final StreamSubscription<SessionState> _watch;

  AppSession get session => _session.session!;

  /// Her data, or the day, changed. Override when [S] also holds choices made on the screen,
  /// to keep them.
  void onSession(AppSession session) => emit(_read(session));

  @override
  Future<void> close() {
    _watch.cancel();
    return super.close();
  }
}
