/// "Next cycle" and "Estimated ovulation", by the same rules as the calendar's estimates.
/// Port of src/components/Outlook.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/cycle/chance.dart';
import '../../domain/cycle/common.dart';
import '../../domain/cycle/estimate.dart';
import '../../domain/cycle/status.dart';
import '../../domain/models.dart';
import '../../domain/next_text.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import 'chance_view.dart';

class OutlookCard extends StatelessWidget {
  const OutlookCard({super.key});

  List<Widget> _next(BuildContext context, AppSession s) {
    final AppSession(:profile, :today) = s;
    final mine = s.periods.toList();
    List<Widget> one(String key) => [Text(context.t(key))];
    if (profile.stage == Stage.pregnant) return one('outlook.pregnant');
    if (periodsSinceRestart(mine, profile).isEmpty) return one('outlook.noData');
    final est = estimate(mine, profile);
    if (est.noDates) return one('contra.noDates');
    final window = forecast(est, today)?.windows.firstOrNull;
    if (window == null) return one('outlook.lapsed');
    final state = status(mine, profile, today);
    if (state is LateStatus) return one('outlook.late');
    final days = diffDays(window.center, today);
    final words = nextWords((center: window.center, from: window.from, to: window.to), context.lang);
    return [
      Text(context.t('next.around', words), style: context.type.strong),
      Text('${context.t('next.could', words)} ${context.t('next.lasts', {'n': est.p})}'),
      Text(
        state is DueStatus || days <= 0
            ? context.t('outlook.anyDay')
            : days == 1
            ? context.t('status.tomorrow')
            : context.t('status.inDays', {'days': days}),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final daily = chanceFor(session);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TestId(
          'next-cycle',
          child: Section(panel: true, title: context.t('outlook.next'), children: _next(context, session)),
        ),
        if (daily != null)
          TestId(
            'ovulation',
            child: Section(
              panel: true,
              title: context.t(daily is ChanceShown && daily.cycleOnly ? 'contra.cycleTitle' : 'outlook.ovulation'),
              children: switch (daily) {
                ChanceHidden(:final reason) => [NoLevel(reason: reason)],
                ChanceShown() => [
                  Text(context.t('chance.date', {'date': formatDate(daily.ovulation, context.lang)}), style: context.type.strong),
                  Text(context.t('chance.today', {'level': context.t(levelKey(daily, daily.on(session.today)!))})),
                  ...chanceNotes(context, daily),
                ],
              },
            ),
          ),
      ],
    );
  }
}
