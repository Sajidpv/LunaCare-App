/// Port of src/components/PeriodSheet.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import 'period_save.dart';

/// Add a period (no `period`) or edit one.
Future<void> showPeriodSheet(BuildContext context, {Period? period, ISODate? start}) => showLcSheet<void>(
  context,
  title: context.t(period != null ? 'period.edit' : 'today.otherDay'),
  body: (_) => _PeriodForm(period: period, start: start),
);

class _PeriodForm extends StatefulWidget {
  const _PeriodForm({this.period, this.start});
  final Period? period;
  final ISODate? start;

  @override
  State<_PeriodForm> createState() => _PeriodFormState();
}

class _PeriodFormState extends LocalState<_PeriodForm> {
  late final _start = local<String>(widget.period?.start ?? widget.start ?? '');
  late final _end = local<String>(widget.period?.end ?? '');
  late final _exclude = local(widget.period?.excludeCycle ?? false);
  late final _error = local<String?>(null);
  bool _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    final start = _start.value, end = _end.value;
    if (start.isEmpty) {
      _error.value = context.t('period.needStart');
      return;
    }
    final old = widget.period;
    final through = old?.bleedThrough;
    final next = Period(
      id: old?.id ?? newId(),
      profileId: context.read<SessionCubit>().session!.profile.id,
      start: start,
      end: end.isEmpty ? null : end,
      bleedThrough: end.isEmpty && through != null && through.compareTo(start) >= 0 ? through : null,
      excludeCycle: _exclude.value ? true : null,
    );
    _error.value = null;
    _busy = true;
    final result = await savePeriod(context, next, context.t('today.started', {'date': formatDate(start, context.lang)}));
    _busy = false;
    if (!mounted) return;
    if (result.saved) {
      Navigator.pop(context);
    } else {
      _error.value = result.error;
    }
  }

  Future<void> _delete(Period period) async {
    final yes = await askLc(
      context,
      danger: true,
      title: context.t('period.delete'),
      body: context.t('period.deleteAsk', {'date': formatDate(period.start, context.lang)}),
      confirm: context.t('action.delete'),
    );
    if (!yes || !mounted) return;
    unawaited(context.run([Remove(Kind.periods, period.id)], context.t('period.deleted')));
    Navigator.pop(context);
  }

  @override
  Widget view(BuildContext context) {
    final today = context.session.today;
    final period = widget.period;
    return FormColumn(
      children: [
        DateField(label: context.t('period.start'), value: _start.value, max: today, error: _error.value, onChanged: (v) => _start.value = v),
        DateField(
          label: context.t('period.end'),
          value: _end.value,
          min: _start.value.isEmpty ? '1950-01-01' : _start.value,
          max: today,
          onChanged: (v) => _end.value = v,
        ),
        if (period != null) LcSwitch(label: context.t('period.exclude'), value: _exclude.value, onChanged: (v) => _exclude.value = v),
        ActionRow(
          children: [
            LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: _submit),
          ],
        ),
        if (period != null) LcButton(context.t('period.delete'), kind: ButtonKind.plain, onTap: () => _delete(period)),
      ],
    );
  }
}
