/// "Check a date": plans and appointments, checked against the estimate.
/// Port of src/components/Plans.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/cycle/clash.dart';
import '../../domain/cycle/estimate.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/next_text.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../shared/safety.dart';
import 'calendar_view_model.dart';

/// Add a plan (no [plan]) or edit one.
Future<void> showPlanSheet(BuildContext context, {Plan? plan, ISODate? date}) => showLcSheet<void>(
  context,
  title: context.t(context.read<SessionCubit>().session!.profile.stage == Stage.pregnant ? 'preg.addAppointment' : 'clash.add'),
  body: (_) => _PlanForm(plan: plan, date: date),
);

class _Answer extends StatelessWidget {
  const _Answer({required this.result, required this.start, required this.end, required this.noDate});
  final Clash result;
  final ISODate start;
  final ISODate end;
  final bool noDate;

  @override
  Widget build(BuildContext context) {
    final today = context.session.today;
    if (result.result == ClashResult.invalid) {
      return Text(context.t(end.compareTo(today) < 0 && end.compareTo(start) >= 0 ? 'clash.past' : 'clash.order'));
    }
    final overlap = result.result == ClashResult.likely || result.result == ClashResult.possible;
    final advice = overlap
        ? 'clash.prepare'
        : result.result == ClashResult.unlikely
        ? 'clash.spare'
        : 'clash.later';
    final range = result.range;
    // A range that began before today and is a likely overlap can only be the period going on now.
    final current = result.result == ClashResult.likely && range != null && range.from.compareTo(today) < 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.t('clash.${result.result.name}'), style: context.type.strong),
        if (range != null)
          Text(
            current
                ? context.t('clash.current')
                : range.center != null
                ? context.t('clash.range', nextWords((center: range.center!, from: range.from, to: range.to), context.lang))
                : formatRange(range.from, range.to, context.lang),
          ),
        Text(context.t(advice)),
        if (noDate) Text(context.t('contra.clash')),
        if (range != null) const Safety(),
        if (overlap) Muted(context.t('clash.doctor')),
      ],
    );
  }
}

class _PlanForm extends StatefulWidget {
  const _PlanForm({this.plan, this.date});
  final Plan? plan;
  final ISODate? date;

  @override
  State<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends LocalState<_PlanForm> {
  late final _title = local(widget.plan?.title ?? '');
  late final _start = local<String>(widget.plan?.start ?? widget.date ?? '');
  late final _end = local<String>(widget.plan?.end ?? '');

  @override
  Widget view(BuildContext context) {
    final session = context.session;
    final AppSession(:profile, :today) = session;
    final plan = widget.plan;
    final pregnant = profile.stage == Stage.pregnant;
    final title = _title.value, start = _start.value;
    final max = '${int.parse(today.substring(0, 4)) + 5}-12-31';
    final to = _end.value.isEmpty ? start : _end.value;
    final ordered = start.isNotEmpty && to.compareTo(start) >= 0 && start.compareTo(max) <= 0 && to.compareTo(max) <= 0;
    final periods = session.periods.toList();
    final result = ordered && !pregnant ? clash((start: start, end: to), periods, profile, today) : null;

    void save() {
      final value = Plan(
        id: plan?.id ?? newId(),
        profileId: profile.id,
        title: title.trim(),
        start: start,
        end: to,
        kind: plan?.kind ?? (pregnant ? PlanKind.appointment : PlanKind.plan),
      );
      unawaited(context.run([Put(value)], context.t('today.noted')));
      Navigator.pop(context);
    }

    void delete() {
      unawaited(context.run([Remove(Kind.plans, plan!.id)], context.t('daily.removed')));
      Navigator.pop(context);
    }

    return FormColumn(
      children: [
        LcField(label: context.t('clash.name'), value: title, maxLength: Limits.name, onChanged: (v) => _title.value = v),
        DateField(label: context.t('clash.from'), value: start, max: max, onChanged: (v) => _start.value = v),
        DateField(label: context.t('clash.to'), value: to, min: start.isEmpty ? '1950-01-01' : start, max: max, onChanged: (v) => _end.value = v),
        Semantics(
          liveRegion: true,
          child: result == null
              ? const SizedBox.shrink()
              : _Answer(result: result, start: start, end: to, noDate: result.result == ClashResult.noData && estimate(periods, profile).noDates),
        ),
        ActionRow(
          children: [
            plan != null ? LcButton(context.t('action.delete'), onTap: delete) : LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: !ordered || title.trim().isEmpty ? null : save),
          ],
        ),
      ],
    );
  }
}

/// The calendar's list of coming plans.
class Plans extends StatelessWidget {
  const Plans({super.key, required this.plans, required this.pregnant, this.index});
  final List<PlanView> plans;
  final bool pregnant;
  final int? index;

  @override
  Widget build(BuildContext context) => Section(
    index: index,
    title: context.t(pregnant ? 'preg.appointments' : 'clash.title'),
    children: [
      if (!pregnant) Muted(context.t('clash.intro')),
      if (plans.isNotEmpty)
        LcList(
          children: [
            for (final PlanView(:plan, :result) in plans)
              Pressable(
                key: ValueKey(plan.id),
                onTap: () => showPlanSheet(context, plan: plan),
                shrink: false,
                radius: Radii.cell,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Space.tap),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.s3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TitleSub(title: plan.title, sub: formatRange(plan.start, plan.end, context.lang)),
                        if (result != null) Text(context.t('clash.${result.name}'), style: context.type.small),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      if (!pregnant && plans.isNotEmpty) const Safety(),
      Links(children: [LcButton(context.t(pregnant ? 'preg.addAppointment' : 'clash.add'), onTap: () => showPlanSheet(context))]),
    ],
  );
}
