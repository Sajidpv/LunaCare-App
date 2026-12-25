/// The root: theme, words, and the gate in front of every page.
library;

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/fonts.dart';
import '../core/i18n.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../domain/section.dart';
import '../features/lock/lock_page.dart';
import '../platform/browser.dart';
import '../platform/device.dart';
import '../ui/controls.dart';
import '../ui/layout.dart';
import '../ui/motion.dart';
import '../ui/sheet.dart';
import '../ui/tokens.dart';
import 'actions.dart';
import 'cover.dart';
import 'page.dart';
import 'router.dart';
import 'routes.dart';
import 'session.dart';
import 'upkeep.dart';

class LunaApp extends StatefulWidget {
  const LunaApp({super.key, required this.store, this.initialLocation, this.now = DateTime.now});
  final LunaStore store;
  final String? initialLocation;
  final DateTime Function() now;
  @override
  State<LunaApp> createState() => _LunaAppState();
}

class _LunaAppState extends State<LunaApp> {
  late final _session = SessionCubit(widget.store, now: widget.now);
  late final _toasts = ToastCubit();
  late final _cover = CoverCubit();
  late final _actions = AppActions(widget.store, _toasts);
  late final _router = createRouter(_session, initialLocation: widget.initialLocation);

  /// The language on screen: the old one stays until the new one has been read.
  late final _lang = ValueNotifier(Strings.isLoaded(widget.store.state.prefs.lang) ? widget.store.state.prefs.lang : Lang.en);
  late final StreamSubscription<SessionState> _watch;
  late final Upkeep _upkeep;

  @override
  void initState() {
    super.initState();
    _watch = _session.stream.listen(_changed);
    _changed(_session.state);
    _upkeep = Upkeep(widget.store, _session);
  }

  Future<void> _changed(SessionState s) async {
    // Unsaved forms hold her data in the clear.
    if (!s.ready) {
      _actions.drafts.clear();
      _toasts.hide();
    }
    final lang = s.prefs.lang;
    if (lang == _lang.value) return;
    await Future.wait([Strings.load(lang), if (lang == Lang.ml) FullFonts.load()]);
    if (mounted && _session.state.prefs.lang == lang) _lang.value = lang;
  }

  @override
  void dispose() {
    _upkeep.close();
    _watch.cancel();
    _router.dispose();
    _cover.close();
    _toasts.close();
    _session.close();
    _lang.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiRepositoryProvider(
    providers: [
      RepositoryProvider.value(value: widget.store),
      RepositoryProvider.value(value: _actions),
    ],
    child: MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _session),
        BlocProvider.value(value: _toasts),
        BlocProvider.value(value: _cover),
      ],
      child: ValueListenableBuilder(
        valueListenable: _lang,
        builder: (context, lang, _) => _Themed(router: _router, lang: lang),
      ),
    ),
  );
}

/// What the theme depends on, so that MaterialApp is rebuilt only for these.
typedef _Look = ({bool fonts, ThemePref theme, bool discreet, SectionScope? section});

class _Themed extends StatelessWidget {
  const _Themed({required this.router, required this.lang});
  final GoRouter router;
  final Lang lang;

  _Look _look(BuildContext context) {
    final s = context.read<SessionCubit>().state;
    final covered = context.read<CoverCubit>().state;
    // Locked, loading and hidden screens have no section, so they give nothing away.
    final path = router.routerDelegate.currentConfiguration.isEmpty ? Routes.today : router.state.uri.path;
    return (
      fonts: FullFonts.ready.value,
      theme: s.prefs.theme,
      discreet: s.prefs.discreet,
      section: s.ready && !covered ? sectionFor(s.profile, path, discreet: s.prefs.discreet) : null,
    );
  }

  @override
  Widget build(BuildContext context) => _Select<_Look>(
    listenable: Listenable.merge([
      context.read<LunaStore>().listenable,
      router.routerDelegate,
      FullFonts.ready,
      _StreamListenable(context.read<CoverCubit>().stream),
    ]),
    read: () => _look(context),
    builder: (context, look) {
      final system = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
      final dark = switch (look.theme) {
        ThemePref.system => system,
        ThemePref.light => false,
        ThemePref.dark => true,
      };
      final colors = LcColors.resolve(dark: dark, section: look.section, discreet: look.discreet);
      Browser.instance.setGround(color: colors.bg.toARGB32(), dark: dark, lang: lang.name);
      return MaterialApp.router(
        title: 'LunaCare',
        debugShowCheckedModeBanner: false,
        routerConfig: router,
        theme: lcTheme(colors, lang, fullFonts: look.fonts).copyWith(pageTransitionsTheme: const PageTransitionsTheme(builders: _transitions)),
        themeAnimationDuration: Motion.of(context, Motion.page),
        // English as written in India, so that the date picker reads day first like the boxes.
        locale: lang.name == 'en' ? const Locale('en', 'IN') : Locale(lang.name),
        supportedLocales: const [Locale('en', 'IN'), Locale('ml')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        scrollBehavior: const _Scroll(),
        builder: (context, child) => StringsScope(
          strings: Strings.of(lang, discreet: look.discreet),
          child: DefaultTextStyle(
            style: context.type.body.copyWith(color: context.colors.ink),
            child: _Gate(router: router, child: child!),
          ),
        ),
      );
    },
  );
}

const _transitions = <TargetPlatform, PageTransitionsBuilder>{
  TargetPlatform.android: kIsWeb ? _RiseTransitions() : PredictiveBackPageTransitionsBuilder(),
  TargetPlatform.iOS: kIsWeb ? _RiseTransitions() : CupertinoPageTransitionsBuilder(),
  TargetPlatform.macOS: _RiseTransitions(),
  TargetPlatform.windows: _RiseTransitions(),
  TargetPlatform.linux: _RiseTransitions(),
};

/// In a browser: a short fade and rise. A slide would fight the browser's own swipe back.
class _RiseTransitions extends PageTransitionsBuilder {
  const _RiseTransitions();
  @override
  Duration get transitionDuration => Motion.page;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> a, Animation<double> _, Widget child) {
    if (Motion.reduced(context)) return child;
    final t = CurvedAnimation(parent: a, curve: Motion.curve);
    return FadeTransition(
      opacity: t,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(t),
        child: child,
      ),
    );
  }
}

/// Dragging with a mouse scrolls too, as a finger does; the wheel works anyway.
class _Scroll extends MaterialScrollBehavior {
  const _Scroll();
  @override
  Set<PointerDeviceKind> get dragDevices => {PointerDeviceKind.touch, PointerDeviceKind.stylus, PointerDeviceKind.trackpad};
}

/// Decides what may be seen at all. While locked, loading or broken, the router and its pages
/// are not in the tree: nothing of her data exists to be read, by eye or by a screen reader.
class _Gate extends StatefulWidget {
  const _Gate({required this.router, required this.child});
  final GoRouter router;
  final Widget child;
  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  /// The app is in the background: nothing is drawn, so the app-switcher picture is blank.
  final _away = ValueNotifier(false);
  late final AppLifecycleListener _lifecycle;
  DateTime? _hiddenAt;
  Timer? _lockTimer;
  DateTime _lastEsc = DateTime(0);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _changed);
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    _lifecycle.dispose();
    _lockTimer?.cancel();
    _away.dispose();
    super.dispose();
  }

  void _changed(AppLifecycleState s) {
    final store = context.read<LunaStore>();
    if (s == AppLifecycleState.resumed) {
      _away.value = false;
      _lockTimer?.cancel();
      // Timers may not run in the background, so the time away is checked again here.
      final since = _hiddenAt;
      if (since != null && DateTime.now().difference(since).inSeconds >= store.state.prefs.autoLockMin * 60) store.lock();
      _hiddenAt = null;
      LockHold.release();
      return;
    }
    // In a browser "inactive" is only another window in front of this one.
    if (s == AppLifecycleState.inactive) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) _away.value = true;
      return;
    }
    _away.value = true;
    if (_hiddenAt != null || !store.state.pinEnabled || LockHold.held) return;
    _hiddenAt = DateTime.now();
    final minutes = store.state.prefs.autoLockMin;
    if (minutes == 0) {
      store.lock();
    } else {
      _lockTimer = Timer(Duration(minutes: minutes), store.lock);
    }
  }

  /// Esc twice hides, as the header button does. Never swallows the key.
  bool _key(KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
      final now = DateTime.now();
      if (now.difference(_lastEsc).inMilliseconds < 700) context.read<CoverCubit>().cover();
      _lastEsc = now;
    }
    return false;
  }

  Future<void> _uncover() async {
    final store = context.read<LunaStore>();
    final cover = context.read<CoverCubit>();
    if (store.state.pinEnabled) await store.lock();
    cover.uncover();
    if (store.db.flag(hideSeenKey) == null && !store.state.pinEnabled) {
      store.db.setFlag(hideSeenKey, '1');
      WidgetsBinding.instance.addPostFrameCallback((_) => _explain());
    }
  }

  void _explain() {
    final inside = widget.router.routerDelegate.navigatorKey.currentContext;
    if (inside == null) return;
    showLcSheet<void>(
      inside,
      title: inside.t('hide.explainTitle'),
      body: (context) => FormColumn(
        children: [
          Text(context.t('hide.explain')),
          LcButton(context.t('hide.ok'), kind: ButtonKind.primary, onTap: () => Navigator.pop(context)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<SessionCubit, SessionState>(
    buildWhen: (a, b) =>
        a.store.status != b.store.status || a.store.saveError != b.store.saveError || a.store.error != b.store.error || a.prefs.weekStart != b.prefs.weekStart,
    builder: (context, s) {
      final Widget body = switch (s.store.status) {
        StoreStatus.ready => Column(
          children: [
            if (s.store.saveError) const _SaveError(),
            Expanded(child: widget.child),
          ],
        ),
        StoreStatus.loading => _Blocking(child: Skeleton(discreet: s.prefs.discreet)),
        StoreStatus.locked => const _Blocking(child: LockPage()),
        StoreStatus.error => _Blocking(
          child: FormColumn(
            children: [
              Heading(context.t('app.name'), style: context.type.title, level: 1),
              Text(context.t(s.store.error == StoreError.newer ? 'error.newer' : 'error.unavailable')),
            ],
          ),
        ),
      };
      return ValueListenableBuilder(
        valueListenable: _away,
        builder: (context, away, _) => BlocBuilder<CoverCubit, bool>(
          builder: (context, covered) => ColoredBox(
            color: context.colors.bg,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Kept alive under the cover, so an unfinished form is still there after it.
                Offstage(
                  offstage: away || covered,
                  child: TickerMode(
                    enabled: !covered,
                    child: ExcludeFocus(excluding: covered, child: body),
                  ),
                ),
                const _UpdateBar(),
                if (covered && !away) HideCover(weekStart: s.prefs.weekStart, onReturn: _uncover),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// A screen outside the router. It has a Navigator of its own, for text fields and questions.
class _Blocking extends StatelessWidget {
  const _Blocking({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroControllerScope.none(
    child: Navigator(
      onGenerateRoute: (_) => PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => Material(
          color: context.colors.bg,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayStyle(context.colors),
            child: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: Space.s12, horizontal: Space.gutter),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: Space.content - 2 * Space.gutter),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SaveError extends StatelessWidget {
  const _SaveError();
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      color: context.colors.warn,
      padding: EdgeInsets.fromLTRB(Space.gutter, Space.s3 + MediaQuery.viewPaddingOf(context).top, Space.gutter, Space.s3),
      child: Text(context.t('save.failed'), style: TextStyle(color: context.colors.warnInk)),
    ),
  );
}

/// "New version ready." Web only.
class _UpdateBar extends StatelessWidget {
  const _UpdateBar();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Browser.instance.updateReady,
    builder: (context, ready, _) => !ready
        ? const SizedBox.shrink()
        : Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.all(Space.s3),
              child: Container(
                constraints: const BoxConstraints(maxWidth: Space.content),
                padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s2),
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  border: Border.all(color: context.colors.control),
                  borderRadius: const BorderRadius.all(Radii.control),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(context.t('update.ready'))),
                    LcButton(context.t('update.refresh'), onTap: Browser.instance.applyUpdate),
                  ],
                ),
              ),
            ),
          ),
  );
}

class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    stream.listen((_) => notifyListeners());
  }
}

/// Builds again only when what [read] gives is different.
class _Select<T> extends StatefulWidget {
  const _Select({required this.listenable, required this.read, required this.builder});
  final Listenable listenable;
  final T Function() read;
  final Widget Function(BuildContext context, T value) builder;
  @override
  State<_Select<T>> createState() => _SelectState<T>();
}

class _SelectState<T> extends State<_Select<T>> {
  late final _value = ValueNotifier(widget.read());
  late final Listenable _to = widget.listenable;

  @override
  void initState() {
    super.initState();
    _to.addListener(_look);
  }

  void _look() {
    // The router may tell of a new address in the middle of a build.
    if (WidgetsBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _set());
    } else {
      _set();
    }
  }

  void _set() {
    if (mounted) _value.value = widget.read();
  }

  @override
  void dispose() {
    _to.removeListener(_look);
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(valueListenable: _value, builder: (context, v, _) => widget.builder(context, v));
}
