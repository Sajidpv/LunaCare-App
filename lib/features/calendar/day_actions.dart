/// What one calendar date offers. Only what makes sense for that date; every change has Undo.
/// Port of src/components/DayActions.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/cycle/periods.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import '../shared/log_sheet.dart';
import '../shared/period_save.dart';
import '../shared/period_sheet.dart';
import 'plan_sheet.dart';

/// [inPeriod] is the period drawn on this date, if there is one.
class DayActions extends StatelessWidget {
  const DayActions({super.key, required this.date, this.inPeriod});
  final ISODate date;
  final Period? inPeriod;

  Future<void> _attempt(BuildContext context, Period period, String message) async {
    // The page stays while questions are asked; this part of it may not.
    final page = Navigator.of(context, rootNavigator: true).context;
    final result = await savePeriod(context, period, message);
    if (result.error case final error? when page.mounted) page.toast(error);
  }

  @override
  Widget build(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    final pregnant = profile.stage == Stage.pregnant;
    final past = date.compareTo(today) <= 0;
    final periods = data.periods.where((p) => p.profileId == profile.id).toList()..sort((a, b) => a.start.compareTo(b.start));
    final hasLog = data.logs.any((l) => l.profileId == profile.id && l.date == date);
    final inPeriod = this.inPeriod;

    // The period this date could be the last day of: the latest one started by then.
    final before = periods.where((p) => p.start.compareTo(date) <= 0).lastOrNull;
    final length = before == null ? 0 : diffDays(date, before.start) + 1;
    final endable = !pregnant && past && before != null && before.end != date && length <= (before.end != null ? closeStartsDays : maxPeriodDays)
        ? before
        : null;
    // Only the latest period can still be going on.
    final reopenable = !pregnant && inPeriod?.end != null && inPeriod!.id == periods.lastOrNull?.id && diffDays(today, inPeriod.start) < maxPeriodDays
        ? inPeriod
        : null;

    final said = formatDate(date, context.lang);
    return TestId(
      'day-actions',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s2,
        children: [
          if (past) LcButton(context.t(hasLog ? 'calendar.editLog' : 'calendar.logDay'), onTap: () => showLogSheet(context, date)),
          if (!pregnant && past && inPeriod == null)
            LcButton(
              context.t('calendar.addPeriod'),
              onTap: () => unawaited(_attempt(context, Period(id: newId(), profileId: profile.id, start: date), context.t('today.started', {'date': said}))),
            ),
          if (endable != null)
            LcButton(
              context.t('calendar.endPeriod'),
              onTap: () => unawaited(_attempt(context, endable.copyWith(end: () => date, bleedThrough: () => null), context.t('today.ended', {'date': said}))),
            ),
          if (past && inPeriod != null) ...[
            LcButton(context.t('today.changeDates'), onTap: () => showPeriodSheet(context, period: inPeriod)),
            LcButton(
              context.t('period.delete'),
              kind: ButtonKind.plain,
              onTap: () => unawaited(context.run([Remove(Kind.periods, inPeriod.id)], context.t('period.deleted'))),
            ),
            if (reopenable != null)
              LcButton(
                context.t('calendar.reopen'),
                kind: ButtonKind.plain,
                onTap: () => unawaited(context.run([Put(reopenable.copyWith(bleedThrough: () => today, end: () => null))], context.t('today.noted'))),
              ),
          ],
          if (date.compareTo(today) >= 0)
            LcButton(
              context.t(pregnant ? 'preg.addAppointment' : 'calendar.plan'),
              kind: ButtonKind.plain,
              onTap: () => showPlanSheet(context, date: date),
            ),
        ],
      ),
    );
  }
}
