/// Draws the app's own SVG path data: icons, faces, movement drawings, the blossom.
library;

import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';

import 'icons.g.dart';
import 'tokens.dart';

class _Proxy extends PathProxy {
  final path = Path();
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) => path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void close() => path.close();
}

final Map<String, Path> _cache = {};

/// Parsed once; callers must not change the result.
Path svgPath(String d) => _cache[d] ??= () {
  final proxy = _Proxy();
  writeSvgPathDataToPath(d, proxy);
  return proxy.path;
}();

/// `<svg viewBox="0 0 box box" fill="none" stroke="currentColor">` with round ends.
class StrokePainter extends CustomPainter {
  const StrokePainter(this.paths, {required this.color, this.width = 1.75, this.box = 24, this.fill});
  final List<String> paths;
  final Color color;
  final double width;
  final double box;

  /// Fills the shapes too, for example the plate.
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / box, size.height / box);
    if (fill case final fill?) {
      for (final d in paths) {
        canvas.drawPath(svgPath(d), Paint()..color = fill);
      }
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final d in paths) {
      canvas.drawPath(svgPath(d), paint);
    }
  }

  @override
  bool shouldRepaint(StrokePainter old) => old.color != color || old.width != width || old.paths != paths || old.fill != fill;
}

/// An outline icon. Colour: [color], or the text around it. Decorative: say it in words too.
class LcIcon extends StatelessWidget {
  const LcIcon(this.icon, {super.key, this.size = 22, this.stroke = 1.75, this.color});
  final LcIcons icon;
  final double size;
  final double stroke;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: StrokePainter(icon.paths, color: color ?? DefaultTextStyle.of(context).style.color ?? context.colors.ink, width: stroke),
  );
}

const _petal = 'M24 22C18 19 14 11 18 6C20 3.5 22.8 4.6 24 7C25.6 4.2 29 3.6 30.8 6.6C33.6 11.6 30 19 24 22Z';
const _middle = 'M21 23.5c.5-2.6 4-3.4 5.6-1.4 1.6 2.1.2 5-2.5 5.1-2.2.1-3.4-1.7-3.1-3.7Z';
// Small differences in angle and size keep it from looking stamped.
const _turns = [(-3.0, 1.0), (70.0, 0.93), (146.0, 0.98), (214.0, 0.92), (289.0, 0.96)];

/// The app's one motif: five uneven petals. Decorative only, used sparingly, and left out in
/// discreet mode by whoever shows it.
class Blossom extends StatelessWidget {
  const Blossom({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // The name is for the browser tests (`data-blossom`); there is nothing to say.
    return Semantics(
      identifier: 'blossom',
      container: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: BlossomPainter(petal: c.petal, line: c.primary),
        ),
      ),
    );
  }
}

class BlossomPainter extends CustomPainter {
  const BlossomPainter({required this.petal, required this.line});
  final Color petal;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    final fill = Paint()..color = petal;
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;
    for (final (angle, scale) in _turns) {
      canvas
        ..save()
        ..translate(24, 24)
        ..rotate(angle * 3.141592653589793 / 180)
        ..scale(scale)
        ..translate(-24, -24)
        ..drawPath(svgPath(_petal), fill)
        ..drawPath(svgPath(_petal), stroke)
        ..restore();
    }
    canvas.drawPath(svgPath(_middle), Paint()..color = line);
  }

  @override
  bool shouldRepaint(BlossomPainter old) => old.petal != petal || old.line != line;
}

/// Outlines a rounded box with dashes (`border: 2px dashed`).
class DashedBorder extends CustomPainter {
  const DashedBorder({required this.color, this.width = 1, this.radius = Radii.cell, this.dash = 4, this.gap = 3});
  final Color color;
  final double width;
  final Radius radius;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius((Offset.zero & size).deflate(width / 2), radius);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final PathMetric m in (Path()..addRRect(box)).computeMetrics()) {
      for (var at = 0.0; at < m.length; at += dash + gap) {
        canvas.drawPath(m.extractPath(at, at + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorder old) => old.color != color || old.width != width;
}
