/// Port of src/components/Ring.tsx. Where today falls in the current estimate, and nothing
/// more: no ring without an estimate, and when late it is full and says by how much.
library;

import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/models.dart';
import '../../../ui/motion.dart';
import '../../../ui/tokens.dart';
import '../today_view_model.dart';

class CycleRing extends StatelessWidget {
  const CycleRing({super.key});

  @override
  Widget build(BuildContext context) {
    final ring = ringOf(context.session);
    if (ring == null) return const SizedBox.shrink();
    final c = context.colors;
    final ml = context.lang == Lang.ml;
    final of = ring.late > 0 ? context.t('ring.late', {'n': ring.late}) : context.t('ring.of', {'n': ring.length});
    final label = [
      context.t('ring.label', {'day': ring.day, 'n': ring.length}),
      if (ring.late > 0) context.t('ring.late', {'n': ring.late}),
      if (ring.rough) context.t('ring.rough'),
    ].join(' ');
    return Semantics(
      key: const Key('ring'),
      container: true,
      image: true,
      label: label,
      child: ExcludeSemantics(
        child: Center(
          child: SizedBox.square(
            dimension: 132,
            child: RepaintBoundary(
              child: DrawIn(
                builder: (context, t) => CustomPaint(
                  painter: RingPainter(
                    // The arcs sweep in once.
                    done: min(ring.day, ring.length) / ring.length * t,
                    bled: min(ring.bled, ring.length) / ring.length * t,
                    track: c.sunk,
                    doneColor: c.primary,
                    bledColor: c.period,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(Space.s4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 100),
                        child: DefaultTextStyle.merge(
                          style: TextStyle(fontSize: ml ? 10 : 12, height: 1.2, color: c.muted),
                          textAlign: TextAlign.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(context.t('ring.day')),
                              Text('${ring.day}', style: context.type.headFigure(32).copyWith(color: c.ink)),
                              Text(of),
                              if (ring.rough) Text(context.t('ring.rough')),
                            ],
                          ),
                        ),
                      ),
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
}

/// The SVG of the web app, in its 120 box: radius 52, 12 wide, from 12 o'clock.
class RingPainter extends CustomPainter {
  const RingPainter({required this.done, required this.bled, required this.track, required this.doneColor, required this.bledColor});

  /// Parts of the whole turn.
  final double done;
  final double bled;
  final Color track;
  final Color doneColor;
  final Color bledColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    const centre = Offset(60, 60);
    final box = Rect.fromCircle(center: centre, radius: 52);
    Paint stroke(Color color, [StrokeCap cap = StrokeCap.butt]) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = cap;
    void arc(double part, Paint paint) {
      if (part >= 1) {
        canvas.drawCircle(centre, 52, paint);
      } else if (part > 0) {
        canvas.drawArc(box, -pi / 2, part * 2 * pi, false, paint);
      }
    }

    canvas.drawCircle(centre, 52, stroke(track));
    arc(done, stroke(doneColor, StrokeCap.round));
    arc(bled, stroke(bledColor));
  }

  @override
  bool shouldRepaint(RingPainter old) => old.done != done || old.bled != bled || old.track != track || old.doneColor != doneColor || old.bledColor != bledColor;
}
