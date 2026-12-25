/// Changes on each day of a period, one chart per product. Products are never compared.
/// Port of src/components/prod/ProductChart.tsx.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/cycle/common.dart';
import '../../domain/cycle/estimate.dart';
import '../../domain/models.dart';
import '../../domain/products.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import 'charts.dart';

const _days = 8;

/// The average number of changes on each day of a period, for every product logged in at
/// least two periods.
List<({ProductId product, List<num> days})> productDays(AppSession s) {
  final AppSession(:data, :profile, :today) = s;
  final periods = byStart(s.periods.where((p) => p.start.compareTo(today) <= 0));
  final length = periodLength(periods, profile);
  final mine = changes(data, profile.id).where((c) => c.product != null && !(c.out ?? false)).toList();
  final charts = <({ProductId product, List<num> days})>[];
  for (final product in ProductId.values) {
    final ticks = mine.where((c) => c.product == product).toList();
    final days = [
      for (final p in periods)
        [for (var i = 0; i < _days && i < drawnEndDay(p, length, today) - toDay(p.start) + 1; i++) ticks.where((c) => c.date == addDays(p.start, i)).length],
    ];
    // Only periods in which this product was logged count.
    final used = days.where((d) => d.any((n) => n > 0)).toList();
    if (used.length < 2) continue;
    charts.add((
      product: product,
      days: List.generate(_days, (i) {
        final values = [
          for (final d in used)
            if (i < d.length) d[i],
        ];
        if (values.isEmpty) return 0;
        final tenths = (values.fold(0, (a, b) => a + b) / values.length * 10 + 0.5).floor();
        return tenths % 10 == 0 ? tenths ~/ 10 : tenths / 10;
      }),
    ));
  }
  return charts;
}

class ProductChart extends StatelessWidget {
  const ProductChart({super.key});

  @override
  Widget build(BuildContext context) {
    final charts = productDays(context.session);
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final chart in charts)
          Builder(
            key: Key('chart-changes-${wireOf(chart.product)}'),
            builder: (context) {
              final title = context.t('prod.chart', {'name': context.t('prod.${wireOf(chart.product)}')});
              return Section(
                panel: true,
                title: title,
                children: [
                  Muted(context.t('prod.chartNote')),
                  ColumnsChart(
                    label: title,
                    painter: (drawn) => BarsPainter(
                      values: chart.days,
                      top: chart.days.fold<num>(1, (a, b) => b > a ? b : a),
                      fill: c.primary,
                      ground: c.control,
                      ink: c.ink,
                      drawn: drawn,
                    ),
                  ),
                  TableDetails(
                    rows: [
                      for (final (i, v) in chart.days.indexed) (context.t('prod.day', {'n': i + 1}), context.t('prod.times', {'n': v})),
                    ],
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}
