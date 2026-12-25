/// The route table. Pages are in features/; this file changes only when an address does.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/about/about_page.dart';
import '../features/calendar/calendar_page.dart';
import '../features/contacts/contacts_page.dart';
import '../features/cup/cup_page.dart';
import '../features/cycles/cycles_page.dart';
import '../features/daily/daily_page.dart';
import '../features/doctor/doctor_page.dart';
import '../features/errors/error_pages.dart';
import '../features/food/food_page.dart';
import '../features/kit/kit_page.dart';
import '../features/learn/learn_page.dart';
import '../features/method/method_page.dart';
import '../features/movement/movement_page.dart';
import '../features/settings/settings_page.dart';
import '../features/signs/signs_page.dart';
import '../features/today/today_page.dart';
import '../features/visits/visits_page.dart';
import '../features/weeks/checks_page.dart';
import '../features/weeks/labour_page.dart';
import '../features/weeks/moves_page.dart';
import '../features/weeks/timer_page.dart';
import '../features/weeks/weeks_food_page.dart';
import '../features/weeks/weeks_page.dart';
import '../features/welcome/welcome_page.dart';
import '../ui/motion.dart';
import 'page.dart';
import 'routes.dart';
import 'session.dart';

typedef _Build = Widget Function(GoRouterState state);

/// Checks [forbiddenReason] each time her data changes, and builds the page only if it may
/// be seen. A different profile starts with fresh screen state.
class _Guarded extends StatelessWidget {
  const _Guarded(this.state, this.build_);
  final GoRouterState state;
  final _Build build_;

  @override
  Widget build(BuildContext context) => BlocBuilder<SessionCubit, SessionState>(
    buildWhen: (a, b) => a.onboarded != b.onboarded || a.profile?.id != b.profile?.id || a.profile?.stage != b.profile?.stage,
    builder: (context, _) {
      final session = context.read<SessionCubit>().session;
      if (session == null) return const SizedBox.shrink();
      final no = forbiddenReason(session, state.uri.path);
      return KeyedSubtree(
        key: ValueKey(session.profile.id),
        child: no == null ? build_(state) : ForbiddenPage(reason: no),
      );
    },
  );
}

Page<void> _page(BuildContext context, GoRouterState state, _Build build) {
  final child = _Guarded(state, build);
  // Tabs fade in place; other pages use the phone's own movement (theme in app.dart), which
  // also gives iPhone its swipe back and Android its predictive back.
  if (Routes.tabs.contains(state.uri.path)) {
    final time = Motion.of(context, Motion.page);
    return CustomTransitionPage(
      key: state.pageKey,
      transitionDuration: time,
      reverseTransitionDuration: time,
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Motion.curve),
        child: child,
      ),
      child: child,
    );
  }
  return MaterialPage(key: state.pageKey, child: child);
}

GoRouter createRouter(SessionCubit session, {String? initialLocation, bool debugLog = false}) {
  final refresh = _Refresh(session);
  GoRoute route(String path, _Build build) => GoRoute(path: path, pageBuilder: (context, state) => _page(context, state, build));
  return GoRouter(
    initialLocation: initialLocation,
    // Given only when the server refused the address in the bar.
    overridePlatformDefaultLocation: initialLocation != null,
    refreshListenable: refresh,
    debugLogDiagnostics: debugLog,
    redirect: (_, state) => guard(session.state, state.uri),
    // With the tabs under it, as in the web app.
    errorBuilder: (_, state) => AppFrame(path: state.uri.path, child: const NotFoundPage()),
    routes: [
      ShellRoute(
        builder: (_, state, child) => AppFrame(path: state.uri.path, child: child),
        routes: [
          route(Routes.today, (_) => const TodayPage()),
          route(Routes.calendar, (_) => const CalendarPage()),
          route(Routes.cycles, (_) => const CyclesPage()),
          route(Routes.kit, (_) => const KitPage()),
          // `#privacy` and so on: one view of Settings.
          route(Routes.settings, (s) => SettingsPage(view: s.uri.fragment)),
          route(Routes.about, (_) => const AboutPage()),
          route(Routes.learn, (_) => const LearnPage()),
          route(Routes.cup, (_) => const CupPage()),
          route(Routes.daily, (s) => DailyPage(edit: s.uri.queryParameters['view'] == 'edit')),
          route(Routes.doctor, (_) => const DoctorPage()),
          route(Routes.food, (_) => const FoodPage()),
          route(Routes.movement, (_) => const MovementPage()),
          route(Routes.signs, (_) => const SignsPage()),
          route(Routes.visits, (s) => VisitsPage(add: (s.uri.queryParameters['add'] ?? '').isNotEmpty)),
          route(Routes.contacts, (_) => const ContactsPage()),
          route(Routes.method, (_) => const MethodPage()),
          route(Routes.weeks, (_) => const WeeksPage()),
          route(Routes.weeksChecks, (_) => const ChecksPage()),
          route(Routes.weeksFood, (_) => const WeeksFoodPage()),
          route(Routes.weeksLabour, (_) => const LabourPage()),
          route(Routes.weeksMoves, (_) => const MovesPage()),
          route(Routes.weeksTimer, (_) => const TimerPage()),
        ],
      ),
      GoRoute(path: Routes.welcome, builder: (_, _) => const WelcomePage()),
      GoRoute(path: Routes.forbidden, builder: (_, _) => const ForbiddenScreen()),
    ],
  );
}

/// Runs [guard] again when the answer could be different, not on every tap she makes.
class _Refresh extends ChangeNotifier {
  _Refresh(SessionCubit session) {
    var last = (session.state.ready, session.state.onboarded);
    session.stream.listen((s) {
      final now = (s.ready, s.onboarded);
      if (now == last) return;
      last = now;
      notifyListeners();
    });
  }
}
