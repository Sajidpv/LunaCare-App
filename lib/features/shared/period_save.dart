/// Port of src/components/usePeriods.tsx. Saving periods: every path goes through planSave, with its questions.
library;

import 'dart:async';

import 'package:flutter/widgets.dart' hide Flow;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/cycle/estimate.dart';
import '../../domain/cycle/periods.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import 'day_log.dart';

enum _Close { same, separate, spotting }

/// Every path that saves a period goes through this: planSave, with its questions. `error`: words to show when the dates cannot be saved.
/// `saved` is true once something is stored, which may be after a question.
Future<({bool saved, String? error})> savePeriod(BuildContext context, Period candidate, String message) async {
  const nothing = (saved: false, error: null);
  const done = (saved: true, error: null);
  final root = Navigator.of(context, rootNavigator: true).context;
  final AppSession(:profile, :today) = root.read<SessionCubit>().session!;

  void store(Period period, List<Period> closed, List<String> removeIds) {
    unawaited(
      root.run([
        for (final p in [period, ...closed]) Put(p),
        for (final id in removeIds) Remove(Kind.periods, id),
      ], closed.isEmpty ? message : '$message. ${root.t('period.autoClosed')}'),
    );
  }

  CloseAnswer? answered;
  while (root.mounted) {
    final periods = root.fresh.periods.where((p) => p.profileId == profile.id).toList();
    final plan = planSave(periods, candidate, today: today, periodLength: periodLength(periods, profile), tooClose: answered);
    switch (plan) {
      // After a question has been answered, the web app says nothing more.
      case SaveRefused(:final reason):
        return answered == null ? (saved: false, error: root.t('period.${reason.name}')) : nothing;
      case TooClose(:final other):
        final answer = await showLcSheet<_Close>(
          root,
          title: root.t('period.closeTitle'),
          body: (context) => FormColumn(
            children: [
              Text(context.t('period.close', {'date': formatDate(other.start, context.lang)})),
              ActionRow(
                children: [
                  LcButton(context.t('period.same'), onTap: () => Navigator.pop(context, _Close.same)),
                  LcButton(context.t('period.separate'), onTap: () => Navigator.pop(context, _Close.separate)),
                  LcButton(context.t('period.spotting'), onTap: () => Navigator.pop(context, _Close.spotting)),
                ],
              ),
            ],
          ),
        );
        if (answer == null || !root.mounted) return nothing;
        if (answer == _Close.spotting) {
          final date = candidate.start;
          final log = root.fresh.logs.where((l) => l.profileId == profile.id && l.date == date).firstOrNull ?? blankLog(date, profile.id);
          unawaited(root.run([Put(log.copyWith(flow: () => Flow.spotting))], root.t('today.noted')));
          return done;
        }
        answered = answer == _Close.same ? CloseAnswer.same : CloseAnswer.separate;
      case PeriodSave(:final period, :final closed, :final removeIds, :final merge):
        if (merge) {
          final yes = await askLc(
            root,
            title: root.t('period.joinTitle'),
            body: root.t('period.join', {'date': formatDate(period.start, root.lang)}),
            confirm: root.t('period.joinYes'),
          );
          if (!yes || !root.mounted) return nothing;
        }
        store(period, closed, removeIds);
        return done;
    }
  }
  return nothing;
}
