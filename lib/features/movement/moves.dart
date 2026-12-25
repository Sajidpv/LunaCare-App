/// Port of src/components/Moves.tsx: Strength A, with a line drawing per move.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../ui/layout.dart';
import '../../ui/paths.dart';
import '../../ui/tokens.dart';

const _moves = [
  // sit to stand
  ['M10 34H30V64M30 34V8M10 34V64M46 14a6 6 0 1 0 .1 0M46 27L40 44L54 48V64'],
  // wall push-up
  ['M62 6V66M24 18a6 6 0 1 0 .1 0M28 30L40 46L28 66M31 34L48 32L62 30'],
  // glute bridge
  ['M4 60H68M13 46a6 6 0 1 0 .1 0M20 56L40 36L54 38L56 60'],
  // backpack row
  ['M16 18a6 6 0 1 0 .1 0M22 30L48 36L46 64M26 31L30 46M24 46H36V58H24ZM60 36V64M50 36H68'],
  // heel raise
  ['M36 8a6 6 0 1 0 .1 0M36 20V42L32 60L38 60M36 26L58 30M60 8V66'],
];

class Moves extends StatelessWidget {
  const Moves({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.s3,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s4,
        children: [
          for (final (i, drawing) in _moves.indexed)
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Space.s3,
                children: [
                  CustomPaint(
                    size: const Size.square(72),
                    painter: StrokePainter(drawing, color: context.colors.ink, width: 3, box: 72),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [Heading(context.t('move.m${i + 1}')), Text(context.t('move.m${i + 1}how'))],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      Text(context.t('move.between')),
    ],
  );
}
