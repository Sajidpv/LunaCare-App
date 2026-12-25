/// The bar drawings of the Cycles page: the web app's `.columnsChart` SVGs, and the table
/// that folds out under them.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../ui/layout.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';
import '../shared/line_chart.dart';

/// `.columnsChart`: 96 high, [width] units stretched over the room there is, 100 units tall.
/// Lines keep their own thickness.
class ColumnsChart extends StatelessWidget {
  const ColumnsChart({super.key, required this.label, required this.painter, this.tips});
  final String label;
  final CustomPainter Function(double drawn) painter;

  /// Shown when the pointer rests on a column (the SVG's `<title>`), one for each.
  final List<String>? tips;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: label,
    child: SizedBox(
      height: 96,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: DrawIn(builder: (context, t) => CustomPaint(painter: painter(t))),
          ),
          if (tips case final tips?)
            Row(
              children: [
                for (final tip in tips)
                  Expanded(
                    child: Tooltip(message: tip, excludeFromSemantics: true, child: const SizedBox.expand()),
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}

/// Bars from the ground, [columns] places wide. [open] stacks a second amount as an outline;
/// [mean] is the dashed line.
class BarsPainter extends CustomPainter {
  const BarsPainter({
    required this.values,
    this.open,
    required this.top,
    this.mean,
    int? columns,
    required this.fill,
    required this.ground,
    required this.ink,
    required this.drawn,
  }) : columns = columns ?? values.length;

  final List<num?> values;
  final List<num?>? open;
  final num top;
  final num? mean;
  final int columns;
  final Color fill;
  final Color ground;
  final Color ink;
  final double drawn;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / (columns * 10), sy = size.height / 100;
    double height(num v) => v / top * 92;
    RRect bar(int i, double y, double h) => RRect.fromRectXY(Rect.fromLTWH((i * 10 + 1.5) * sx, y * sy, 7 * sx, h * sy), sx, sy);
    for (var i = 0; i < values.length; i++) {
      final value = values[i] ?? 0;
      if (value != 0) {
        final h = height(value) * drawn;
        canvas.drawRRect(bar(i, 100 - h, h), Paint()..color = fill);
      }
      final more = open?[i] ?? 0;
      if (more != 0) {
        final y = 100 - height(value + more) * drawn;
        final h = (height(more) - 2).clamp(1, double.infinity) * drawn;
        canvas.drawRRect(
          bar(i, y, h),
          Paint()
            ..color = fill
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
    final line = Paint()..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), line..color = ground);
    if (mean case final mean?) {
      final y = (100 - height(mean)) * sy;
      dashed(canvas, Offset(0, y), Offset(size.width, y), ink);
    }
  }

  @override
  bool shouldRepaint(BarsPainter old) =>
      old.values != values ||
      old.open != open ||
      old.top != top ||
      old.mean != mean ||
      old.columns != columns ||
      old.fill != fill ||
      old.ground != ground ||
      old.ink != ink ||
      old.drawn != drawn;
}

/// `line.mean`: ink, `stroke-dasharray: 4 3`.
void dashed(Canvas canvas, Offset from, Offset to, Color color) {
  final length = (to - from).distance;
  if (length == 0) return;
  final step = (to - from) / length;
  final paint = Paint()
    ..color = color
    ..strokeWidth = 1;
  for (var at = 0.0; at < length; at += 7) {
    canvas.drawLine(from + step * at, from + step * (at + 4 > length ? length : at + 4), paint);
  }
}

/// `.ends`: the first and last label under a chart, not read out.
class ChartEnds extends StatelessWidget {
  const ChartEnds(this.first, this.last, {super.key});
  final String first;
  final String last;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DefaultTextStyle.merge(
      style: TextStyle(fontSize: 13, color: context.colors.muted),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: Space.s2,
        children: [
          Flexible(child: Text(first)),
          Flexible(child: Text(last, textAlign: TextAlign.end)),
        ],
      ),
    ),
  );
}

/// "Table": the same numbers in words, folded away.
class TableDetails extends StatelessWidget {
  const TableDetails({super.key, required this.rows, this.caption});
  final List<(String, String)> rows;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final body = DefaultTextStyle.of(context).style;
    // `.small` is the summary's; the table inside is at the size of the text around it.
    return DefaultTextStyle.merge(
      style: context.type.small,
      child: Details(
        summary: context.t('cycles.table'),
        children: [
          DefaultTextStyle(
            style: body,
            child: ChartTable(rows: rows, caption: caption),
          ),
        ],
      ),
    );
  }
}
