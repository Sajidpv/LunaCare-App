/// The month of src/app/calendar/page.tsx and its key: the `.week`, `.day` and `.key` rules of
/// app.module.css.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/cycle/chance.dart';
import '../../ui/local_state.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';
import 'calendar_view_model.dart';

/// Height of a date (`.day`).
const _cell = 48.0;

/// How one date, or one swatch of the key, is painted.
@immutable
class DayPaint {
  const DayPaint({
    required this.fill,
    required this.ink,
    this.border,
    this.borderWidth = 1.5,
    this.stroke = BorderStyleKind.solid,
    required this.radius,
    this.inner,
    this.outline,
    this.outlineDashed = false,
    this.outlineInset = 3,
  });

  final Color fill;
  final Color ink;
  final Color? border;
  final double borderWidth;
  final BorderStyleKind stroke;
  final BorderRadius radius;

  /// `box-shadow: inset 0 0 0 2px`
  final Color? inner;
  final Color? outline;
  final bool outlineDashed;

  /// From the outer edge of the date to the outer edge of the outline.
  final double outlineInset;
}

enum BorderStyleKind { solid, dashed, dotted }

/// The colour of a level. Null: none (`period` has no colour of its own).
Color? levelFill(LcColors c, DayLevel? level) => switch (level) {
  DayLevel.low => c.chanceLow,
  DayLevel.medium => c.chanceMedium,
  DayLevel.high => c.chanceHigh,
  DayLevel.ovulation => c.ovulation,
  DayLevel.period || null => null,
};

Color levelInk(LcColors c, DayLevel? level) => switch (level) {
  DayLevel.high => c.onChanceHigh,
  DayLevel.ovulation => c.onOvulation,
  _ => c.ink,
};

const _none = Colors.transparent;

/// The cascade of the CSS rules, which differs between light and dark: the dark rules for
/// medium, high and ovulation are more specific than `.expectedDay` and `.logged`.
DayPaint dayPaint(
  LcColors c, {
  DayLevel? level,
  bool possible = false,
  bool expected = false,
  bool logged = false,
  bool runStart = false,
  bool runEnd = false,
  bool isToday = false,
  bool selected = false,
  bool breakDay = false,
}) {
  final byLevel = levelFill(c, level);
  var fill = byLevel ?? _none;
  var ink = levelInk(c, level);
  Color? border;
  var width = 1.5;
  var stroke = BorderStyleKind.solid;
  if (possible) {
    fill = byLevel ?? c.periodSoft.withValues(alpha: 0.4);
    border = c.period.withValues(alpha: 0.6);
    stroke = BorderStyleKind.dotted;
  }
  if (expected) {
    fill = c.periodSoft;
    border = c.period;
    width = 2;
    stroke = BorderStyleKind.dashed;
  }
  if (logged) {
    fill = c.period;
    ink = c.onPeriod;
  }
  if (c.dark && (level == DayLevel.medium || level == DayLevel.high || level == DayLevel.ovulation)) {
    fill = byLevel!;
    if (level != DayLevel.medium) ink = levelInk(c, level);
  }
  if (isToday) {
    border = c.primary;
    width = 3;
    stroke = BorderStyleKind.solid;
  }
  final radius = runStart && runEnd
      ? const BorderRadius.all(Radii.pill)
      // `.isToday` comes after `.runStart`, `.runEnd` and `.logged` and rounds all corners.
      : isToday
      ? const BorderRadius.all(Radii.cell)
      : runStart
      ? const BorderRadius.horizontal(left: Radii.pill)
      : runEnd
      ? const BorderRadius.horizontal(right: Radii.pill)
      : logged
      ? BorderRadius.zero
      : const BorderRadius.all(Radii.cell);
  return DayPaint(
    fill: fill,
    ink: ink,
    border: border,
    borderWidth: width,
    stroke: stroke,
    radius: radius,
    inner: logged && isToday ? c.bg : null,
    outline: !selected && !breakDay
        ? null
        : selected && logged
        ? c.onPeriod
        : breakDay
        ? c.period
        : c.ink,
    outlineDashed: breakDay,
    outlineInset: breakDay ? 1.5 : 3,
  );
}

/// The borders, shadow and outline of a date; the fill is drawn under it.
class _DayEdges extends CustomPainter {
  const _DayEdges(this.p);
  final DayPaint p;

  @override
  void paint(Canvas canvas, Size size) {
    final box = p.radius.toRRect(Offset.zero & size);
    void line(RRect outer, double width, Color color, BorderStyleKind kind) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width;
      final middle = outer.deflate(width / 2);
      if (kind == BorderStyleKind.solid) return canvas.drawRRect(middle, paint);
      final dash = kind == BorderStyleKind.dashed ? width * 2.5 : width;
      for (final m in (Path()..addRRect(middle)).computeMetrics()) {
        for (var at = 0.0; at < m.length; at += dash * 2) {
          canvas.drawPath(m.extractPath(at, at + dash), paint);
        }
      }
    }

    if (p.border case final color?) line(box, p.borderWidth, color, p.stroke);
    if (p.inner case final color?) line(box.deflate(p.borderWidth), 2, color, BorderStyleKind.solid);
    if (p.outline case final color?) {
      line(box.deflate(p.outlineInset), p.outlineDashed ? 1.5 : 2, color, p.outlineDashed ? BorderStyleKind.dashed : BorderStyleKind.solid);
    }
  }

  @override
  bool shouldRepaint(_DayEdges old) => old.p != p;
}

/// The flower that marks ovulation, so that it never depends on colour alone.
class _Flower extends CustomPainter {
  const _Flower(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final paint = Paint()..color = color;
    for (final at in const [Offset(12, 5), Offset(18.7, 9.8), Offset(16.1, 17.7), Offset(7.9, 17.7), Offset(5.3, 9.8)]) {
      canvas.drawCircle(at, 4.5, paint);
    }
  }

  @override
  bool shouldRepaint(_Flower old) => old.color != color;
}

Widget _flower(Color color) => CustomPaint(size: const Size.square(13), painter: _Flower(color));

Widget _dot(Color color, {double size = 5, double radius = 3, bool hollow = false}) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    color: hollow ? null : color,
    border: hollow ? Border.all(color: color) : null,
    borderRadius: BorderRadius.circular(radius),
  ),
);

/// Arrows move by a day or a week, Page Up and Down by a month; a swipe turns the month.
class MonthGrid extends StatefulWidget {
  const MonthGrid({super.key, required this.state});
  final CalendarState state;

  @override
  State<MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends LocalState<MonthGrid> {
  late final _focus = own(FocusNode(debugLabel: 'calendar'));

  /// -1 or 1 once the month has been turned: which way the new one slides in.
  int _travel = 0;
  double _dragged = 0;

  @override
  void didUpdateWidget(MonthGrid old) {
    super.didUpdateWidget(old);
    if (widget.state.month != old.state.month) _travel = widget.state.month.compareTo(old.state.month);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final vm = context.read<CalendarViewModel>();
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      vm.days(-1);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      vm.days(1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      vm.days(-7);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      vm.days(7);
    } else if (key == LogicalKeyboardKey.pageUp) {
      vm.month(-1);
    } else if (key == LogicalKeyboardKey.pageDown) {
      vm.month(1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget view(BuildContext context) {
    final s = widget.state;
    final lang = context.lang;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    // Seven columns that meet on whole pixels, so that a period has no seams in it.
    Widget week(List<Widget> cells) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: LayoutBuilder(
        builder: (context, box) {
          double edge(int i) => (box.maxWidth * i / 7 * dpr).round() / dpr;
          return Row(
            children: [for (final (i, cell) in cells.indexed) SizedBox(width: edge(i + 1) - edge(i), child: cell)],
          );
        },
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: formatDate(s.month, lang, DateStyle.monthYear),
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _onKey,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          supportedDevices: const {PointerDeviceKind.touch},
          onHorizontalDragStart: (_) => _dragged = 0,
          onHorizontalDragUpdate: (d) => _dragged += d.delta.dx,
          onHorizontalDragEnd: (_) {
            if (_dragged.abs() > 60) context.read<CalendarViewModel>().month(_dragged < 0 ? 1 : -1);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              week([
                for (final d in s.header)
                  // The web's column header: named in full, and not a heading to jump to.
                  Semantics(
                    label: formatDate(d, lang, DateStyle.weekday),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.s1),
                      child: ExcludeSemantics(
                        child: Text(
                          formatDate(d, lang, context.type.ml ? DateStyle.weekdayNarrow : DateStyle.weekdayShort),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.clip,
                          style: TextStyle(fontSize: 13, color: context.colors.muted),
                        ),
                      ),
                    ),
                  ),
              ]),
              ClipRect(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(s.month),
                  tween: Tween(begin: _travel == 0 || Motion.reduced(context) ? 1 : 0, end: 1),
                  duration: Motion.of(context, Motion.page),
                  curve: Motion.curve,
                  builder: (context, t, child) => Opacity(
                    opacity: t,
                    child: Transform.translate(offset: Offset(16.0 * _travel * (1 - t), 0), child: child),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final row in s.weeks)
                        week([
                          for (final day in row)
                            day == null
                                ? const SizedBox(height: _cell)
                                : _Day(
                                    day,
                                    key: ValueKey(day.date),
                                    onTap: () {
                                      _focus.requestFocus();
                                      context.read<CalendarViewModel>().select(day.date);
                                    },
                                  ),
                        ]),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day(this.day, {super.key, required this.onTap});
  final DayView day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = dayPaint(
      context.colors,
      level: day.level,
      possible: day.possible,
      expected: day.expected,
      logged: day.logged,
      runStart: day.runStart,
      runEnd: day.runEnd,
      isToday: day.isToday,
      selected: day.selected,
      breakDay: day.breakDay,
    );
    // Absolute positions in CSS start inside the border.
    final b = p.borderWidth;
    final level = day.logged ? null : day.level;
    return Padding(
      padding: EdgeInsets.only(left: day.runStart ? 2 : 0, right: day.runEnd ? 2 : 0),
      child: Semantics(
        identifier: 'date-${day.date}',
        container: true,
        button: true,
        selected: day.selected,
        label: [formatDate(day.date, context.lang), for (final w in day.about) context.t(w.key, w.params)].join(', '),
        onTap: onTap,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            // A day that has just been logged takes its colour gently.
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.quick),
              height: _cell,
              decoration: BoxDecoration(color: p.fill, borderRadius: p.radius),
              child: CustomPaint(
                painter: _DayEdges(p),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: p.ink),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        // Very large text shrinks to stay inside its date.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${day.number}'),
                              if (level != null)
                                level == DayLevel.ovulation
                                    ? _flower(p.ink)
                                    : Text(
                                        context.t('chance.mark.${level.name}'),
                                        style: const TextStyle(fontSize: 10, height: 1, fontWeight: FontWeight.w700),
                                      ),
                            ],
                          ),
                        ),
                      ),
                      if (day.sex) Positioned(left: b + 6, top: b + 6, child: _dot(p.ink, size: 6, radius: 4, hollow: true)),
                      if (day.planned) Positioned(right: b + 6, bottom: b + 6, child: _dot(p.ink, radius: 1)),
                      if (day.noted)
                        level != null
                            ? Positioned(right: b + 6, top: b + 6, child: _dot(p.ink))
                            : Positioned(
                                left: 0,
                                right: 0,
                                bottom: b + 5,
                                child: Center(child: _dot(p.ink)),
                              ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small mark of a level (`.levelMark`), in the key and in Today's card.
class LevelMark extends StatelessWidget {
  const LevelMark(this.level, {super.key});
  final DayLevel level;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = levelInk(c, level);
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minWidth: 22, minHeight: 16),
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: levelFill(c, level),
          border: level == DayLevel.period ? Border.all(color: c.line) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: level == DayLevel.ovulation
              ? _flower(ink)
              : Text(
                  context.t('chance.mark.${level.name}'),
                  style: TextStyle(fontSize: 11, height: 16 / 11, fontWeight: FontWeight.w700, color: ink),
                ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.paint, {this.dot = false});
  final DayPaint paint;
  final bool dot;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 22,
      height: 16,
      child: DecoratedBox(
        decoration: BoxDecoration(color: paint.fill, borderRadius: paint.radius),
        child: CustomPaint(
          painter: _DayEdges(paint),
          child: dot
              ? Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(padding: const EdgeInsets.only(bottom: 5), child: _dot(context.colors.ink)),
                )
              : null,
        ),
      ),
    ),
  );
}

/// What the colours and marks mean (`.key`).
class CalendarKey extends StatelessWidget {
  const CalendarKey({super.key, required this.state});
  final CalendarState state;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final chance = state.chance;
    const radius = BorderRadius.all(Radius.circular(8));
    DayPaint swatch(Color fill, [Color? border, double width = 1.5, BorderStyleKind stroke = BorderStyleKind.solid]) =>
        DayPaint(fill: fill, ink: c.ink, border: border, borderWidth: width, stroke: stroke, radius: radius);
    Widget item(Widget mark, String key) => MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s2,
        children: [
          mark,
          Flexible(child: Text(context.t(key))),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: Space.s3),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: context.t('calendar.key'),
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontSize: 14),
          child: Wrap(
            spacing: Space.s4,
            runSpacing: Space.s2,
            children: [
              if (!state.pregnant) ...[
                item(_Swatch(swatch(c.period)), 'calendar.logged'),
                item(_Swatch(swatch(c.periodSoft, c.period, 2, BorderStyleKind.dashed)), 'calendar.expected'),
                item(_Swatch(swatch(c.periodSoft.withValues(alpha: 0.4), c.period.withValues(alpha: 0.6), 1.5, BorderStyleKind.dotted)), 'calendar.possible'),
                if (chance is ChanceShown)
                  for (final level in DayLevel.values) item(LevelMark(level), levelKey(chance, level)),
              ],
              item(_Swatch(swatch(_none, c.primary, 2)), 'calendar.today'),
              item(_Swatch(swatch(_none), dot: true), 'calendar.notes'),
            ],
          ),
        ),
      ),
    );
  }
}
