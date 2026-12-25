/// The frame around every page inside the app: scrolling, the header of a tab or the bar with
/// Back, the navigation, and the message at the bottom.
library;

import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../ui/controls.dart';
import '../ui/icons.g.dart';
import '../ui/layout.dart';
import '../ui/motion.dart';
import '../ui/paths.dart';
import '../ui/tokens.dart';
import 'actions.dart';
import 'cover.dart';
import 'navigation.dart';
import 'routes.dart';
import 'session.dart';
import 'sheets.dart';

/// A scrolling page. Give either [tab] (Today, Calendar, Cycles, Kit) or [title].
class LcPage extends StatelessWidget {
  const LcPage({super.key, this.title, this.parent = Routes.today, this.onBack, this.tab = false, this.wash = false, this.controller, required this.children})
    : assert(tab || title != null);
  final String? title;

  /// Where Back goes when this page was opened directly.
  final String parent;

  /// In place of going back a page.
  final VoidCallback? onBack;
  final bool tab;

  /// Today's soft petal colour behind the top.
  final bool wash;
  final ScrollController? controller;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = context.isWide;
    final insets = MediaQuery.viewPaddingOf(context);
    final page = LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        controller: controller,
        child: Container(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          decoration: wash
              ? BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color.lerp(c.bg, c.petal, 0.55)!, c.bg],
                    // 420 px, however long the page is.
                    transform: const _FixedHeight(420),
                  ),
                )
              : null,
          padding: EdgeInsets.only(top: insets.top, bottom: Space.s12 + (wide ? 0 : 108 + insets.bottom)),
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? Space.wideContent : Space.content),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (tab)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: Space.gutter),
                    child: _TabHeader(),
                  )
                else
                  // Reaches 12 px further out than the text.
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.gutter - Space.s3),
                    child: TopBar(title: title!, parent: parent, onBack: onBack),
                  ),
                // CSS margins collapse: a section's own 32 above takes the place of this 16.
                if (!tab && children.firstOrNull is! Section) const SizedBox(height: Space.s4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return ColoredBox(
      color: c.bg,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle(c),
        // `<main>`: a screen reader can go straight to it.
        child: Semantics(role: SemanticsRole.main, container: true, explicitChildNodes: true, child: page),
      ),
    );
  }
}

SystemUiOverlayStyle overlayStyle(LcColors c) => (c.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
  statusBarColor: Colors.transparent,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarContrastEnforced: false,
);

class _FixedHeight extends GradientTransform {
  const _FixedHeight(this.height);
  final double height;
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.diagonal3Values(1, height / bounds.height, 1);
}

/// Profile name, Hide and Settings, on the four tabs.
class _TabHeader extends StatelessWidget {
  const _TabHeader();

  @override
  Widget build(BuildContext context) {
    final name = context.session.profile.name;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s2),
      // Large text or a long name: the buttons go under it.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Transform.translate(
            offset: const Offset(-Space.s2, 0),
            child: LcButton(
              name,
              kind: ButtonKind.plain,
              label: context.t('profile.current', {'name': name}),
              trailing: LcIcon(LcIcons.chevronDown, color: context.colors.primary),
              onTap: () => showProfileSheet(context),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: Space.s1,
            children: [
              LcButton(context.t('hide.button'), kind: ButtonKind.plain, onTap: context.read<CoverCubit>().cover),
              LcButton.icon(LcIcons.settings, label: context.t('settings.title'), href: Routes.settings, onTap: () => context.open(Routes.settings)),
            ],
          ),
        ],
      ),
    );
  }
}

/// The bar of every page that is not a tab: back, the page's name, and Hide.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.title, this.parent = Routes.today, this.onBack});
  final String title;
  final String parent;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final session = context.session;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.s2),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        spacing: Space.s2,
        children: [
          LcButton.icon(LcIcons.arrowLeft, label: context.t('action.back'), onTap: onBack ?? () => context.back(parent)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Heading(title, style: context.type.topTitle, level: 1),
                if (session.data.profiles.length > 1) Text(session.profile.name, style: context.type.sub.copyWith(color: c.muted)),
              ],
            ),
          ),
          LcButton(context.t('hide.button'), kind: ButtonKind.plain, onTap: context.read<CoverCubit>().cover),
        ],
      ),
    );
  }
}

/// Around the router's pages: the navigation stays while pages change.
class AppFrame extends StatelessWidget {
  const AppFrame({super.key, required this.path, required this.child});
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    final insets = MediaQuery.viewPaddingOf(context);
    final nav = _Nav(path: path, wide: wide);
    return Material(
      color: context.colors.bg,
      child: Stack(
        children: [
          Positioned.fill(left: wide ? Space.rail : 0, child: child),
          if (wide)
            Positioned(left: 0, top: 0, bottom: 0, width: Space.rail, child: nav)
          else
            Positioned(
              left: Space.s3,
              right: Space.s3,
              bottom: Space.s2 + insets.bottom,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: Space.content),
                  child: nav,
                ),
              ),
            ),
          Positioned(left: wide ? 124 : Space.s3, right: Space.s3, bottom: wide ? Space.s4 : 104 + insets.bottom, child: const ToastView()),
        ],
      ),
    );
  }
}

const _tabs = [
  (Routes.today, 'tab.today', LcIcons.circleDot),
  (Routes.calendar, 'tab.calendar', LcIcons.calendarDays),
  (Routes.cycles, 'tab.cycles', LcIcons.rows3),
  (Routes.kit, 'tab.kit', LcIcons.package),
];

class _Nav extends StatelessWidget {
  const _Nav({required this.path, required this.wide});
  final String path;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = [
      for (final (i, (href, label, icon)) in _tabs.indexed) ...[
        if (i == 2) _LogTab(wide: wide),
        _Tab(on: path == href, icon: icon, text: context.t(label), href: href, onTap: () => context.open(href)),
      ],
    ];
    return RepaintBoundary(
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.navigation,
        label: context.t('nav.label'),
        child: Container(
          padding: wide ? EdgeInsets.fromLTRB(Space.s1, Space.s6 + MediaQuery.viewPaddingOf(context).top, Space.s1, Space.s1) : const EdgeInsets.all(Space.s1),
          decoration: BoxDecoration(
            color: c.surface,
            border: wide ? Border(right: BorderSide(color: c.line)) : Border.all(color: c.line),
            borderRadius: wide ? null : const BorderRadius.all(Radii.sheet),
            boxShadow: wide ? null : [cssShadow(10, 28, -12, const Color.fromRGBO(61, 22, 48, 0.35))],
          ),
          child: wide
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Space.s2, children: items)
              : Row(children: [for (final x in items) Expanded(child: x)]),
        ),
      ),
    );
  }
}

/// Malayalam labels are longer: a little smaller, and never broken mid-word.
TextStyle _tabText(BuildContext context, {required bool on}) => TextStyle(
  fontSize: context.type.ml ? 10 : 13,
  height: 1.5,
  color: on ? context.colors.primary : context.colors.muted,
  fontWeight: on ? FontWeight.w700 : FontWeight.w400,
);

class _Tab extends StatelessWidget {
  const _Tab({required this.on, required this.icon, required this.text, required this.href, required this.onTap});
  final bool on;
  final String href;
  final LcIcons icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      href: href,
      selected: on,
      radius: Radii.panel,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.page),
        curve: Motion.curve,
        height: 56 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.6),
        decoration: BoxDecoration(color: on ? c.sunk : c.sunk.withValues(alpha: 0), borderRadius: const BorderRadius.all(Radii.panel)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LcIcon(icon, color: on ? c.primary : c.muted),
            Text(
              text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              textAlign: TextAlign.center,
              style: _tabText(context, on: on),
            ),
          ],
        ),
      ),
    );
  }
}

/// The raised + that opens the check-in.
class _LogTab extends StatelessWidget {
  const _LogTab({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final words = Text(context.t('nav.log'), maxLines: 1, softWrap: false, overflow: TextOverflow.visible, style: _tabText(context, on: true));
    final plus = Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.primary,
        shape: BoxShape.circle,
        border: Border.all(color: c.surface, width: 3),
      ),
      child: LcIcon(LcIcons.plus, size: 28, stroke: 2, color: c.onPrimary),
    );
    return Pressable(
      onTap: () => showQuickSheet(context),
      radius: Radii.panel,
      child: wide
          ? Column(mainAxisSize: MainAxisSize.min, children: [plus, words])
          : SizedBox(
              height: 56 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.6),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Positioned(top: -23.75, child: plus),
                  Positioned(bottom: 4.25, child: words),
                ],
              ),
            ),
    );
  }
}

/// The message at the bottom: rises in, and after a save draws a tick.
class ToastView extends StatelessWidget {
  const ToastView({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<ToastCubit, ToastMessage?>(
    builder: (context, note) => AnimatedSwitcher(
      duration: Motion.of(context, Motion.page),
      // The message on its way out is not said again.
      layoutBuilder: (now, before) => Stack(
        alignment: Alignment.center,
        children: [
          for (final w in before) ExcludeSemantics(child: w),
          ?now,
        ],
      ),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(a),
          child: child,
        ),
      ),
      child: note == null ? const SizedBox.shrink() : _Toast(note, key: ObjectKey(note)),
    ),
  );
}

class _Toast extends StatelessWidget {
  const _Toast(this.note, {super.key});
  final ToastMessage note;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      heightFactor: 1,
      child: Container(
        constraints: const BoxConstraints(maxWidth: Space.content, minHeight: 56),
        padding: const EdgeInsets.fromLTRB(Space.s4, Space.s1, Space.s2, Space.s1),
        decoration: BoxDecoration(color: c.ink, borderRadius: const BorderRadius.all(Radii.control)),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: c.bg),
          child: OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.end,
            children: [
              // `role="status"` around the words that are read out: one node may not be both.
              Semantics(
                role: SemanticsRole.status,
                container: true,
                explicitChildNodes: true,
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: Space.s2,
                    children: [
                      if (note.saved)
                        DrawIn(
                          builder: (_, t) => CustomPaint(size: const Size.square(18), painter: _Tick(c.bg, t)),
                        ),
                      Flexible(child: Text(note.text)),
                    ],
                  ),
                ),
              ),
              Wrap(
                children: [
                  for (final a in note.actions)
                    LcButton(
                      a.label,
                      kind: ButtonKind.plain,
                      color: c.bg,
                      textStyle: const TextStyle(decoration: TextDecoration.underline),
                      onTap: () {
                        context.read<ToastCubit>().hide();
                        a.run();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tick extends CustomPainter {
  const _Tick(this.color, this.t);
  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    for (final m in svgPath('M4 12l5 5L20 6').computeMetrics()) {
      canvas.drawPath(
        m.extractPath(0, m.length * t),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_Tick old) => old.t != t || old.color != color;
}
