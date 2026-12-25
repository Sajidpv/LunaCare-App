/// Port of src/components/CycleHome.tsx. Today while cycling: the ring, the estimate, the
/// period buttons, the cards and the history.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/cycle/estimate.dart';
import '../../../domain/cycle/status.dart';
import '../../../domain/models.dart';
import '../../../domain/next_text.dart';
import '../../../domain/ops.dart';
import '../../../ui/controls.dart';
import '../../../ui/icons.g.dart';
import '../../../ui/layout.dart';
import '../../../ui/local_state.dart';
import '../../../ui/motion.dart';
import '../../../ui/paths.dart';
import '../../../ui/sheet.dart';
import '../../../ui/tokens.dart';
import '../../calendar/chance_view.dart';
import '../../shared/period_save.dart';
import '../../shared/period_sheet.dart';
import '../../shared/safety.dart';
import '../today_view_model.dart';
import 'body_signs.dart';
import 'cycle_ring.dart';
import 'for_you.dart';
import 'health_card.dart';
import 'health_part.dart';
import 'method_today.dart';
import 'notices.dart';
import 'peri_today.dart';
import 'weave.dart';

class CycleHome extends StatelessWidget {
  const CycleHome({super.key, this.extra});

  /// The trackers, under the first cards.
  final Widget? extra;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => CycleHomeViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<CycleHomeViewModel, CycleHomeState>(
      builder: (context, s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: Space.s3),
            child: Reveal(
              child: Panel(
                // The stack's 8 of margin on top of the hero's 12 of gap.
                gap: Space.s3 + Space.s2,
                children: [
                  _HeroInfo(state: s),
                  if (s.status is! NoPeriodsStatus && chanceFor(context.session) != null) const TodayChance(inset: true),
                  _PeriodButtons(state: s),
                ],
              ),
            ),
          ),
          // Warnings stay above everything else.
          if (s.method) const MethodToday(part: HealthPart.urgent),
          const HealthCard(only: HealthPart.urgent),
          if (s.bodySigns) const BodyCard(),
          const Notices(),
          const ForYou(),
          if (s.peri) const PeriToday(),
          if (s.method) const MethodToday(part: HealthPart.rest),
          if (s.hasNext) _Details(state: s),
          const HealthCard(only: HealthPart.rest),
          ?extra,
          Padding(
            padding: const EdgeInsets.only(top: Space.s8),
            child: Heading(context.t('today.history')),
          ),
          const Weave(cycles: 3),
        ],
      ),
    ),
  );
}

/// The ring, the words and the link. All of this block opens the calendar.
class _HeroInfo extends StatelessWidget {
  const _HeroInfo({required this.state});
  final CycleHomeState state;

  @override
  Widget build(BuildContext context) {
    void open() => context.open(Routes.calendar);
    return TestId(
      'hero-info',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: const Key('hero-info'),
          behavior: HitTestBehavior.opaque,
          // The link below says where this goes.
          excludeFromSemantics: true,
          onTap: open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s3,
            children: [
              const CycleRing(),
              _Statement(state: state),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Pressable(
                  href: Routes.calendar,
                  onTap: open,
                  radius: Radii.cell,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: Space.tap),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            context.t('chance.open'),
                            style: TextStyle(
                              color: context.colors.primary,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                              decorationColor: context.colors.primary,
                            ),
                          ),
                        ),
                        LcIcon(LcIcons.chevronRight, size: 18, color: context.colors.primary),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One likely day as the heading, and one short line. Everything else has its own card.
class _Statement extends StatelessWidget {
  const _Statement({required this.state});
  final CycleHomeState state;

  (String, String) _words(BuildContext context) {
    final t = context.t;
    final next = state.next;
    final words = next == null ? null : nextWords((center: next.center, from: next.from, to: next.to), context.lang);
    final around = words == null ? '' : '${t('next.around', words)}.';
    return switch (state.status) {
      UpcomingStatus() => (t('next.around', words!), t('next.could', words)),
      DueStatus() => (t('status.due'), t('next.could', words!)),
      BleedingStatus(:final day) => (t(state.methodBleed ? 'contra.bleedDay' : 'status.bleeding', {'day': day, 'n': day}), around),
      BreakStatus() => (t('contra.break'), ''),
      NoDatesStatus() => (t('contra.noDates'), ''),
      ConfirmEndStatus() => (t('status.confirmEnd'), around),
      LapsedStatus(:final days) => (t('status.lapsed', {'days': days}), ''),
      LateStatus(:final days, :final rough) => (
        days == 1 ? t('status.lateOne') : t('status.late', {'days': days}),
        [t(state.firstStage ? 'status.lateFirst' : 'status.lateCycling'), if (rough) t('status.stillRough')].join(' '),
      ),
      NoPeriodsStatus() || PregnantStatus() => (t('status.none'), ''),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (title, line) = _words(context);
    final heading = Padding(
      padding: const EdgeInsets.only(bottom: Space.s2),
      child: Semantics(header: true, headingLevel: 1, child: _Balanced(title, style: context.type.heroStatement)),
    );
    final blossom = context.session.prefs.discreet
        ? null
        : const Padding(
            padding: EdgeInsets.only(top: Space.s4),
            child: Blossom(size: 44),
          );
    // Large text: the blossom goes under the words rather than squeezing them.
    final narrowest = MediaQuery.textScalerOf(context).scale(144);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (blossom == null)
            heading
          else
            LayoutBuilder(
              builder: (context, box) => box.maxWidth >= narrowest + Space.s3 + 44
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Space.s3,
                      children: [
                        Expanded(child: heading),
                        blossom,
                      ],
                    )
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: Space.s3, children: [heading, blossom]),
            ),
          if (line.isNotEmpty) Muted(line),
          if (state.showSafety) const Safety(),
        ],
      ),
    );
  }
}

/// `text-wrap: balance`: the narrowest width that needs no more lines than the full one.
class _Balanced extends StatelessWidget {
  const _Balanced(this.text, {required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      );
      int lines(double width) => (painter..layout(maxWidth: width)).computeLineMetrics().length;
      final wanted = lines(box.maxWidth);
      var low = 0.0, high = box.maxWidth;
      if (wanted > 1) {
        // A word wider than the box must not be broken to balance the rest.
        low = painter.minIntrinsicWidth.clamp(0, high);
        while (high - low > 1) {
          final mid = (low + high) / 2;
          lines(mid) > wanted ? low = mid : high = mid;
        }
      }
      painter.dispose();
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(
          width: high,
          child: Text(text, style: style),
        ),
      );
    },
  );
}

class _PeriodButtons extends StatelessWidget {
  const _PeriodButtons({required this.state});
  final CycleHomeState state;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<CycleHomeViewModel>();
    final status = state.status;
    final today = state.today;
    final open = state.open;

    void started() {
      final message = context.t('today.started', {'date': formatDate(today, context.lang)});
      unawaited(savePeriod(context, vm.startedToday(), message));
    }

    void endToday(Period period) => unawaited(context.run(vm.endOps(period, today), context.t('today.ended', {'date': formatDate(today, context.lang)})));
    void still(Period period) => unawaited(context.run(vm.stillOps(period), context.t('today.noted')));

    LcButton primary(String key, VoidCallback onTap) => LcButton(context.t(key), kind: ButtonKind.primary, wide: true, onTap: onTap);
    LcButton stillButton(Period period) => LcButton(context.t('today.stillBleeding'), wide: true, onTap: () => still(period));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s2,
      children: [
        ...switch (status) {
          BleedingStatus(:final period) when period.end == today => [
            TestId('ended-today', key: const Key('ended-today'), child: Text(context.t('today.endsToday'))),
            stillButton(period),
          ],
          BleedingStatus(:final period) when period.end != null => [primary('today.endedToday', () => endToday(period))],
          BleedingStatus(:final period) => [primary('today.endedToday', () => endToday(period)), stillButton(period)],
          ConfirmEndStatus(:final period) => [primary('today.endedOn', () => _showEndSheet(context, vm, period)), stillButton(period)],
          _ => [primary('today.startedToday', started)],
        },
        if (open != null)
          LcButton(
            context.t('today.changeDates'),
            kind: ButtonKind.plain,
            onTap: () => showPeriodSheet(context, period: open),
          )
        else
          LcButton(context.t('today.otherDay'), kind: ButtonKind.plain, onTap: () => showPeriodSheet(context)),
      ],
    );
  }
}

/// "Yes, it ended on…": the day a period that was left open ended.
Future<void> _showEndSheet(BuildContext context, CycleHomeViewModel vm, Period period) => showLcSheet<void>(
  context,
  title: context.t('today.endedOn'),
  body: (_) => _EndForm(period: period, last: vm.lastEndDay(period), ops: (date) => vm.endOps(period, date)),
);

class _EndForm extends StatefulWidget {
  const _EndForm({required this.period, required this.last, required this.ops});
  final Period period;
  final ISODate last;
  final List<Op> Function(ISODate date) ops;

  @override
  State<_EndForm> createState() => _EndFormState();
}

class _EndFormState extends LocalState<_EndForm> {
  late final _date = local<ISODate>('');

  @override
  Widget view(BuildContext context) {
    final date = _date.value;
    final good = date.isNotEmpty && date.compareTo(widget.period.start) >= 0 && date.compareTo(widget.last) <= 0;
    return FormColumn(
      children: [
        DateField(label: context.t('period.end'), value: date, min: widget.period.start, max: widget.last, onChanged: (v) => _date.value = v),
        ActionRow(
          children: [
            LcButton(context.t('action.cancel'), onTap: () => Navigator.pop(context)),
            LcButton(
              context.t('action.save'),
              kind: ButtonKind.primary,
              onTap: good
                  ? () {
                      unawaited(context.run(widget.ops(date), context.t('today.ended', {'date': formatDate(date, context.lang)})));
                      Navigator.pop(context);
                    }
                  : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// Closed until asked for: usual length, days left and how sure the estimate is.
class _Details extends StatefulWidget {
  const _Details({required this.state});
  final CycleHomeState state;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends LocalState<_Details> {
  late final _open = local(false);

  @override
  Widget view(BuildContext context) {
    final s = widget.state;
    final t = context.t;
    final next = s.next!;
    final days = diffDays(next.center, s.today);
    final confidence = switch (s.confidence) {
      Confidence.steady => t('confidence.steady', {'n': s.cycles}),
      Confidence.irregular => t('confidence.irregular'),
      _ when s.cycles == 0 => t('confidence.roughNone'),
      _ when s.cycles == 1 => t('confidence.roughOne'),
      _ => t('confidence.rough', {'n': s.cycles}),
    };
    final words = nextWords((center: next.center, from: next.from, to: next.to), context.lang);
    return TestId(
      'estimate-details',
      key: const Key('estimate-details'),
      child: Section(
        index: 2,
        panel: true,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                expanded: _open.value,
                child: Pressable(
                  onTap: () => _open.value = !_open.value,
                  shrink: false,
                  radius: Radii.cell,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: Space.tap),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      heightFactor: 1,
                      child: Text(t('track.details'), style: context.type.label),
                    ),
                  ),
                ),
              ),
              Expand(
                open: _open.value,
                child: Padding(
                  padding: const EdgeInsets.only(top: Space.s3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.s3,
                    children: [
                      if (s.status is DueStatus) Text('${t('next.around', words)}.'),
                      Text(t('next.lasts', {'n': s.periodDays})),
                      if (s.status is UpcomingStatus) Text(days > 1 ? t('status.inDays', {'days': days}) : t('status.tomorrow')),
                      Text(confidence),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
