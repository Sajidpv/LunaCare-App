/// Port of src/components/Weave.tsx. The signature element: one woven row per cycle, aligned
/// at day 1.
library;

import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/models.dart';
import '../../../domain/next_text.dart';
import '../../../ui/controls.dart';
import '../../../ui/local_state.dart';
import '../../../ui/motion.dart';
import '../../../ui/tokens.dart';
import '../today_view_model.dart';

// Once per cold open.
bool _woven = false;

class Weave extends StatefulWidget {
  const Weave({super.key, required this.cycles, this.onSelect});

  /// How many of the last ones.
  final int cycles;

  /// Null: the rows cannot be tapped.
  final void Function(Period period)? onSelect;

  @override
  State<Weave> createState() => _WeaveState();
}

class _WeaveState extends LocalState<Weave> {
  late final bool _animate;

  @override
  void initState() {
    super.initState();
    _animate = !_woven;
    _woven = true;
  }

  @override
  Widget view(BuildContext context) {
    final data = weaveOf(context.session, widget.cycles);
    if (data == null) return const SizedBox.shrink();
    final c = context.colors;
    final lang = context.lang;
    final onSelect = widget.onSelect;

    String note(WeaveRow r) => r.length != null ? '${r.length}' : context.t('weave.day', {'n': (r.today ?? 0) + 1});

    Widget row(WeaveRow r) {
      final strands = SizedBox(
        height: 24,
        child: CustomPaint(
          painter: StrandsPainter(r, data.columns, period: c.period, periodSoft: c.periodSoft, line: c.line, post: c.primary),
        ),
      );
      final child = Row(
        spacing: Space.s2,
        children: [
          Expanded(child: strands),
          SizedBox(
            // `4rem`, which grows with the text.
            width: MediaQuery.textScalerOf(context).scale(64),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                note(r),
                style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
          ),
        ],
      );
      if (!_animate || r.length != null) return child;
      return DrawIn(
        builder: (context, t) => ClipRect(clipper: _Wipe(t), child: child),
      );
    }

    final Widget rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        for (final r in data.rows)
          if (onSelect == null)
            KeyedSubtree(key: ValueKey(r.period.id), child: row(r))
          else
            Pressable(
              key: ValueKey(r.period.id),
              shrink: false,
              radius: Radii.cell,
              onTap: () => onSelect(r.period),
              // Starts with the text shown on the row, for people who use voice control.
              label:
                  '${note(r)}. ${r.length != null ? context.t('weave.edit', {'date': formatDate(r.period.start, lang), 'n': r.length!}) : context.t('weave.editCurrent', {'date': formatDate(r.period.start, lang)})}',
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.tap),
                child: Center(heightFactor: 1, child: row(r)),
              ),
            ),
      ],
    );

    // The margin above only: below, it collapses into the next section's.
    const margin = EdgeInsets.only(top: Space.s6);
    if (onSelect != null) return Padding(padding: margin, child: rows);

    final current = data.rows.last;
    final done = [for (final r in data.rows) ?r.length];
    final window = data.window;
    final said = [
      if (done.isNotEmpty) context.t('weave.label.lengths', {'lengths': done.join(', ')}),
      context.t('weave.label.day', {'day': (current.today ?? 0) + 1}),
      if (window != null) context.t('weave.label.expected', nextWords((center: window.center, from: window.from, to: window.to), lang)),
    ].join(' ');
    return Padding(
      padding: margin,
      child: Semantics(
        container: true,
        image: true,
        label: said,
        child: ExcludeSemantics(child: rows),
      ),
    );
  }
}

/// `clip-path: inset(0 100% 0 0)` to nothing.
class _Wipe extends CustomClipper<Rect> {
  const _Wipe(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * t, size.height);

  @override
  bool shouldReclip(_Wipe old) => old.t != t;
}

/// One row: the web app's SVG, `10 × columns` wide and stretched to the room there is, 24 high.
/// Strokes and dashes keep their own size (`non-scaling-stroke`).
class StrandsPainter extends CustomPainter {
  const StrandsPainter(this.row, this.columns, {required this.period, required this.periodSoft, required this.line, required this.post});
  final WeaveRow row;
  final int columns;
  final Color period;
  final Color periodSoft;
  final Color line;
  final Color post;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final sx = size.width / (columns * 10);
    RRect bead(int i, double x, double y, double w, double h, double rx, double ry) =>
        RRect.fromRectXY(Rect.fromLTWH((i * 10 + x) * sx, y, w * sx, h), rx * sx, ry);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.butt;
    void dashed(RRect box, double width, double dash, double gap) {
      for (final m in (Path()..addRRect(box)).computeMetrics()) {
        for (var at = 0.0; at < m.length; at += dash + gap) {
          canvas.drawPath(m.extractPath(at, at + dash), stroke(period, width));
        }
      }
    }

    bool within((int, int)? range, int i) => range != null && i >= range.$1 && i <= range.$2;

    final length = min(columns, row.length ?? columns);
    for (var i = 0; i < length; i++) {
      if (i < row.bleed) {
        canvas.drawRRect(bead(i, 0.8, 2, 8.4, 20, 4.2, 6), Paint()..color = period);
      } else if (within(row.expected, i)) {
        final box = bead(i, 1.5, 3, 7, 18, 3.5, 6);
        canvas.drawRRect(box, Paint()..color = periodSoft);
        dashed(box, 1.5, 3, 2);
      } else if (within(row.possible, i)) {
        dashed(bead(i, 1.5, 7, 7, 10, 3.5, 5), 1, 1, 2);
      } else {
        // A round bead however the row is stretched.
        canvas.drawCircle(Offset((i * 10 + 5) * sx, i.isOdd ? 10 : 14), 2.5, Paint()..color = line);
      }
    }
    final today = row.today;
    if (today != null && today < columns) {
      final x = (today * 10 + 5) * sx;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), stroke(post, 3)..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(StrandsPainter old) =>
      old.row != row || old.columns != columns || old.period != period || old.periodSoft != periodSoft || old.line != line || old.post != post;
}
