/// The page furniture of components/app.module.css: sections, panels, rows, points.
library;

import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';

import 'controls.dart';
import 'icons.g.dart';
import 'motion.dart';
import 'paths.dart';
import 'tokens.dart';

/// `.panel`: a white card. [warn]: yellow, for things that need attention.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.children,
    this.gap = Space.s2,
    this.padding = const EdgeInsets.all(Space.s4),
    this.warn = false,
    this.alert = false,
    this.redEdge = false,
  });
  final List<Widget> children;
  final double gap;
  final EdgeInsets padding;
  final bool warn;

  /// `.alert`: bold, with a thick left edge.
  final bool alert;

  /// `.redEdge`: the strongest warning.
  final bool redEdge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = warn ? c.warnInk : c.ink;
    final edge = redEdge ? Border.all(color: c.period, width: 3) : Border.all(color: warn ? Colors.transparent : c.line);
    final panel = Container(
      decoration: BoxDecoration(
        color: warn ? c.warn : c.surface,
        border: edge,
        borderRadius: const BorderRadius.all(Radii.panel),
        boxShadow: warn ? null : c.panelShadow,
      ),
      padding: padding,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: ink, fontWeight: alert ? FontWeight.w600 : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: children),
      ),
    );
    return alert ? CustomPaint(foregroundPainter: _LeftEdge(c.warnInk), child: panel) : panel;
  }
}

/// `border-left: 4px` of a rounded box: it follows the corners and thins to nothing.
class _LeftEdge extends CustomPainter {
  const _LeftEdge(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radii.panel.x;
    final outer = RRect.fromRectAndRadius(Offset.zero & size, Radii.panel);
    final inner = RRect.fromLTRBAndCorners(
      4,
      0,
      size.width,
      size.height,
      topLeft: Radius.elliptical(r - 4, r),
      bottomLeft: Radius.elliptical(r - 4, r),
      topRight: Radii.panel,
      bottomRight: Radii.panel,
    );
    canvas.drawDRRect(outer, inner, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LeftEdge old) => old.color != color;
}

/// `.section`: 32 above, 12 between its children. With [panel] it is also a card.
class Section extends StatelessWidget {
  const Section({super.key, this.title, this.trailing, required this.children, this.panel = false, this.warn = false, this.index});
  final String? title;

  /// Beside the title (`.headRow`).
  final Widget? trailing;
  final List<Widget> children;
  final bool panel;
  final bool warn;

  /// Gives the section its entrance, in this order on the page.
  final int? index;

  @override
  Widget build(BuildContext context) {
    final all = [
      if (title != null)
        trailing == null
            ? Heading(title!)
            : SizedBox(
                width: double.infinity,
                // `.headRow`: what is beside the title goes under it when there is no room.
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Space.s2,
                  runSpacing: Space.s2,
                  children: [Heading(title!), trailing!],
                ),
              ),
      ...children,
    ];
    final body = panel || warn
        ? Panel(warn: warn, gap: Space.s3, children: all)
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Space.s3, children: all);
    return Padding(
      padding: const EdgeInsets.only(top: Space.s8),
      child: index == null ? body : Reveal(index: index!, child: body),
    );
  }
}

/// `<h2 className="heading">`
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.style, this.level = 2});

  /// 1 is the title of the page, as `<h1>`.
  final int level;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    headingLevel: level,
    child: Text(text, style: style ?? context.type.heading),
  );
}

/// `.muted`; [small] adds the small role.
class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.small = false});
  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) => Text(text, style: (small ? context.type.small : const TextStyle()).copyWith(color: context.colors.muted));
}

/// Children at their own width, wrapping (`.links`), not stretched by the column around them.
class Links extends StatelessWidget {
  const Links({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Wrap(spacing: Space.s2, runSpacing: Space.s2, children: children),
  );
}

/// `.list`: rows with a line above each and below the last.
class LcList extends StatelessWidget {
  const LcList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final line = BorderSide(color: context.colors.line);
    return Semantics(
      role: SemanticsRole.list,
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed)
            Semantics(
              role: SemanticsRole.listItem,
              container: true,
              explicitChildNodes: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: line, bottom: i == children.length - 1 ? line : BorderSide.none),
                ),
                child: child,
              ),
            ),
        ],
      ),
    );
  }
}

/// `.row`: at least 56 high. [title] grows; [sub] is under it.
class LcRow extends StatelessWidget {
  const LcRow({super.key, this.leading, required this.title, this.sub, this.trailing});
  final Widget? leading;
  final String title;
  final String? sub;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s1),
      child: Row(
        spacing: Space.s3,
        children: [
          ?leading,
          Expanded(
            child: TitleSub(title: title, sub: sub),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

class TitleSub extends StatelessWidget {
  const TitleSub({super.key, required this.title, this.sub});
  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title),
      if (sub != null) Text(sub!, style: context.type.sub.copyWith(color: context.colors.muted)),
    ],
  );
}

/// `.navRow`: a row of Settings that opens something.
class NavRow extends StatelessWidget {
  const NavRow({super.key, required this.icon, required this.title, this.sub, required this.onTap, this.href, this.focusNode});
  final FocusNode? focusNode;
  final LcIcons icon;
  final String title;
  final String? sub;
  final VoidCallback onTap;
  final String? href;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      href: href,
      focusNode: focusNode,
      shrink: false,
      radius: Radii.cell,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s2),
          child: Row(
            spacing: Space.s3,
            children: [
              LcIcon(icon, color: c.primary),
              Expanded(
                child: TitleSub(title: title, sub: sub),
              ),
              LcIcon(LcIcons.chevronRight, size: 20, color: c.primary),
            ],
          ),
        ),
      ),
    );
  }
}

final _sentence = RegExp(r'(?<=[.!?…])\s+');

/// A paragraph as its sentences. No word is dropped or changed.
List<String> sentences(String text) => text.split(_sentence).where((s) => s.isNotEmpty).toList();

/// Instructions shown one sentence to a line, each with a tick or [icon].
class Points extends StatelessWidget {
  const Points(this.texts, {super.key, this.icon = LcIcons.check});
  final List<String> texts;
  final LcIcons icon;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.s2,
    children: [
      for (final line in texts.expand(sentences))
        MergeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.s3,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: LcIcon(icon, size: 18, stroke: 2, color: context.colors.primary),
              ),
              Expanded(child: Text(line)),
            ],
          ),
        ),
    ],
  );
}

/// Numbered steps.
class Steps extends StatelessWidget {
  const Steps(this.items, {super.key});
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s2,
      children: [
        for (final (i, line) in items.indexed)
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.s3,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(color: c.onPrimary, fontWeight: FontWeight.w700, fontSize: 14, height: 1),
                  ),
                ),
                Expanded(child: Text(line)),
              ],
            ),
          ),
      ],
    );
  }
}

/// `<details>`. [marker]: the web app's summary keeps the browser's triangle only where it is
/// not laid out as a row, which is one place.
class Details extends StatefulWidget {
  const Details({super.key, required this.summary, required this.children, this.marker = false});
  final bool marker;
  final String summary;
  final List<Widget> children;
  @override
  State<Details> createState() => _DetailsState();
}

class _DetailsState extends State<Details> {
  final _open = ValueNotifier(false);

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _open,
    builder: (context, open, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          onTap: () => _open.value = !open,
          expanded: open,
          shrink: false,
          radius: Radii.cell,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.tap),
            child: Row(
              spacing: Space.s2,
              children: [
                if (widget.marker)
                  AnimatedRotation(
                    turns: open ? 0.25 : 0,
                    duration: Motion.of(context, Motion.quick),
                    child: const LcIcon(LcIcons.chevronRight, size: 16, stroke: 2.5),
                  ),
                Expanded(child: Text(widget.summary, style: context.type.label)),
              ],
            ),
          ),
        ),
        Expand(
          open: open,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Space.s3, children: widget.children),
        ),
      ],
    ),
  );
}

/// `.columns`: side by side from 900 px, else one after the other.
class TwoColumns extends StatelessWidget {
  const TwoColumns({super.key, required this.first, required this.second});
  final List<Widget> first;
  final List<Widget> second;

  @override
  Widget build(BuildContext context) {
    Widget column(List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    // The keys keep each half's state when a tablet is turned.
    if (!context.isWide) return column([...first, ...second]);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.s12,
      children: [
        Expanded(child: column(first)),
        Expanded(child: column(second)),
      ],
    );
  }
}

/// The outline of Today, shown while her data is read. web/index.html draws the same thing
/// before Flutter starts: keep the two alike.
class Skeleton extends StatelessWidget {
  const Skeleton({super.key, required this.discreet});
  final bool discreet;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget bar() => FractionallySizedBox(
      widthFactor: 0.8,
      child: Container(
        height: 16,
        decoration: BoxDecoration(color: c.sunk, borderRadius: const BorderRadius.all(Radii.pill)),
      ),
    );
    Widget card(List<Widget> children) => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: Space.s6, horizontal: Space.s4),
      decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.all(Radii.panel)),
      child: Column(spacing: Space.s3, children: children),
    );
    return ExcludeSemantics(
      child: Column(
        spacing: Space.s4,
        children: [
          Opacity(
            opacity: discreet ? 0 : 1,
            child: Text('LunaCare', style: context.type.headFigure(24).copyWith(color: c.primary, height: 1.5625)),
          ),
          card([
            Container(
              width: 132,
              height: 132,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: c.sunk, width: 12),
              ),
            ),
            bar(),
            bar(),
          ]),
          card([bar(), bar()]),
        ],
      ),
    );
  }
}

/// `.formError`, said at once by a screen reader.
class FormError extends StatelessWidget {
  const FormError(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: TextStyle(color: context.colors.period, fontWeight: FontWeight.w600),
    ),
  );
}

/// Names a block for the browser tests (`data-testid` in the web app). Nothing is seen or said.
class TestId extends StatelessWidget {
  const TestId(this.id, {super.key, required this.child});
  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(identifier: id, container: true, explicitChildNodes: true, child: child);
}
