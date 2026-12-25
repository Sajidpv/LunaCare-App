/// Port of src/components/contra/Page.tsx. Settings → Contraception: the method she uses, its
/// dates, and what is always shown with it.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/context_actions.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import '../shared/pin_ask.dart';
import 'method_view_model.dart';
import 'picker_sheet.dart';
import 'worried_sheet.dart';

/// `.section.form`: the flex gap of 16 and the section's margin of 12 add up.
const _formGap = Space.s4 + Space.s3;

class MethodPage extends StatelessWidget {
  const MethodPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => MethodViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<MethodViewModel, MethodState>(
      builder: (context, state) => LcPage(
        title: context.t('contra.title'),
        parent: Routes.settings,
        children: switch (state.gate) {
          MethodGate.discreet => [
            Section(children: [Text(context.t('contra.hidden'))]),
          ],
          MethodGate.adults => [
            Section(children: [Text(context.t('contra.adults'))]),
          ],
          MethodGate.paused => [
            Section(children: [Text(context.t('contra.paused'))]),
            if (state.deviceInPregnancy) Panel(alert: true, children: [Text(context.t('flag.device'))]),
          ],
          MethodGate.ask => [_Age(context.read<MethodViewModel>())],
          MethodGate.open => _open(context, state),
        },
      ),
    ),
  );

  List<Widget> _open(BuildContext context, MethodState state) {
    final model = context.read<MethodViewModel>();
    final current = state.current;
    Future<void> pick() async {
      if (await showMethodPicker(context) && context.mounted) await showPinAsk(context);
    }

    void sexNotes(bool on) {
      final profile = context.read<SessionCubit>().session!.profile;
      final next = model.withSexNotes(on);
      final ask = on && shouldAskPin(context, profile);
      context.save([Put(ask ? markPinAsked(next) : next)]);
      if (ask) showPinAsk(context);
    }

    return [
      TestId(
        'method',
        child: _Form([
          if (current == null) Text(context.t(state.hormonal ? 'contra.which' : 'contra.m.none')) else ..._current(context, model, current),
          LcButton(context.t(current == null ? 'contra.choose' : 'contra.change'), kind: ButtonKind.primary, onTap: pick),
          if (current != null) LcButton(context.t('contra.stop'), kind: ButtonKind.plain, onTap: () => context.save(model.stop())),
          Muted(context.t('contra.never100')),
        ]),
      ),
      if (state.worry)
        Section(
          children: [
            LcButton(context.t('ec.row'), wide: true, onTap: () => showWorriedSheet(context)),
            Text(context.t('contra.info.ecPill'), style: context.type.small),
          ],
        ),
      _Form([
        if (current != null)
          LcSwitch(
            label: context.t('contra.show'),
            value: state.show,
            onChanged: (v) => context.save(model.setContra(show: v)),
          ),
        LcSwitch(label: context.t('sex.show'), value: state.showIntimacy, onChanged: sexNotes),
        if (state.showIntimacy)
          LcSwitch(
            label: context.t('contra.onCalendar'),
            value: state.onCalendar,
            onChanged: (v) => context.save(model.setContra(onCalendar: v)),
          ),
        LcSwitch(
          label: context.t('contra.trying'),
          value: state.trying,
          onChanged: (v) => context.save(model.setContra(trying: v)),
        ),
      ]),
      if (state.past.isNotEmpty)
        Section(
          title: context.t('contra.past'),
          children: [
            LcList(
              children: [
                for (final u in state.past)
                  LcRow(
                    title: context.t('contra.m.${u.method.name}'),
                    sub: [u.start, ?u.end].map((d) => formatDate(d, context.lang, DateStyle.monYear)).join(' – '),
                  ),
              ],
            ),
          ],
        ),
    ];
  }

  List<Widget> _current(BuildContext context, MethodViewModel model, CurrentMethod c) {
    final use = c.use;
    final method = use.method;
    String date(ISODate d) => formatDate(d, context.lang, DateStyle.dayMonthYear);
    Widget button(String key, List<Op> Function() ops) => LcButton(context.t(key), onTap: () => context.save(ops()));
    return [
      Heading(context.t('contra.m.${method.name}')),
      Muted(context.t('contra.since', {'date': date(use.start)})),
      if (c.shot case final shot?) Text(context.t('contra.shotDue', {'date': date(shot)})),
      for (final d in c.dates) Text(context.t('contra.due', {'what': context.t('contra.what.${d.what.name}'), 'date': date(d.date)})),
      if (c.missed)
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: context.t(method == MethodId.chhaya ? 'contra.chhayaMissed' : 'contra.missed'), style: context.type.strong),
              if (method != MethodId.chhaya) TextSpan(text: ' ${context.t('pack.missed')}'),
            ],
          ),
        )
      else if (c.line case final line?)
        Text(context.t(line.key, {'n': line.n ?? 0}), style: context.type.strong),
      for (final key in c.info) Text(context.t(key)),
      if (c.urgent.isNotEmpty)
        TestId('urgent', child: Panel(warn: true, children: [Heading(context.t('contra.urgent')), for (final key in c.urgent) Text(context.t(key))])),
      if (c.after case final after?) Text(context.t(after), style: context.type.small),
      if (method == MethodId.injection) button('contra.shotToday', model.shotToday),
      if (c.offerCheck) button('contra.checkDone', model.checked),
      if (method == MethodId.sterilF || method == MethodId.sterilM)
        LcSwitch(label: context.t('contra.confirmed'), value: use.confirmed != null, onChanged: (on) => context.save(model.confirmed(on))),
      if (c.offerStringReminder)
        LcSwitch(label: context.t('contra.remindStrings'), value: use.strings ?? false, onChanged: (on) => context.save(model.strings(on))),
      if (method == MethodId.lam && use.checked == null) button('contra.lamNot', model.checked),
      if (c.addPack) Text(context.t('contra.kit')),
      if (c.offerChhaya) LcButton(context.t('contra.chhayaAdd'), onTap: () => context.run(model.addChhaya(), context.t('today.noted'))),
    ];
  }
}

/// A [Section], so that the page leaves no extra room above the first one.
class _Form extends StatelessWidget {
  const _Form(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Section(
    children: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: _formGap, children: children)],
  );
}

class _Age extends StatelessWidget {
  const _Age(this.model);
  final MethodViewModel model;

  @override
  Widget build(BuildContext context) => Section(
    children: [
      Text(context.t('sex.adultAsk')),
      ActionRow(
        children: [
          LcButton(context.t('action.no'), onTap: () => context.save(model.setContra(adult: false))),
          LcButton(context.t('action.yes'), kind: ButtonKind.primary, onTap: () => context.save(model.setContra(adult: true))),
        ],
      ),
    ],
  );
}
