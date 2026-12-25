/// Half vegetables, a quarter protein, a quarter grain. Labels are in the list beside it.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../ui/paths.dart';
import '../../ui/tokens.dart';
import '../shared/guide.dart';

const _parts = ['M100 8A92 92 0 0 0 100 192Z', 'M100 8A92 92 0 0 1 192 100H100Z', 'M100 100H192A92 92 0 0 1 100 192Z'];

class Plate extends StatelessWidget {
  const Plate({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.s4,
    runSpacing: Space.s4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Semantics(
        image: true,
        label: context.t('food.plate'),
        child: CustomPaint(
          size: const Size.square(180),
          painter: _PlatePainter(
            fill: context.colors.sunk,
            ink: context.colors.ink,
            text: context.type.body.copyWith(color: context.colors.ink, fontSize: 18, height: 1),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s4),
        child: IntrinsicWidth(
          child: Bullets(numbered: true, [
            for (final key in ['food.vegetables', 'food.protein', 'food.grain']) Text(context.t(key)),
          ]),
        ),
      ),
    ],
  );
}

class _PlatePainter extends CustomPainter {
  const _PlatePainter({required this.fill, required this.ink, required this.text});
  final Color fill;
  final Color ink;
  final TextStyle text;

  @override
  void paint(Canvas canvas, Size size) {
    StrokePainter(_parts, color: ink, width: 2, box: 200, fill: fill).paint(canvas, size);
    // The painter above has scaled the canvas to the 200 box.
    for (final (i, at) in const [Offset(54, 105), Offset(138, 66), Offset(138, 145)].indexed) {
      final painter = TextPainter(
        text: TextSpan(text: '${i + 1}', style: text),
        textDirection: TextDirection.ltr,
      )..layout();
      // Centred on x, with y at the baseline.
      painter.paint(canvas, Offset(at.dx - painter.width / 2, at.dy - painter.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(_PlatePainter old) => old.fill != fill || old.ink != ink || old.text != text;
}
