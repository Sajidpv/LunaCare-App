/// Settings, "Cycle".
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/age.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/sheet.dart';
import '../../kit/kit_products.dart';
import '../../shared/opt_in_sheet.dart';
import '../../shared/pin_ask.dart';
import '../../signs/delete_signs.dart';
import '../editable.dart';
import '../settings_view_model.dart';
import 'mode_settings.dart';
import 'sex_settings.dart';

bool _young(Profile p, String today) => p.stage == Stage.firstPeriods || isMinor(p, today);

class CycleView extends StatelessWidget {
  const CycleView({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => CycleViewModel(context.read<SessionCubit>(), context.actions.drafts),
    child: Editable<CycleViewModel, CycleDraft>(read: _read, edit: _edit),
  );

  Widget _read(BuildContext context, EditState<CycleDraft> s, Widget editButton) {
    final p = s.profile;
    final young = _young(p, s.today);
    final pregnant = p.stage == Stage.pregnant;
    String yes(bool on) => context.t(on ? 'action.yes' : 'action.no');
    String days(int? n) => n == null ? context.t('set.notSet') : '$n';
    return FormColumn(
      children: [
        Values([
          if (!pregnant) ...[
            (context.t('set.typicalCycle'), days(p.typicalCycle)),
            (context.t('set.typicalPeriod'), days(p.typicalPeriod)),
            (context.t('set.alwaysTypical'), yes(p.alwaysUseTypical)),
            (context.t('set.hormonal'), yes(p.hormonal)),
            if (p.stage == Stage.cycling) (context.t('set.showFertile'), yes(p.showFertile)),
            if (p.stage == Stage.cycling && !young) (context.t('set.showIntimacy'), yes(p.showIntimacy)),
          ],
          (context.t('set.showList'), yes(s.current.showList)),
        ]),
        if (!pregnant && p.stage == Stage.cycling && p.showFertile) Muted(context.t('fertile.caution')),
        editButton,
        if (!pregnant) const SettingsProducts(),
        if (ModeSettings.shows(p, s.today)) const ModeSettings(),
        if (!young) const SexSettings(),
        if (p.bodySigns?.enabled ?? false)
          LcButton(context.t('signs.open'), href: Routes.signs, onTap: () => context.open(Routes.signs))
        else
          LcButton(context.t('signs.entry'), onTap: () => showOptInSheet(context)),
        if (p.bodySigns != null && !young) LcButton(context.t('signs.delete'), kind: ButtonKind.plain, onTap: () => showDeleteSigns(context)),
      ],
    );
  }

  Widget _edit(BuildContext context, EditState<CycleDraft> s, CycleDraft draft) {
    final model = context.read<CycleViewModel>();
    final p = s.profile;
    final cycling = p.stage == Stage.cycling;
    String? error(String field) => s.errors[field] == null ? null : context.t(s.errors[field]!);
    Widget toggle(String label, bool value, CycleDraft Function(bool on) with_, [String? hint]) =>
        LcSwitch(label: context.t(label), hint: hint, value: value, onChanged: (on) => model.change(with_(on)));
    void submit() {
      final saved = context.t('set.saved');
      final done = model.submit();
      if (!done.saved) return;
      context.toast(saved);
      if (done.askPin) showPinAsk(context);
    }

    return FormColumn(
      children: [
        if (p.stage != Stage.pregnant) ...[
          LcStepper(
            label: context.t('set.typicalCycle'),
            value: draft.typicalCycle,
            min: 0,
            max: 90,
            error: error('cycle'),
            onChanged: (n) => model.change(draft.copyWith(typicalCycle: () => n)),
          ),
          LcStepper(
            label: context.t('set.typicalPeriod'),
            value: draft.typicalPeriod,
            min: 0,
            max: 14,
            error: error('period'),
            onChanged: (n) => model.change(draft.copyWith(typicalPeriod: () => n)),
          ),
          FormColumn(
            gap: 0,
            children: [
              toggle('set.alwaysTypical', draft.alwaysUseTypical, (on) => draft.copyWith(alwaysUseTypical: on)),
              toggle('set.hormonal', draft.hormonal, (on) => draft.copyWith(hormonal: on)),
              if (cycling) toggle('set.showFertile', draft.showFertile, (on) => draft.copyWith(showFertile: on), context.t('fertile.caution')),
              if (cycling && !_young(p, s.today)) toggle('set.showIntimacy', draft.showIntimacy, (on) => draft.copyWith(showIntimacy: on)),
            ],
          ),
        ],
        toggle('set.showList', draft.showList, (on) => draft.copyWith(showList: on)),
        EditActions(onCancel: model.stop, onSave: submit),
      ],
    );
  }
}
