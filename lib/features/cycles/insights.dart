/// Charts of what was logged: one series each, a one-line reading, a table and an empty
/// state. They count and average; they never relate one thing to another.
/// Port of src/components/Insights.tsx.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/insights.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';
import '../shared/names.dart';
import 'charts.dart';
import 'insights_view_model.dart';

typedef _Row = ({String label, num? value, num? open, String text});

_Row _row(String label, num? value, String text, {num? open}) => (label: label, value: value, open: open, text: text);

bool _has(List<_Row> rows) => rows.any((r) => (r.value ?? 0) != 0 || (r.open ?? 0) != 0);

class Insights extends StatelessWidget {
  const Insights({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => InsightsViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<InsightsViewModel, InsightsState>(builder: _view),
  );

  static Widget _view(BuildContext context, InsightsState s) {
    String t(String key, [Params params = const {}]) => context.t(key, params);
    final lang = context.lang;
    String short(ISODate d) => formatDate(d, lang, DateStyle.dayMon);

    List<_Row> lengthRows(List<Length> list) => [
      for (final x in list) _row(short(x.date), x.value, t('insight.days', {'n': x.value})),
    ];
    num? meanOf(List<Length> list) => average([for (final x in list) x.value]);

    List<_Row> dayRows(List<CycleDay> days, {required bool pain}) => [
      for (final d in days)
        _row(
          t('insight.day', {'n': d.day}),
          d.value,
          d.value == null ? t('insight.blank') : t(pain ? 'insight.painValue' : 'insight.flowValue', {'value': d.value!, 'n': d.count}),
        ),
    ];
    _Row peak(List<_Row> rows) => rows.reduce((a, b) => (b.value ?? 0) > (a.value ?? 0) ? b : a);
    final pain = dayRows(s.pain, pain: true);
    final flow = dayRows(s.flow, pain: false);

    List<_Row> counted(String Function(String id) label, List<Count> list) => [
      for (final x in list) _row(label(x.id), x.value, t('insight.days', {'n': x.value})),
    ];
    final moods = counted((id) => t('mood.$id'), s.moods);
    final symptoms = counted((id) => symptomName(context, id), s.symptoms);
    final energies = counted((id) => t('energy.$id'), s.energies);
    String? most(List<_Row> rows) => rows.isEmpty ? null : t('insight.most', {'name': rows.first.label, 'n': rows.first.value!});

    final slept = [for (final n in s.nights) ?n.value];
    final taken = s.habits.fold(0, (a, d) => a + d.taken);
    final skipped = s.habits.fold(0, (a, d) => a + d.skipped);
    final listed = s.habits.fold(0, (a, d) => a + d.list);

    final signRows = [
      for (final x in s.signs ?? const <({SignId sign, int weeks})>[]) _row(t('signs.${wireOf(x.sign)}'), x.weeks, t('insight.weeks', {'n': x.weeks})),
    ];
    final minutes = [
      for (final w in s.minutes) _row(short(w.start), w.minutes, t('insight.minutes', {'n': w.minutes ?? 0})),
    ];

    final week = s.week;
    final tiles = <(String, String)>[
      if (!s.pregnant && s.cycle.isNotEmpty) (t('insight.avgCycle'), t('insight.days', {'n': meanOf(s.cycle)!})),
      if (!s.pregnant && s.period.isNotEmpty) (t('insight.avgPeriod'), t('insight.days', {'n': meanOf(s.period)!})),
      if (week != null) (t('insight.week'), '$week'),
      (t('insight.noted'), '${s.noted}/30'),
    ];

    return TestId(
      'insights',
      key: const Key('insights'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Section(title: t('insight.title'), children: [_Tiles(tiles)]),
          if (week != null)
            _Frame(
              id: 'pregnancy',
              title: t('insight.pregnancy'),
              reading: t('insight.pregReading', {'week': week, 'left': week < 40 ? 40 - week : 0}),
              empty: '',
              children: [_Progress(week: week, label: t('insight.pregnancy'))],
            ),
          if (!s.pregnant) ...[
            _Columns(
              id: 'cycle',
              title: t('insight.cycle'),
              rows: lengthRows(s.cycle),
              mean: meanOf(s.cycle),
              reading: s.cycle.isEmpty ? null : t('insight.cycleReading', {'n': meanOf(s.cycle)!, 'count': s.cycle.length}),
              empty: t('insight.cycleEmpty'),
            ),
            _Columns(
              id: 'period',
              title: t('insight.period'),
              rows: lengthRows(s.period),
              mean: meanOf(s.period),
              reading: s.period.isEmpty ? null : t('insight.periodReading', {'n': meanOf(s.period)!, 'count': s.period.length}),
              empty: t('insight.periodEmpty'),
            ),
            _Columns(
              id: 'pain',
              title: t('insight.pain'),
              rows: pain,
              max: 3,
              reading: _has(pain)
                  ? t('insight.painReading', {'day': peak(pain).label})
                  : pain.any((r) => r.value == 0)
                  ? t('insight.noPain')
                  : null,
              empty: t('insight.painEmpty'),
            ),
            _Columns(
              id: 'flow',
              title: t('insight.flow'),
              rows: flow,
              max: 4,
              reading: _has(flow) ? t('insight.flowReading', {'day': peak(flow).label}) : null,
              empty: t('insight.flowEmpty'),
            ),
          ],
          _Ranked(id: 'moods', title: t('insight.moods'), rows: moods, reading: most(moods), empty: t('insight.moodEmpty')),
          _Ranked(id: 'symptoms', more: 8, title: t('insight.symptoms'), rows: symptoms, reading: most(symptoms), empty: t('insight.symptomEmpty')),
          _Ranked(id: 'energy', title: t('insight.energy'), rows: energies, reading: most(energies), empty: t('insight.energyEmpty')),
          _Columns(
            id: 'sleep',
            title: t('insight.sleep'),
            mean: average(slept),
            rows: [
              for (final n in s.nights) _row(short(n.date), n.value, n.value == null ? t('insight.blank') : t('insight.hours', {'n': n.value!})),
            ],
            reading: slept.isEmpty ? null : t('insight.sleepReading', {'n': average(slept)!, 'count': slept.length}),
            empty: t('insight.sleepEmpty'),
          ),
          _Columns(
            id: 'medicines',
            title: t('insight.medicines'),
            rows: [
              for (final d in s.habits) _row(short(d.date), d.taken, t('insight.doseValue', {'taken': d.taken, 'skipped': d.skipped}), open: d.skipped),
            ],
            reading: taken + skipped == 0 ? null : t('insight.doseReading', {'taken': taken, 'skipped': skipped}),
            empty: t('insight.doseEmpty'),
          ),
          _Columns(
            id: 'list',
            title: t('insight.list'),
            rows: [for (final d in s.habits) _row(short(d.date), d.list, '${d.list}')],
            reading: listed == 0 ? null : t('insight.listReading', {'n': listed}),
            empty: t('insight.listEmpty'),
          ),
          if (s.signs != null) ...[
            _Ranked(
              id: 'signs',
              title: t('insight.signs'),
              rows: signRows,
              reading: _has(signRows) ? t('insight.signsReading', {'name': signRows.first.label, 'n': signRows.first.value!}) : null,
              empty: t('insight.signsEmpty'),
            ),
            _Columns(
              id: 'activity',
              title: t('insight.activity'),
              rows: minutes,
              reading: _has(minutes) ? t('insight.activityReading', {'n': minutes.last.value ?? 0}) : null,
              empty: t('insight.activityEmpty'),
            ),
          ],
          Text(t('insight.note'), style: context.type.small.copyWith(color: context.colors.muted)),
        ],
      ),
    );
  }
}

/// A card with a chart: its title, then the reading and the chart, or why there is none.
class _Frame extends StatelessWidget {
  const _Frame({required this.id, required this.title, required this.reading, required this.empty, required this.children});
  final String id;
  final String title;

  /// Absent when there is nothing to draw.
  final String? reading;
  final String empty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Section(key: Key('chart-$id'), panel: true, title: title, children: reading == null ? [Muted(empty)] : [Text(reading!), ...children]);
}

class _Columns extends StatelessWidget {
  const _Columns({required this.id, required this.title, required this.rows, required this.reading, required this.empty, this.mean, this.max});
  final String id;
  final String title;
  final List<_Row> rows;
  final String? reading;
  final String empty;
  final num? mean;
  final num? max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = max ?? rows.fold<num>(1, (a, r) => (r.value ?? 0) + (r.open ?? 0) > a ? (r.value ?? 0) + (r.open ?? 0) : a);
    return _Frame(
      id: id,
      title: title,
      reading: reading,
      empty: empty,
      children: [
        ColumnsChart(
          label: '$title. ${reading ?? ''}',
          tips: [for (final r in rows) '${r.label}: ${r.text}'],
          painter: (drawn) => BarsPainter(
            values: [for (final r in rows) r.value],
            open: [for (final r in rows) r.open],
            top: top,
            mean: mean,
            fill: c.primary,
            ground: c.control,
            ink: c.ink,
            drawn: drawn,
          ),
        ),
        ChartEnds(rows.firstOrNull?.label ?? '', rows.lastOrNull?.label ?? ''),
        TableDetails(caption: title, rows: [for (final r in rows) (r.label, r.text)]),
      ],
    );
  }
}

/// Longest bar first; the number is written beside each.
class _Ranked extends StatefulWidget {
  const _Ranked({required this.id, required this.title, required this.rows, required this.reading, required this.empty, this.more});
  final String id;
  final String title;
  final List<_Row> rows;
  final String? reading;
  final String empty;

  /// How many are shown before "Show all". Null: six, and no button.
  final int? more;

  @override
  State<_Ranked> createState() => _RankedState();
}

class _RankedState extends LocalState<_Ranked> {
  late final _all = local(false);

  @override
  Widget view(BuildContext context) {
    final rows = widget.rows;
    final first = widget.more ?? 6;
    final all = _all.value;
    final top = rows.fold<num>(1, (a, r) => (r.value ?? 0) > a ? r.value! : a);
    return _Frame(
      id: widget.id,
      title: widget.title,
      reading: widget.reading,
      empty: widget.empty,
      children: [
        for (final r in all ? rows : rows.take(first)) _RankRow(label: r.label, value: r.value ?? 0, share: (r.value ?? 0) / top),
        if (widget.more != null && rows.length > first)
          Links(
            children: [LcButton(context.t(all ? 'action.showLess' : 'action.showAll'), kind: ButtonKind.plain, onTap: () => _all.value = !all)],
          ),
        TableDetails(caption: widget.title, rows: [for (final r in rows) (r.label, r.text)]),
      ],
    );
  }
}

/// `.rankRow`: up to 9rem of name, the bar, and 2.5rem for the number.
class _RankRow extends StatelessWidget {
  const _RankRow({required this.label, required this.value, required this.share});
  final String label;
  final num value;
  final double share;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return MergeSemantics(
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontSize: 14, fontFeatures: [FontFeature.tabularFigures()]),
        child: LayoutBuilder(
          builder: (context, box) {
            final number = 40 * scale;
            // The name gives way first, and leaves the bar something on a narrow screen.
            final name = (box.maxWidth - number - 2 * Space.s2 - 48).clamp(0.0, 144 * scale);
            return Row(
              spacing: Space.s2,
              children: [
                SizedBox(width: name, child: Text(label)),
                Expanded(
                  child: ExcludeSemantics(
                    child: DrawIn(
                      builder: (context, t) => FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: share * t,
                        child: Container(
                          height: 12,
                          decoration: BoxDecoration(
                            color: context.colors.primary,
                            borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: number,
                  child: Text('$value', textAlign: TextAlign.end),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// `.tiles`: two to a row, the figure over its name.
class _Tiles extends StatelessWidget {
  const _Tiles(this.tiles);
  final List<(String, String)> tiles;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget tile((String, String) x) => MergeSemantics(
      child: Semantics(
        label: '${x.$1}, ${x.$2}',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.all(Space.s3),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.line),
            borderRadius: const BorderRadius.all(Radii.control),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(x.$2, style: context.type.headFigure(24).copyWith(height: context.type.body.height)),
              Text(x.$1, style: context.type.sub.copyWith(color: c.muted)),
            ],
          ),
        ),
      ),
    );
    return Column(
      spacing: Space.s2,
      children: [
        for (var i = 0; i < tiles.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s2,
              children: [
                Expanded(child: tile(tiles[i])),
                Expanded(child: i + 1 < tiles.length ? tile(tiles[i + 1]) : const SizedBox.shrink()),
              ],
            ),
          ),
      ],
    );
  }
}

/// `.progress`: forty weeks, the ones gone by filled in.
class _Progress extends StatelessWidget {
  const _Progress({required this.week, required this.label});
  final int week;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // 12 above (the card's gap) and 24 below, as in the web app.
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s6),
      child: Semantics(
        container: true,
        image: true,
        label: label,
        child: Row(
          spacing: 2,
          children: [
            for (var i = 0; i < 40; i++)
              Expanded(
                child: Container(
                  height: 24,
                  decoration: BoxDecoration(
                    color: i < week ? c.primary : null,
                    border: Border.all(color: i < week ? c.primary : c.control),
                    borderRadius: const BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
