/// One series: bars, and the same numbers as a table. Port of src/components/mode/Bars.tsx.
library;

import 'package:material_ui/material_ui.dart';

import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import 'charts.dart';

/// Its parts, to stand in a card beside the others: heading, drawing, table.
List<Widget> bars(BuildContext context, String title, List<({String label, int value, String text})> rows, {Key? key}) {
  final c = context.colors;
  final top = rows.fold(1, (a, r) => r.value > a ? r.value : a);
  return [
    Heading(title, key: key),
    ColumnsChart(
      label: title,
      painter: (drawn) => BarsPainter(
        values: [for (final r in rows) r.value],
        top: top,
        // Room for at least six, so that one bar is not as wide as the card.
        columns: rows.length < 6 ? 6 : rows.length,
        fill: c.primary,
        ground: c.control,
        ink: c.ink,
        drawn: drawn,
      ),
    ),
    TableDetails(caption: title, rows: [for (final r in rows) (r.label, r.text)]),
  ];
}
