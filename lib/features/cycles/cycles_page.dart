/// Port of src/app/cycles/page.tsx: what her cycles usually look like, and what was logged.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/cycle/estimate.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/paths.dart';
import '../../ui/tokens.dart';
import '../calendar/outlook_card.dart';
import '../shared/line_chart.dart';
import '../shared/names.dart';
import '../shared/opt_in_sheet.dart';
import '../shared/period_sheet.dart';
import '../shared/safety.dart';
import '../today/cards/health_card.dart';
import '../today/cards/weave.dart';
import 'basal.dart';
import 'changes.dart';
import 'cycles_view_model.dart';
import 'insights.dart';
import 'product_chart.dart';

class CyclesPage extends StatelessWidget {
  const CyclesPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => CyclesViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<CyclesViewModel, CyclesState>(
      builder: (context, state) => LcPage(
        tab: true,
        children: [TwoColumns(first: _cycles(context, state), second: _noted(context, state))],
      ),
    ),
  );

  List<Widget> _cycles(BuildContext context, CyclesState s) {
    final c = context.colors;
    String t(String key, [Params params = const {}]) => context.t(key, params);
    // `.statement`: 16 above and 8 below the large line.
    Widget statement(String text, TextStyle style) => Padding(
      padding: const EdgeInsets.only(top: Space.s4, bottom: Space.s2),
      child: Heading(text, style: style, level: 1),
    );
    final confidence = switch (s.confidence) {
      Confidence.steady => t('confidence.steady', {'n': s.counted}),
      Confidence.irregular => t('confidence.irregular'),
      _ when s.counted == 0 => t('confidence.roughNone'),
      _ when s.counted == 1 => t('confidence.roughOne'),
      _ => t('confidence.rough', {'n': s.counted}),
    };
    return [
      const HealthCard(),
      if (s.has) ...[
        statement(t('cycles.usually', {'n': s.usually}), context.type.statement),
        Text(
          [
            if (s.range case final range?) t('cycles.range', {'min': range.min, 'max': range.max}),
            t('cycles.periodLength', {'n': s.periodLength}),
            confidence,
          ].join('\n'),
          style: TextStyle(color: c.muted),
        ),
        const Safety(),
        Semantics(
          header: true,
          label: t('cycles.title'),
          child: const SizedBox(width: double.infinity, height: 1),
        ),
        Weave(cycles: 11, onSelect: (period) => showPeriodSheet(context, period: period)),
      ] else ...[
        statement(t('cycles.title'), context.type.title),
        DefaultTextStyle.merge(
          style: TextStyle(color: c.muted),
          child: Row(
            spacing: Space.s3,
            children: [
              // The motif stays out of discreet mode.
              if (!context.session.prefs.discreet) const Blossom(size: 40),
              Expanded(child: Text(t('cycles.empty'))),
            ],
          ),
        ),
      ],
      const OutlookCard(),
      const Insights(),
      if (s.productChart) const ProductChart(),
    ];
  }

  List<Widget> _noted(BuildContext context, CyclesState s) {
    final lang = context.lang;
    String t(String key, [Params params = const {}]) => context.t(key, params);
    return [
      Section(
        title: t('cycles.patterns'),
        children: [
          if (s.patterns.isEmpty)
            Muted(t('cycles.patternsEmpty'))
          else
            LcList(
              children: [
                for (final p in s.allPatterns ? s.patterns : s.patterns.take(8))
                  LcRow(
                    key: ValueKey(p.symptom),
                    title: symptomName(context, p.symptom.name),
                    sub: p.fromDay == p.toDay
                        ? t('cycles.patternDay', {'from': p.fromDay, 'count': p.inCycles, 'total': p.ofCycles})
                        : t('cycles.patternDays', {'from': p.fromDay, 'to': p.toDay, 'count': p.inCycles, 'total': p.ofCycles}),
                  ),
              ],
            ),
          if (s.patterns.length > 8)
            Links(
              children: [
                LcButton(
                  t(s.allPatterns ? 'action.showLess' : 'action.showAll'),
                  kind: ButtonKind.plain,
                  onTap: context.read<CyclesViewModel>().togglePatterns,
                ),
              ],
            ),
        ],
      ),
      if (s.changes) const Changes(),
      if (s.basal) const Basal(),
      if (s.temps.isNotEmpty) LineChart(name: t('cycles.temp'), points: s.temps, gap: 1),
      if (s.weights.isNotEmpty) LineChart(name: t('cycles.weight'), points: s.weights, gap: 7),
      if (s.leaveTotal > 0)
        Section(
          title: t('cycles.leave'),
          children: [
            Text(t('cycles.leaveYear', {'n': s.leaveTotal})),
            for (final x in s.leave) Muted(t('cycles.leaveMonth', {'month': formatDate('${x.month}-01', lang, DateStyle.month), 'n': x.days})),
          ],
        ),
      Section(
        children: [LcButton(t('doc.make'), wide: true, href: Routes.doctor, onTap: () => context.open(Routes.doctor))],
      ),
      Section(
        children: [
          Links(
            children: [
              if (s.signsOn)
                LcButton(t('signs.open'), kind: ButtonKind.plain, href: Routes.signs, onTap: () => context.open(Routes.signs))
              else
                LcButton(
                  t('signs.entry'),
                  kind: ButtonKind.plain,
                  onTap: () async {
                    if (await showOptInSheet(context) && context.mounted) context.open(Routes.signs);
                  },
                ),
            ],
          ),
        ],
      ),
    ];
  }
}
