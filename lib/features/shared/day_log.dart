/// Port of src/components/useDayLog.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart' hide Flow;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/daily.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import 'period_save.dart';

/// A day with nothing in it yet.
DayLog blankLog(ISODate date, String profileId) => emptyLog(newId(), profileId, date);

/// Saves changes to one day (an empty log is removed), then asks about a new period if the flow suggests one. Completes when every question is answered.
Future<void> saveDayLog(BuildContext context, ISODate date, DayLog Function(DayLog log) change) => saveDayLogAsked(context, date, change);

/// [saveDayLog], saying whether the question about a new period was asked.
Future<bool> saveDayLogAsked(BuildContext context, ISODate date, DayLog Function(DayLog log) change) async {
  // The navigator outlives the card or sheet that asked: saving can take that away.
  final root = Navigator.of(context, rootNavigator: true).context;
  final AppSession(:profile, :today) = root.read<SessionCubit>().session!;
  final existing = root.fresh.logs.where((l) => l.profileId == profile.id && l.date == date).firstOrNull;
  final log = existing ?? blankLog(date, profile.id);
  final next = change(log);
  if (!isEmptyLog(next)) {
    unawaited(root.run([Put(next)], root.t('today.noted')));
  } else if (existing != null) {
    unawaited(root.run([Remove(Kind.logs, existing.id)], root.t('today.noted')));
  }

  final bleeding = next.flow != null && next.flow != Flow.none && next.flow != Flow.spotting;
  if (!bleeding || next.flow == log.flow || profile.stage == Stage.pregnant || isPeriodDay(root.fresh, profile, date, today)) return false;

  final yes = await showLcSheet<bool>(
    root,
    title: root.t((profile.contra != null && profile.hormonal) ? 'log.askBleed' : 'log.askPeriod'),
    body: (context) => ActionRow(
      children: [
        LcButton(context.t('log.askNo'), onTap: () => Navigator.pop(context, false)),
        LcButton(context.t('log.askYes'), kind: ButtonKind.primary, onTap: () => Navigator.pop(context, true)),
      ],
    ),
  );
  if ((yes ?? false) && root.mounted) {
    await savePeriod(root, Period(id: newId(), profileId: profile.id, start: date), root.t('today.started', {'date': formatDate(date, root.lang)}));
  }
  return true;
}
