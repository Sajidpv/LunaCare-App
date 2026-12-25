/// Port of src/app/calendar/page.tsx.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/page.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/cycle/chance.dart';
import '../../domain/models.dart';
import '../../domain/next_text.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import '../shared/period_sheet.dart';
import '../shared/safety.dart';
import 'calendar_view_model.dart';
import 'chance_view.dart';
import 'day_actions.dart';
import 'family_check.dart';
import 'month_grid.dart';
import 'plan_sheet.dart';
import 'share_dates.dart';
import 'timeline.dart';

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => CalendarViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<CalendarViewModel, CalendarState>(
      builder: (context, state) => LcPage(
        tab: true,
        children: [TwoColumns(first: _month(context, state), second: _details(context, state))],
      ),
    ),
  );

  List<Widget> _month(BuildContext context, CalendarState s) {
    final vm = context.read<CalendarViewModel>();
    final chance = s.chance;
    return [
      Padding(
        padding: const EdgeInsets.only(top: Space.s2),
        child: Row(
          children: [
            LcButton.icon(LcIcons.chevronLeft, label: context.t('calendar.prev'), onTap: () => vm.month(-1)),
            Expanded(
              child: Semantics(
                header: true,
                headingLevel: 1,
                liveRegion: true,
                child: Text(formatDate(s.month, context.lang, DateStyle.monthYear), textAlign: TextAlign.center, style: context.type.title),
              ),
            ),
            LcButton.icon(LcIcons.chevronRight, label: context.t('calendar.next'), onTap: () => vm.month(1)),
          ],
        ),
      ),
      Panel(
        padding: const EdgeInsets.symmetric(vertical: Space.s2, horizontal: Space.s1),
        children: [RepaintBoundary(child: MonthGrid(state: s))],
      ),
      CalendarKey(state: s),
      if (chance is ChanceShown) ...chanceNotes(context, chance),
      if (chance is ChanceHidden) NoLevel(reason: chance.reason),
      if (s.window != null) const Safety(),
      if (s.window case final window?) Section(children: [ShareDates(window: window)]),
    ];
  }

  List<Widget> _details(BuildContext context, CalendarState s) {
    final day = s.day;
    return [
      TestId(
        'day-details',
        child: Section(
          index: 0,
          title: formatDate(s.selected, context.lang, DateStyle.weekdayDayMonth),
          children: [
            for (final w in day.about)
              if (w.key != 'calendar.today' && w.key != 'calendar.notes') Text(context.t(w.key, w.params)),
            if (s.range case final range?) Muted(context.t('clash.range', nextWords(range, context.lang))),
            if (day.level != null) TestId('chance-caution', child: Muted(context.t('chance.caution'), small: true)),
            DayActions(key: ValueKey(s.selected), date: s.selected, inPeriod: s.editable),
            if (s.selected.compareTo(s.today) <= 0) Timeline(date: s.selected),
          ],
        ),
      ),
      if (!s.pregnant)
        TestId(
          'past-periods',
          child: Section(
            index: 1,
            panel: true,
            title: context.t('calendar.past'),
            children: [
              if (!s.anyPeriod) Muted(context.t('calendar.pastEmpty')),
              if (s.anyPeriod) LcList(children: [for (final p in s.past) _PastRow(p, key: ValueKey(p.id))]),
              LcButton(context.t('calendar.pastAdd'), wide: true, onTap: () => showPeriodSheet(context)),
            ],
          ),
        ),
      Plans(index: 2, plans: s.plans, pregnant: s.pregnant),
      const FamilyCheck(),
    ];
  }
}

class _PastRow extends StatelessWidget {
  const _PastRow(this.period, {super.key});
  final Period period;

  @override
  Widget build(BuildContext context) {
    final Period(:start, :end) = period;
    return Pressable(
      onTap: () => showPeriodSheet(context, period: period),
      shrink: false,
      radius: Radii.cell,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.tap),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: Space.s3,
            children: [
              Expanded(
                child: TitleSub(
                  title: end != null ? formatRange(start, end, context.lang) : formatDate(start, context.lang),
                  sub: end != null ? context.t('calendar.pastDays', {'n': diffDays(end, start) + 1}) : context.t('calendar.pastOpen'),
                ),
              ),
              Text(context.t('action.edit')),
            ],
          ),
        ),
      ),
    );
  }
}
