/// Records signs and shows them back. It never combines them into a verdict.
/// Port of src/app/signs/page.tsx.
library;

import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/context_actions.dart';
import '../../app/navigation.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/bodysigns.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';
import '../shared/line_chart.dart';
import '../shared/opt_in_sheet.dart';
import 'delete_signs.dart';
import 'signs_view_model.dart';
import 'week_sheet.dart';

class SignsPage extends StatelessWidget {
  const SignsPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => SignsViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<SignsViewModel, SignsState>(builder: _page),
  );

  Widget _page(BuildContext context, SignsState state) {
    LcPage page(List<Widget> children) => LcPage(title: context.t('signs.title'), parent: Routes.cycles, children: children);
    final content = state.content;

    // The gate is here, so a direct link shows no more than the menu does.
    if (content.mode == BodyMode.off) {
      return page([
        Text(context.t('signs.offIntro')),
        Section(
          children: [
            Links(children: [LcButton(context.t('signs.entry'), onTap: () => showOptInSheet(context))]),
          ],
        ),
      ]);
    }
    if (content.mode == BodyMode.pregnant) {
      return page([
        Panel(children: [Text(context.t('signs.pregnant'))]),
      ]);
    }

    final teen = content.mode == BodyMode.teen;
    final weeks = state.weeks;
    List<({ISODate date, num value})> points(num? Function(BodyWeek w) read) => [
      for (final w in weeks)
        if (read(w) case final value?) (date: w.start, value: value),
    ];

    void turnOff() {
      final profile = context.read<SessionCubit>().session!.profile;
      context.run([Put(profile.copyWith(bodySigns: () => profile.bodySigns!.copyWith(enabled: false)))], context.t('signs.turnedOff'));
    }

    return page([
      Muted(context.t('signs.condition')),
      Section(children: [Text(context.t(teen ? 'signs.teenIntro' : 'signs.keeps'))]),
      TwoColumns(
        first: [
          Section(
            panel: true,
            index: 0,
            title: context.t('signs.checkIn'),
            children: [
              Muted(context.t('signs.checkInHint')),
              LcButton(
                context.t(weeks.last.checkIn != null ? 'signs.checkInEdit' : 'signs.checkInStart'),
                kind: ButtonKind.primary,
                wide: true,
                onTap: () => showWeekSheet(context),
              ),
            ],
          ),
          _Grid(state: state),
          if (content.weight) LineChart(name: context.t('signs.weight'), points: points((w) => w.weightKg), gap: 7),
          if (content.waist) LineChart(name: context.t('signs.waist'), points: points((w) => w.checkIn?.waistCm), gap: 7),
        ],
        second: [
          _CycleCard(facts: state.facts!, teen: teen),
          Section(
            children: [
              Links(
                children: [
                  for (final (route, key) in const [(Routes.food, 'signs.food'), (Routes.movement, 'signs.movement'), (Routes.kit, 'nav.medicines')])
                    LcButton(context.t(key), href: route, onTap: () => context.open(route)),
                ],
              ),
            ],
          ),
          _SeeDoctor(teen: teen),
          Section(children: [if (!teen) Text(context.t('signs.noBest')), Muted(context.t('signs.other'))]),
          Section(
            children: [
              Links(
                children: [
                  LcButton(context.t('action.edit'), kind: ButtonKind.plain, onTap: () => showOptInSheet(context)),
                  LcButton(context.t('signs.turnOff'), kind: ButtonKind.plain, onTap: turnOff),
                  LcButton(context.t('signs.delete'), kind: ButtonKind.plain, onTap: () => showDeleteSigns(context)),
                ],
              ),
            ],
          ),
        ],
      ),
    ]);
  }
}

/// A cell of the 12 weeks: how much of the bar is filled, and the words for it.
typedef _Cell = ({double share, String text});

/// The last 12 weeks, as bars or as one small table a week.
class _Grid extends StatelessWidget {
  const _Grid({required this.state});
  final SignsState state;

  @override
  Widget build(BuildContext context) {
    final weeks = state.weeks;
    final content = state.content;
    _Cell? level(int? v, String key) => v == null ? null : (share: v / 2, text: context.t('signs.$key$v'));
    _Cell? number(num? v, num full) => v == null ? null : (share: min(1.0, v / full), text: '$v');
    // Bars are scaled to her own largest week, never to a target.
    final most = weeks.fold(1, (most, w) => max(most, w.movement ?? 0));
    final rows = <({String label, List<_Cell?> cells})>[
      for (final s in content.signs) (label: 'signs.${wireOf(s)}', cells: [for (final w in weeks) level(w.checkIn?.signs[s], 'level')]),
      (label: 'signs.row.sleepy', cells: [for (final w in weeks) level(w.checkIn?.sleepy, 'sleepy')]),
      (label: 'signs.row.movement', cells: [for (final w in weeks) number(w.movement, most)]),
      if (content.meals) (label: 'signs.row.strength', cells: [for (final w in weeks) number(w.checkIn?.strengthDays, 7)]),
      (label: 'signs.row.sleep', cells: [for (final w in weeks) number(w.sleepH, 12)]),
      (label: 'signs.row.mood', cells: [for (final w in weeks) number(w.moodDays == 0 ? null : w.moodDays, 7)]),
    ];
    String habits(BodyWeek w) => [for (final m in w.checkIn?.meals ?? const <MealHabit>[]) context.t('signs.meal.${wireOf(m)}')].join(', ');
    String short(ISODate d) => formatDate(d, context.lang, DateStyle.dayMon);

    return Section(
      index: 1,
      children: [
        // `.headRow` wraps: large text puts the button under the title.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.s2,
            runSpacing: Space.s2,
            children: [
              Heading(context.t('signs.last12')),
              LcButton(context.t(state.table ? 'cycles.chart' : 'cycles.table'), kind: ButtonKind.plain, onTap: context.read<SignsViewModel>().toggleTable),
            ],
          ),
        ),
        if (state.table)
          ..._tables(context, rows, habits, short)
        else ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s3,
            children: [
              for (final r in rows)
                _SignRow(
                  label: context.t(r.label),
                  said: [
                    context.t(r.label),
                    for (final (i, c) in r.cells.indexed) '${short(weeks[i].start)}: ${c?.text ?? context.t('signs.blank')}',
                  ].join('. '),
                  shares: [for (final c in r.cells) c?.share],
                ),
            ],
          ),
          Muted('${short(weeks.first.start)} – ${short(weeks.last.start)}', small: true),
        ],
      ],
    );
  }

  List<Widget> _tables(
    BuildContext context,
    List<({String label, List<_Cell?> cells})> rows,
    String Function(BodyWeek w) habits,
    String Function(ISODate d) short,
  ) {
    final weeks = state.weeks;
    final newest = [
      for (var i = weeks.length - 1; i >= 0; i--)
        if (rows.any((r) => r.cells[i] != null) || habits(weeks[i]).isNotEmpty) i,
    ];
    final line = BorderSide(color: context.colors.line);
    Widget cell(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(0, Space.s2, Space.s2, Space.s2),
      child: Text(text, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
    );
    TableRow row(String head, String value) => TableRow(
      decoration: BoxDecoration(border: Border(bottom: line)),
      children: [cell(head), cell(value)],
    );
    return [
      if (newest.isEmpty) Muted(context.t('signs.blank')),
      for (final i in newest)
        Column(
          key: ValueKey(weeks[i].start),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Heading(context.t('signs.weekOf', {'date': short(weeks[i].start)})),
            Table(
              children: [
                for (final r in rows)
                  if (r.cells[i] case final c?) row(context.t(r.label), c.text),
                if (state.content.meals && habits(weeks[i]).isNotEmpty) row(context.t('signs.row.meals'), habits(weeks[i])),
              ],
            ),
          ],
        ),
    ];
  }
}

/// A label over twelve small bars, one a week.
class _SignRow extends StatelessWidget {
  const _SignRow({required this.label, required this.said, required this.shares});
  final String label;
  final String said;
  final List<double?> shares;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      image: true,
      label: said,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s1,
          children: [
            Text(label, style: context.type.small),
            RepaintBoundary(
              child: DrawIn(
                builder: (_, t) => Row(
                  spacing: 3,
                  children: [
                    for (final share in shares)
                      Expanded(
                        child: Container(
                          height: 24,
                          clipBehavior: Clip.antiAlias,
                          foregroundDecoration: BoxDecoration(
                            border: Border.all(color: c.line),
                            borderRadius: const BorderRadius.all(Radii.pill),
                          ),
                          decoration: const BoxDecoration(borderRadius: BorderRadius.all(Radii.pill)),
                          alignment: Alignment.bottomCenter,
                          child: share == null
                              ? null
                              : FractionallySizedBox(
                                  widthFactor: 1,
                                  heightFactor: share * t,
                                  child: ColoredBox(color: c.ink),
                                ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CycleCard extends StatelessWidget {
  const _CycleCard({required this.facts, required this.teen});
  final CycleFacts facts;
  final bool teen;

  @override
  Widget build(BuildContext context) {
    final lines = [
      if (!teen && !facts.hormonal) ...[
        context.t('signs.cycleCount', {'n': facts.cycles}),
        if (facts.longest case final longest?) ...[
          context.t('signs.longest', {'n': longest}),
          context.t('signs.under21', {'n': facts.under21}),
          context.t('signs.over35', {'n': facts.over35}),
        ],
      ],
      if (facts.sinceLast case final days?) context.t('signs.sinceLast', {'n': days}),
    ];
    return Section(
      index: 2,
      title: context.t('signs.cycles'),
      children: [
        if (!teen && facts.hormonal) Text(context.t('signs.hormonal')),
        if (lines.isNotEmpty) LcList(children: [for (final line in lines) LcRow(title: line)]),
        Muted(
          context.t(
            teen
                ? 'signs.teenCycle'
                : facts.fullYear
                ? 'signs.ruleYear'
                : 'signs.rule',
          ),
          small: true,
        ),
      ],
    );
  }
}

class _SeeDoctor extends StatelessWidget {
  const _SeeDoctor({required this.teen});
  final bool teen;

  @override
  Widget build(BuildContext context) {
    Widget point(String text, {bool strong = false}) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ExcludeSemantics(
          child: SizedBox(width: 40, child: Text('•', textAlign: TextAlign.center)),
        ),
        Expanded(child: Text(text, style: strong ? context.type.strong : null)),
      ],
    );
    return Section(
      index: 3,
      title: context.t('signs.doctorTitle'),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var n = 1; n <= 4; n++) point(context.t('signs.doctor$n')),
            point(context.t('signs.doctorSoon'), strong: true),
            if (teen) point(context.t('signs.doctorTeen')),
          ],
        ),
        Text(context.t('signs.helpline')),
        Links(
          children: [LcButton(context.t('signs.call14416'), href: 'tel:14416', onTap: () => Device.instance.openLink(Uri.parse('tel:14416')))],
        ),
      ],
    );
  }
}
