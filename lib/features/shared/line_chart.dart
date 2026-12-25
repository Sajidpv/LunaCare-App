/// Port of src/components/LineChart.tsx, and the table every chart shows its numbers in.
library;

import 'package:flutter/widgets.dart';

import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';

/// `.table`: columns of equal width, a line under every row.
class ChartTable extends StatelessWidget {
  const ChartTable({super.key, required this.rows, this.head, this.caption});

  /// The first cell names the row.
  final List<(String, String)> rows;
  final (String, String)? head;

  /// Said by a screen reader only.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final line = BorderSide(color: context.colors.line);
    Widget row((String, String) cells, FontWeight weight) => MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(bottom: line)),
        child: DefaultTextStyle.merge(
          style: TextStyle(fontWeight: weight, fontFeatures: const [FontFeature.tabularFigures()]),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final text in [cells.$1, cells.$2])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: Space.s2),
                      child: Text(text),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: caption,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [if (head case final head?) row(head, FontWeight.w600), for (final cells in rows) row(cells, const FontWeight(450))],
      ),
    );
  }
}

/// Converted readings can carry long float tails; a whole number prints as "62", not "62.0".
num _round(num value) {
  final r = (value * 100 + 0.5).floor() / 100;
  return r == r.truncateToDouble() ? r.toInt() : r;
}

/// One series. Readings more than [gap] days apart are not joined. No trend words or norms.
class LineChart extends StatefulWidget {
  const LineChart({super.key, required this.name, required this.points, required this.gap});
  final String name;
  final List<({ISODate date, num value})> points;

  /// Readings more than this many days apart are not joined.
  final int gap;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends LocalState<LineChart> {
  late final _table = local(false);

  @override
  Widget view(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) return const SizedBox.shrink();
    final values = [for (final p in points) _round(p.value)];
    final min = values.reduce((a, b) => b < a ? b : a);
    final max = values.reduce((a, b) => b > a ? b : a);
    final lang = context.lang;
    final table = _table.value;
    String short(ISODate d) => formatDate(d, lang, DateStyle.dayMon);

    return Section(
      children: [
        // `.headRow` wraps: with large text the button goes under the name.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.s2,
            children: [
              Heading(widget.name),
              LcButton(context.t(table ? 'cycles.chart' : 'cycles.table'), kind: ButtonKind.plain, onTap: () => _table.value = !table),
            ],
          ),
        ),
        if (table)
          ChartTable(
            head: (context.t('cycles.date'), context.t('cycles.value')),
            rows: [for (final p in points) (formatDate(p.date, lang), '${_round(p.value)}')],
          )
        else
          Semantics(
            container: true,
            image: true,
            label: context.t('cycles.chartLabel', {'name': widget.name, 'count': points.length, 'min': min, 'max': max}),
            child: AspectRatio(
              aspectRatio: 320 / 132,
              child: DrawIn(
                builder: (context, t) => CustomPaint(
                  painter: _LinePainter(
                    points: points,
                    gap: widget.gap,
                    min: min,
                    max: max,
                    first: short(points.first.date),
                    last: toDay(points.last.date) == toDay(points.first.date) ? null : short(points.last.date),
                    line: context.colors.line,
                    primary: context.colors.primary,
                    // 13 in the drawing's own units: it grows with the drawing, not the text.
                    text: context.type.body.copyWith(color: context.colors.muted, fontSize: 13, height: 1),
                    drawn: t,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The web app's SVG, 320 × 132.
class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.points,
    required this.gap,
    required this.min,
    required this.max,
    required this.first,
    required this.last,
    required this.line,
    required this.primary,
    required this.text,
    required this.drawn,
  });
  final List<({ISODate date, num value})> points;
  final int gap;
  final num min;
  final num max;
  final String first;
  final String? last;
  final Color line;
  final Color primary;
  final TextStyle text;
  final double drawn;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 320);
    final from = toDay(points.first.date), to = toDay(points.last.date);
    double x(ISODate d) => to == from ? 180 : 44 + (toDay(d) - from) / (to - from) * 268;
    double y(num v) => max == min ? 60 : 100 - (v - min) / (max - min) * 80;

    /// [baseline] is where the letters stand, as in SVG.
    void words(String s, double at, double baseline, {bool end = false}) {
      final painter = TextPainter(
        text: TextSpan(text: s, style: text),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(end ? at - painter.width : at, baseline - painter.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
      painter.dispose();
    }

    for (final v in max == min ? [max] : [max, min]) {
      canvas.drawLine(
        Offset(44, y(v)),
        Offset(312, y(v)),
        Paint()
          ..color = line
          ..strokeWidth = 1,
      );
      words('$v', 0, y(v) + 4);
    }
    words(first, 44, 126);
    if (last case final last?) words(last, 312, 126, end: true);

    canvas.clipRect(Rect.fromLTWH(0, 0, 44 + 272 * drawn, 132));
    final path = Path();
    for (final (i, p) in points.indexed) {
      if (i > 0 && toDay(p.date) - toDay(points[i - 1].date) <= gap) {
        path.lineTo(x(p.date), y(p.value));
      } else {
        path.moveTo(x(p.date), y(p.value));
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final p in points) {
      canvas.drawCircle(Offset(x(p.date), y(p.value)), 3, Paint()..color = primary);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.points != points || old.first != first || old.last != last || old.line != line || old.primary != primary || old.text != text || old.drawn != drawn;
}
