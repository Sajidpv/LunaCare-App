/// An entry of the log. Port of `LogEntrySheet` of src/app/contacts/page.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/visits.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import '../shared/ask_list.dart';
import 'asha_view_model.dart';

Future<void> showAshaSheet(BuildContext context, {AshaEntry? entry}) {
  final session = context.read<SessionCubit>().session!;
  return showLcSheet<void>(
    context,
    title: context.t('care.log'),
    body: (_) => BlocProvider(
      create: (_) => AshaViewModel(session, entry: entry),
      child: BlocBuilder<AshaViewModel, AshaForm>(builder: (context, form) => _AshaFields(form)),
    ),
  );
}

class _AshaFields extends StatelessWidget {
  const _AshaFields(this.form);
  final AshaForm form;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<AshaViewModel>();
    final session = context.session;
    final AppSession(:data, :profile, :today) = session;
    String t(String key, [Params params = const {}]) => context.t(key, params);
    final entry = vm.entry;
    final plan = data.plans.where((p) => p.id == entry?.planId).firstOrNull;
    final open = [
      for (final a in asksFor(data, profile.id, AskList.asha))
        if (!a.done && !form.moved.contains(a.id)) a,
    ];
    final max = AshaForm.maxDate(today);

    return FormColumn(
      children: [
        DateField(
          label: t('care.date'),
          value: form.date,
          max: today,
          clearable: false,
          onChanged: (v) => vm.set((f) => f.copyWith(date: v)),
        ),
        LcSelect<String>(
          label: t('care.who'),
          value: form.contactId,
          onChanged: (v) => vm.set((f) => f.copyWith(contactId: v)),
          options: [
            ('', t('care.nobody')),
            for (final c in data.contacts)
              if (c.profileId == profile.id) (c.id, c.name),
          ],
        ),
        Choice<AshaType>(
          label: t('care.type'),
          value: form.type,
          onChanged: (v) {
            if (v != null) vm.set((f) => f.copyWith(type: v));
          },
          options: [for (final x in AshaType.values) (x, t('care.type.${x.name}'))],
        ),
        LcField(
          label: t('care.told'),
          value: form.told,
          maxLength: Limits.note,
          lines: 3,
          onChanged: (v) => vm.set((f) => f.copyWith(told: v)),
        ),
        for (final a in open) LcButton(t('care.moveToLog', {'text': a.text}), key: ValueKey(a.id), kind: ButtonKind.plain, onTap: () => vm.moveToTold(a)),
        LcField(
          label: t('care.advised'),
          value: form.advised,
          maxLength: Limits.note,
          lines: 3,
          onChanged: (v) => vm.set((f) => f.copyWith(advised: v)),
        ),
        DateField(
          label: t('care.nextDate'),
          value: form.next,
          max: max,
          onChanged: (v) => vm.set((f) => f.copyWith(next: v)),
        ),
        if (plan != null) CalendarButton(plan: plan),
        LcSwitch(
          label: t('care.informed'),
          value: form.informed,
          onChanged: (v) => vm.set((f) => f.copyWith(informed: v)),
        ),
        ActionRow(
          children: [
            if (entry != null)
              LcButton(
                t('care.delete'),
                onTap: () {
                  unawaited(context.run(vm.remove(context.fresh), t('care.deleted')));
                  Navigator.pop(context);
                },
              )
            else
              LcButton(t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(
              t('care.save'),
              kind: ButtonKind.primary,
              onTap: form.valid(today)
                  ? () {
                      unawaited(context.run(vm.save(session, appointment: t('care.appointment')), t('care.saved')));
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
