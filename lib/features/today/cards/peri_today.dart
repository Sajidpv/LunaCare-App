/// The one question about a long gap, the 12-month card and the symptoms asked first.
/// Port of src/components/mode/PeriToday.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/cycle/gap.dart';
import '../../../domain/models.dart';
import '../../../domain/ops.dart';
import '../../../domain/symptoms.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/tokens.dart';
import '../../shared/day_log.dart';
import '../../shared/period_sheet.dart';

class PeriToday extends StatelessWidget {
  const PeriToday({super.key, this.chipsOnly = false});

  /// In the check-in: only the symptom chips.
  final bool chipsOnly;

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final AppSession(:data, :profile, :today) = session;
    final logged = session.logs.where((l) => l.date == today).firstOrNull?.symptoms ?? const <SymptomId>[];
    final chips = Multi<SymptomId>(
      label: context.t('log.symptoms'),
      value: logged,
      onChanged: (symptoms) => saveDayLog(context, today, (log) => log.copyWith(symptoms: symptoms)),
      options: [for (final s in periFirst) (s, context.t('symptom.${s.name}'))],
    );
    if (chipsOnly) return chips;

    void save(Profile next) => context.save([Put(next)]);
    void dismiss(String id, String value) => save(profile.copyWith(dismissed: {...profile.dismissed, id: value}));
    String date(ISODate d) => formatDate(d, context.lang, DateStyle.dayMonYear);
    final periods = data.periods, logs = data.logs;
    final gap = longGap(profile, periods, logs, today);
    final confirmed = profile.peri?.confirmedGap;
    final ask = gap != null && confirmed != gap.to && profile.dismissed['peri:gap'] != gap.to;
    final last = bleedingDays(profile, periods, logs).where((d) => d.compareTo(today) <= 0).lastOrNull;
    final year = !profile.hormonal && yearWithout(profile, periods, logs, today) && profile.dismissed['peri:year'] != last;

    return Padding(
      padding: const EdgeInsets.only(top: Space.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // The stack's gap and the section's margin.
        spacing: Space.s2 + Space.s3,
        children: [
          if (ask)
            TestId(
              'gap-ask',
              key: const Key('gap-ask'),
              child: Panel(
                warn: true,
                children: [
                  Text(context.t('peri.askGap', {'from': date(gap.from), 'to': date(gap.to)})),
                  Links(
                    children: [
                      LcButton(
                        context.t('peri.gapYes'),
                        color: context.colors.warnInk,
                        onTap: () => save(profile.copyWith(peri: () => profile.peri?.copyWith(confirmedGap: () => gap.to))),
                      ),
                      LcButton(
                        context.t('peri.gapNo'),
                        kind: ButtonKind.plain,
                        color: context.colors.warnInk,
                        edged: true,
                        onTap: () {
                          showPeriodSheet(context);
                          dismiss('peri:gap', gap.to);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (gap != null && confirmed == gap.to) Panel(warn: true, children: [Text(context.t('peri.check'))]),
          if (year)
            TestId(
              'year-card',
              key: const Key('year-card'),
              child: Panel(
                children: [
                  Text(context.t('peri.year')),
                  Links(
                    children: [LcButton(context.t('action.dismiss'), kind: ButtonKind.plain, onTap: () => dismiss('peri:year', last!))],
                  ),
                ],
              ),
            ),
          Panel(children: [chips]),
        ],
      ),
    );
  }
}
