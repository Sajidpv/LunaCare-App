/// A visit, added or edited. Port of `VisitSheet` of src/app/visits/page.tsx.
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
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../shared/ask_list.dart';
import 'care_widgets.dart';
import 'visit_view_model.dart';

Future<void> showVisitSheet(BuildContext context, {Visit? visit}) {
  final session = context.read<SessionCubit>().session!;
  return showLcSheet<void>(
    context,
    title: context.t('care.visit'),
    body: (_) => BlocProvider(
      create: (_) => VisitViewModel(session, visit: visit),
      child: BlocBuilder<VisitViewModel, VisitForm>(builder: (context, form) => _VisitFields(form)),
    ),
  );
}

class _VisitFields extends StatelessWidget {
  const _VisitFields(this.form);
  final VisitForm form;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<VisitViewModel>();
    final session = context.session;
    final AppSession(:data, :profile, :today) = session;
    String t(String key, [Params params = const {}]) => context.t(key, params);
    final visit = vm.visit;
    final plan = data.plans.where((p) => p.id == visit?.planId).firstOrNull;
    final mine = data.visits.where((v) => v.profileId == profile.id);
    final contacts = data.contacts.where((c) => c.profileId == profile.id);
    List<String> suggest(Iterable<String?> values) => {
      for (final x in values)
        if (x != null && x.isNotEmpty) x,
    }.toList();
    final open = [
      for (final a in asksFor(data, profile.id, AskList.doctor))
        if (!a.done && !form.moved.contains(a.id)) a,
    ];
    final max = VisitForm.maxDate(today);

    void save() {
      unawaited(context.run(vm.save(session, appointment: t('care.appointment')), t('care.saved')));
      Navigator.pop(context);
    }

    Future<void> remove() async {
      final alsoPlan = await showLcSheet<bool>(
        context,
        title: t('care.deleteAsk'),
        body: (_) => _DeleteAsk(withPlan: plan != null),
      );
      if (alsoPlan == null || !context.mounted) return;
      unawaited(context.run(vm.remove(context.fresh, alsoPlan: alsoPlan), t('care.deleted')));
      Navigator.pop(context);
    }

    return FormColumn(
      children: [
        Muted(t('care.for', {'name': profile.name})),
        DateField(
          label: t('care.date'),
          value: form.date,
          max: today,
          clearable: false,
          onChanged: (v) => vm.set((f) => f.copyWith(date: v)),
        ),
        SuggestField(
          label: t('care.doctor'),
          value: form.doctor,
          maxLength: Limits.place,
          suggestions: suggest([
            for (final c in contacts)
              if (c.role == ContactRole.doctor) c.name,
            for (final v in mine) v.doctor,
          ]),
          onChanged: (v) => vm.set((f) => f.copyWith(doctor: v)),
        ),
        SuggestField(
          label: t('care.place'),
          value: form.place,
          maxLength: Limits.place,
          suggestions: suggest([
            for (final c in contacts)
              if (c.role == ContactRole.hospital || c.role == ContactRole.centre) c.name,
            for (final v in mine) v.place,
          ]),
          onChanged: (v) => vm.set((f) => f.copyWith(place: v)),
        ),
        LcField(
          label: t('care.reason'),
          value: form.reason,
          maxLength: Limits.reason,
          onChanged: (v) => vm.set((f) => f.copyWith(reason: v)),
        ),
        LcField(
          label: t('care.said'),
          value: form.said,
          maxLength: Limits.note,
          lines: 3,
          onChanged: (v) => vm.set((f) => f.copyWith(said: v)),
        ),
        for (final a in open) LcButton(t('care.addToSaid', {'text': a.text}), key: ValueKey(a.id), kind: ButtonKind.plain, onTap: () => vm.addToSaid(a)),
        Heading(t('care.tests')),
        Muted(t('care.testHint')),
        for (final (i, test) in form.tests.indexed)
          Column(
            key: ValueKey(i),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s2,
            children: [
              LcField(
                label: t('care.testName', {'n': i + 1}),
                value: test.name,
                maxLength: Limits.tickNote,
                onChanged: (v) => vm.changeTest(i, (x) => x.copyWith(name: v)),
              ),
              LcSwitch(
                label: t('care.testDone', {'n': i + 1}),
                value: test.done,
                onChanged: (v) => vm.changeTest(i, (x) => x.copyWith(done: v)),
              ),
              LcField(
                label: t('care.testNote', {'n': i + 1}),
                value: test.note ?? '',
                maxLength: Limits.tickNote,
                onChanged: (v) => vm.changeTest(i, (x) => x.copyWith(note: () => v)),
              ),
            ],
          ),
        if (form.tests.length < Limits.tests) LcButton(t('care.addTest'), onTap: vm.addTest),
        DateField(
          label: t('care.next'),
          value: form.next,
          max: max,
          onChanged: (v) => vm.set((f) => f.copyWith(next: v)),
        ),
        if (plan != null) CalendarButton(plan: plan),
        Muted(t('care.noFiles')),
        ActionRow(
          children: [
            if (visit != null) LcButton(t('care.delete'), onTap: remove) else LcButton(t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(t('care.save'), kind: ButtonKind.primary, onTap: form.valid(today) ? save : null),
          ],
        ),
      ],
    );
  }
}

/// The question before a visit is deleted. Its answer: null to keep it, else whether the
/// appointment goes too.
class _DeleteAsk extends StatefulWidget {
  const _DeleteAsk({required this.withPlan});
  final bool withPlan;

  @override
  State<_DeleteAsk> createState() => _DeleteAskState();
}

class _DeleteAskState extends LocalState<_DeleteAsk> {
  late final _alsoPlan = local(true);

  @override
  Widget view(BuildContext context) => FormColumn(
    children: [
      if (widget.withPlan) LcSwitch(label: context.t('care.alsoPlan'), value: _alsoPlan.value, onChanged: (v) => _alsoPlan.value = v),
      ActionRow(
        children: [
          LcButton(context.t('action.cancel'), onTap: () => Navigator.pop(context)),
          LcButton(context.t('care.delete'), kind: ButtonKind.warn, onTap: () => Navigator.pop(context, _alsoPlan.value)),
        ],
      ),
    ],
  );
}
